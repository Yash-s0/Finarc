package com.yashsharma.finarc

import java.io.ByteArrayOutputStream
import java.security.SecureRandom
import java.util.Calendar

/**
 * What a tapped card tells Finarc. Deliberately has no field for the full
 * number, expiry or holder name: those never leave [EmvCardReader].
 */
data class ScannedCard(
    val first6: String,
    val last4: String,
    /** `visa`, `mastercard`, `rupay`, `amex`, or null when not recognised. */
    val network: String?,
    /** True when the card labels itself as a debit card. */
    val isDebit: Boolean,
)

/**
 * Reads the card number from a contactless payment card and immediately
 * reduces it to the first 6 and last 4 digits.
 *
 * This only runs the "identify yourself" half of a contactless payment. The
 * cryptogram a card may return is ignored, and Finarc has no network access,
 * so nothing here can move money.
 *
 * Kept free of Android types so it can be unit tested with canned responses.
 * [transceive] sends one APDU to the card and returns its raw response.
 */
class EmvCardReader(private val transceive: (ByteArray) -> ByteArray) {

    /** Returns null when the tag is not a payment card we can read. */
    fun read(): ScannedCard? {
        for (app in findApplications()) {
            val card = readApplication(app)
            if (card != null) return card
        }
        return null
    }

    private class CardApp(val aid: ByteArray, val label: String?, val priority: Int)

    private fun findApplications(): List<CardApp> {
        val directory = send(selectCommand(PPSE)) ?: return KNOWN_AIDS
        val listed = Tlv.parse(directory).findAll(TAG_APP_ENTRY).mapNotNull { entry ->
            val aid = entry.children.find(TAG_AID)?.value ?: return@mapNotNull null
            if (aid.size !in 5..16) return@mapNotNull null
            // Low nibble is the issuer's preference, 1 = first; 0 = unset.
            val priority = (entry.children.find(TAG_PRIORITY)?.value?.firstOrNull()?.toInt() ?: 0) and 0x0F
            CardApp(aid, entry.children.labelText(), if (priority == 0) 16 else priority)
        }
        return listed.sortedBy { it.priority }.ifEmpty { KNOWN_AIDS }
    }

    private fun readApplication(app: CardApp): ScannedCard? {
        val selected = Tlv.parse(send(selectCommand(app.aid)) ?: return null)
        val label = listOfNotNull(app.label, selected.labelText()).joinToString(" ")
        val pan = readPan(selected.find(TAG_PDOL)?.value) ?: return null
        return ScannedCard(
            first6 = pan.take(6),
            last4 = pan.takeLast(4),
            network = networkFor(app.aid),
            isDebit = label.contains("debit", ignoreCase = true),
        )
    }

    private fun readPan(pdol: ByteArray?): String? {
        val options = send(processingOptionsCommand(pdol))?.let { Tlv.parse(it) }.orEmpty()
        options.pan()?.let { return it }

        // Format 1 responses are a bare AIP (2 bytes) followed by the AFL.
        val fileLocator = options.find(TAG_AFL)?.value
            ?: options.find(TAG_GPO_FORMAT_1)?.value?.drop(2)?.toByteArray()
        for ((file, record) in recordsToRead(fileLocator)) {
            val data = send(readRecordCommand(file, record)) ?: continue
            Tlv.parse(data).pan()?.let { return it }
        }
        return null
    }

    /** (file, record) pairs from the card's file locator, or a short guess. */
    private fun recordsToRead(fileLocator: ByteArray?): List<Pair<Int, Int>> {
        if (fileLocator == null || fileLocator.size < 4) {
            return (1..3).flatMap { file -> (1..3).map { file to it } }
        }
        val records = mutableListOf<Pair<Int, Int>>()
        for (i in 0..fileLocator.size - 4 step 4) {
            val file = (fileLocator[i].toInt() and 0xFF) shr 3
            val first = fileLocator[i + 1].toInt() and 0xFF
            val last = fileLocator[i + 2].toInt() and 0xFF
            for (record in first..last) records += file to record
        }
        return records.take(MAX_RECORDS)
    }

