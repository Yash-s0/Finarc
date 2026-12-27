package com.yashsharma.finarc

import com.yashsharma.finarc.EmvCardReader.Companion.hex
import com.yashsharma.finarc.EmvCardReader.Companion.toHex
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Assert.fail
import org.junit.Test
import java.io.IOException

/** Card numbers here are published test numbers or made up. */
class EmvCardReaderTest {
    private val visaAid = "A0000000031010"
    private val mastercardAid = "A0000000041010"
    private val rupayAid = "A0000005241010"
    private val amexAid = "A00000002501"

    /** Answers by the longest matching command prefix, else "not found". */
    private class FakeCard(private val responses: Map<String, String>) {
        val commands = mutableListOf<String>()

        fun transceive(command: ByteArray): ByteArray {
            val sent = command.toHex()
            commands += sent
            val match = responses.keys.filter { sent.startsWith(it) }.maxByOrNull { it.length }
            return hex(match?.let { responses.getValue(it) } ?: "6A82")
        }
    }

    private fun tlv(tag: String, value: String): String {
        val size = value.length / 2
        val length = if (size < 0x80) "%02X".format(size) else "81%02X".format(size)
        return tag + length + value
    }

    private fun ascii(text: String) = text.toByteArray(Charsets.US_ASCII).toHex()

    private fun select(name: String) = "00A40400" + "%02X".format(name.length / 2) + name

    private val selectDirectory = select(ascii("2PAY.SYS.DDF01"))

    private fun directory(vararg entries: String) =
        tlv("6F", tlv("A5", tlv("BF0C", entries.joinToString("") { tlv("61", it) }))) + "9000"

    private fun read(responses: Map<String, String>): ScannedCard? =
        EmvCardReader(FakeCard(responses)::transceive).read()

    @Test
    fun `visa number is read from track 2 in the processing options response`() {
        val card = FakeCard(
            mapOf(
                selectDirectory to directory(tlv("4F", visaAid) + tlv("50", ascii("VISA CREDIT"))),
                // Asks for terminal qualifiers (4 bytes) and amount (6 bytes).
                select(visaAid) to tlv("6F", tlv("A5", tlv("9F38", "9F66049F0206"))) + "9000",
                "80A8" to tlv("77", tlv("57", "4111111111111111D30122010000000000000F")) + "9000",
            ),
        )

        assertEquals(
            ScannedCard("411111", "1111", "visa", isDebit = false),
            EmvCardReader(card::transceive).read(),
        )
        assertEquals("80A800000C830AF6A0C00000000000000100", card.commands.last())
    }

    @Test
    fun `mastercard number is read from the records the card points to`() {
        val card = FakeCard(
            mapOf(
                selectDirectory to directory(tlv("4F", mastercardAid)),
                select(mastercardAid) to tlv("6F", tlv("A5", "")) + "9000",
                // File 2, records 1 to 2.
                "80A8" to tlv("77", tlv("82", "1980") + tlv("94", "10010201")) + "9000",
                "00B20114" to tlv("70", tlv("5F24", "301231")) + "9000",
                "00B20214" to tlv("70", tlv("5A", "5555555555554444")) + "9000",
            ),
        )

        assertEquals(
            ScannedCard("555555", "4444", "mastercard", isDebit = false),
            EmvCardReader(card::transceive).read(),
        )
        assertTrue(card.commands.contains("80A8000002830000"))
    }

    @Test
    fun `odd length amex number and format 1 response are handled`() {
        val card = read(
            mapOf(
                selectDirectory to directory(tlv("4F", amexAid)),
                select(amexAid) to tlv("6F", "") + "9000",
                "80A8" to tlv("80", "1800" + "08010100") + "9000",
                "00B2010C" to tlv("70", tlv("5A", "378282246310005F")) + "9000",
            ),
        )

        assertEquals(ScannedCard("378282", "0005", "amex", isDebit = false), card)
    }

    @Test
    fun `rupay card without a directory is found by its known id`() {
        val card = read(
            mapOf(
                select(rupayAid) to tlv("6F", tlv("A5", tlv("50", ascii("RuPay Debit")))) + "9000",
                "80A8" to tlv("77", tlv("57", "6521111111111110D30122")) + "9000",
            ),
        )

        assertEquals(ScannedCard("652111", "1110", "rupay", isDebit = true), card)
    }

    @Test
    fun `the application the issuer prefers is read first`() {
        val card = read(
            mapOf(
                selectDirectory to directory(
                    tlv("4F", mastercardAid) + tlv("87", "02"),
                    tlv("4F", visaAid) + tlv("87", "01"),
                ),
                select(mastercardAid) to tlv("6F", "") + "9000",
                select(visaAid) to tlv("6F", "") + "9000",
                "80A8" to tlv("77", tlv("57", "4111111111111111D3012F")) + "9000",
            ),
        )

        assertEquals("visa", card?.network)
    }

    @Test
    fun `follow-up statuses 61 and 6C are honoured`() {
        val card = read(
            mapOf(
                selectDirectory to "6110",
                "00C0000010" to directory(tlv("4F", visaAid)),
                select(visaAid) to tlv("6F", "") + "9000",
                "80A8" to tlv("77", tlv("94", "08010100")) + "9000",
                "00B2010C00" to "6C0A",
                "00B2010C0A" to tlv("70", tlv("5A", "4111111111111111")) + "9000",
            ),
        )

        assertEquals("1111", card?.last4)
    }

    @Test
    fun `tags that are not payment cards give nothing`() {
        assertNull(read(emptyMap()))
        assertNull(EmvCardReader { ByteArray(0) }.read())
        assertNull(EmvCardReader { hex("9000") }.read())
    }

    @Test
    fun `a number that fails its checksum is not reported`() {
        assertNull(
            read(
                mapOf(
                    selectDirectory to directory(tlv("4F", visaAid)),
                    select(visaAid) to tlv("6F", "") + "9000",
                    "80A8" to tlv("77", tlv("5A", "4111111111111112")) + "9000",
                ),
            ),
        )
        assertTrue(EmvCardReader.passesLuhn("378282246310005"))
        assertFalse(EmvCardReader.passesLuhn("378282246310006"))
    }

    @Test
    fun `malformed responses never crash the reader`() {
        // Truncated tags, lengths past the end, and deep nesting.
        val junk = listOf("9F", "9F38", "5A08", "5A08411111", "57FF41", "57820FFF41", "1F8181", "FF".repeat(40), "7081")
        for (body in junk + "61".repeat(120)) {
            assertNull(body, EmvCardReader { hex(body + "9000") }.read())
        }
    }

    @Test
    fun `losing the card mid-read is passed on so the user can retry`() {
        try {
            EmvCardReader { throw IOException("Tag was lost") }.read()
            fail("Expected IOException")
        } catch (_: IOException) {
        }
    }

    @Test
    fun `the full number is never exposed on the result`() {
        val card = ScannedCard("411111", "1111", "visa", isDebit = false)
        assertFalse(card.toString().contains("4111111111111111"))
        assertEquals(
            setOf("first6", "last4", "network", "isDebit"),
            ScannedCard::class.java.declaredFields.map { it.name }.toSet(),
        )
    }
}