    /** Sends an APDU and returns the payload, or null on an error status. */
    private fun send(command: ByteArray): ByteArray? {
        var response = transceive(command)
        if (response.size < 2) return null
        when (response.statusHigh()) {
            // Card wants the exact expected length.
            0x6C -> response = transceive(command.copyOf().also { it[it.size - 1] = response.last() })
            // Payload is waiting to be fetched separately.
            0x61 -> response = transceive(byteArrayOf(0x00, 0xC0.toByte(), 0x00, 0x00, response.last()))
        }
        if (response.size < 2 || response.statusHigh() != 0x90) return null
        return response.copyOf(response.size - 2)
    }

    private fun ByteArray.statusHigh(): Int = this[size - 2].toInt() and 0xFF

    private fun selectCommand(name: ByteArray): ByteArray =
        byteArrayOf(0x00, 0xA4.toByte(), 0x04, 0x00, name.size.toByte()) + name + 0x00

    private fun readRecordCommand(file: Int, record: Int): ByteArray =
        byteArrayOf(0x00, 0xB2.toByte(), record.toByte(), ((file shl 3) or 0x04).toByte(), 0x00)

    private fun processingOptionsCommand(pdol: ByteArray?): ByteArray {
        val values = ByteArrayOutputStream()
        for ((tag, length) in Tlv.parseTagLengthList(pdol ?: ByteArray(0))) {
            values.write(terminalValue(tag).copyOf(length))
        }
        // One length byte is enough: a longer request would not fit an APDU.
        val data = values.toByteArray().let { if (it.size > 250) it.copyOf(250) else it }
        return byteArrayOf(
            0x80.toByte(), 0xA8.toByte(), 0x00, 0x00, (data.size + 2).toByte(),
            0x83.toByte(), data.size.toByte(),
        ) + data + 0x00
    }

    /** Reader details a card may ask for. Anything unknown is sent as zeros. */
    private fun terminalValue(tag: Int): ByteArray = when (tag) {
        // Reader capabilities. Asks for online approval, which Finarc never
        // seeks, so the card can't treat the tap as an offline purchase.
        0x9F66 -> hex("F6A0C000")
        0x9F02 -> hex("000000000001") // Amount: smallest unit, never charged.
        0x9F1A, 0x5F2A -> hex("0356") // India / INR.
        0x9F35 -> hex("22")
        0x9F33 -> hex("E0A000")
        0x9F37 -> ByteArray(4).also { SecureRandom().nextBytes(it) }
        0x9A -> today()
        else -> ByteArray(0)
    }

    private fun today(): ByteArray {
        val now = Calendar.getInstance()
        return hex(
            "%02d%02d%02d".format(
                java.util.Locale.ROOT,
                now.get(Calendar.YEAR) % 100,
                now.get(Calendar.MONTH) + 1,
                now.get(Calendar.DAY_OF_MONTH),
            ),
        )
    }

    private fun List<Tlv>.pan(): String? {
        // Either the number itself, or "track 2" data: number, D, expiry, ...
        for (tag in intArrayOf(TAG_PAN, TAG_TRACK2, TAG_TRACK2_MAGSTRIPE)) {
            val digits = find(tag)?.value?.toHex()?.takeWhile { it in '0'..'9' } ?: continue
            if (digits.length in 12..19 && passesLuhn(digits)) return digits
        }
        return null
    }

    private fun List<Tlv>.labelText(): String? = find(TAG_LABEL)?.value?.toString(Charsets.US_ASCII)

    companion object {
        private const val MAX_RECORDS = 20

        private const val TAG_AID = 0x4F
        private const val TAG_LABEL = 0x50
        private const val TAG_TRACK2 = 0x57
        private const val TAG_PAN = 0x5A
        private const val TAG_APP_ENTRY = 0x61
        private const val TAG_GPO_FORMAT_1 = 0x80
        private const val TAG_PRIORITY = 0x87
        private const val TAG_AFL = 0x94
        private const val TAG_PDOL = 0x9F38
        private const val TAG_TRACK2_MAGSTRIPE = 0x9F6B

        private val PPSE = "2PAY.SYS.DDF01".toByteArray(Charsets.US_ASCII)

        /** Tried in order when a card doesn't list its own applications. */
        private val KNOWN_AIDS = listOf(
            "A0000000031010", // Visa
            "A0000000041010", // Mastercard
            "A0000005241010", // RuPay
            "A00000002501", // Amex
        ).map { CardApp(hex(it), null, 16) }

        /** The first 5 bytes of an application id identify the network. */
        internal fun networkFor(aid: ByteArray): String? =
            when (aid.copyOf(5).toHex()) {
                "A000000003" -> "visa"
                "A000000004" -> "mastercard"
                "A000000524" -> "rupay"
                "A000000025" -> "amex"
                else -> null
            }

        internal fun passesLuhn(digits: String): Boolean {
            val sum = digits.reversed().mapIndexed { index, c ->
                val d = c - '0'
                if (index % 2 == 0) d else (d * 2).let { if (it > 9) it - 9 else it }
            }.sum()
            return sum % 10 == 0
        }

        internal fun hex(value: String): ByteArray =
            value.chunked(2).map { it.toInt(16).toByte() }.toByteArray()

        internal fun ByteArray.toHex(): String =
            joinToString("") { "%02X".format(java.util.Locale.ROOT, it.toInt() and 0xFF) }
    }
}

/** One tag-length-value element. Constructed elements carry [children]. */
internal class Tlv(val tag: Int, val value: ByteArray, val children: List<Tlv>) {
    companion object {
        private const val MAX_DEPTH = 8

        /**
         * Parses as much as is well formed and stops there. Tag contents are
         * untrusted, so every length is checked against the bytes available.
         */
        fun parse(data: ByteArray, depth: Int = 0): List<Tlv> {
            val out = mutableListOf<Tlv>()
            var pos = 0
            while (pos < data.size) {
                if (data[pos].toInt() == 0x00 || data[pos].toInt() == -1) {
                    pos++ // Padding between elements.
                    continue
                }
                val constructed = data[pos].toInt() and 0x20 != 0
                val (tag, afterTag) = readTag(data, pos) ?: break
                val (length, start) = readLength(data, afterTag) ?: break
                if (length > data.size - start) break
                val value = data.copyOfRange(start, start + length)
                val children =
                    if (constructed && depth < MAX_DEPTH) parse(value, depth + 1) else emptyList()
                out += Tlv(tag, value, children)
                pos = start + length
            }
            return out
        }

        /** Parses a list of (tag, wanted length) pairs, as found in a PDOL. */
        fun parseTagLengthList(data: ByteArray): List<Pair<Int, Int>> {
            val out = mutableListOf<Pair<Int, Int>>()
            var pos = 0
            while (pos < data.size) {
                val (tag, afterTag) = readTag(data, pos) ?: break
                if (afterTag >= data.size) break
                out += tag to (data[afterTag].toInt() and 0xFF)
                pos = afterTag + 1
            }
            return out
        }

        private fun readTag(data: ByteArray, start: Int): Pair<Int, Int>? {
            var pos = start
            var tag = data[pos++].toInt() and 0xFF
            if (tag and 0x1F != 0x1F) return tag to pos
            repeat(2) {
                if (pos >= data.size) return null
                val next = data[pos++].toInt() and 0xFF
                tag = (tag shl 8) or next
                if (next and 0x80 == 0) return tag to pos
            }
            return null
        }

        private fun readLength(data: ByteArray, start: Int): Pair<Int, Int>? {
            if (start >= data.size) return null
            val first = data[start].toInt() and 0xFF
            if (first < 0x80) return first to start + 1
            val count = first and 0x7F
            if (count !in 1..2 || start + count >= data.size) return null
            var length = 0
            for (i in 1..count) length = (length shl 8) or (data[start + i].toInt() and 0xFF)
            return length to start + 1 + count
        }
    }
}

internal fun List<Tlv>.findAll(tag: Int): List<Tlv> =
    flatMap { (if (it.tag == tag) listOf(it) else emptyList()) + it.children.findAll(tag) }

internal fun List<Tlv>.find(tag: Int): Tlv? = findAll(tag).firstOrNull()
