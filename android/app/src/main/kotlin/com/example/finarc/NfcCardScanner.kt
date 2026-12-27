package com.yashsharma.finarc

import android.app.Activity
import android.content.Intent
import android.nfc.NfcAdapter
import android.nfc.Tag
import android.nfc.tech.IsoDep
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.IOException

/**
 * Lets the Add Card screen read a contactless card held to the phone.
 *
 * The reader is only on between `startScan` and `stopScan` (or a result), so
 * Finarc never reacts to cards at any other time. Card data is not logged.
 */
class NfcCardScanner(private val activity: Activity, messenger: BinaryMessenger) {
    companion object {
        private const val CHANNEL = "finarc/nfc_card"
        private const val CARD_TIMEOUT_MILLIS = 3_000
        // Android's default "still there?" poll can interrupt slower cards.
        private const val PRESENCE_CHECK_DELAY_MILLIS = 1_000
        // Turning the reader off while the card is still touching the phone would
        // let Android offer that card to other apps, so give it time to leave.
        private const val READER_OFF_DELAY_MILLIS = 2_000L
        private const val READER_FLAGS = NfcAdapter.FLAG_READER_NFC_A or
            NfcAdapter.FLAG_READER_NFC_B or
            NfcAdapter.FLAG_READER_SKIP_NDEF_CHECK
    }

    private val adapter: NfcAdapter? = NfcAdapter.getDefaultAdapter(activity)

    private val mainHandler = Handler(Looper.getMainLooper())
    private val readerOff = Runnable { turnReaderOff() }

    // Written on the main thread only; onTag peeks at it from a binder thread.
    @Volatile
    private var pending: MethodChannel.Result? = null

    init {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "status" -> result.success(status())
                "openSettings" -> {
                    activity.startActivity(Intent(Settings.ACTION_NFC_SETTINGS))
                    result.success(null)
                }
                "startScan" -> startScan(result)
                "stopScan" -> {
                    stopScan()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun status(): String = when {
        adapter == null -> "unsupported"
        !adapter.isEnabled -> "disabled"
        else -> "ready"
    }

    private fun startScan(result: MethodChannel.Result) {
        if (adapter == null || !adapter.isEnabled) {
            result.error("unavailable", "NFC is not available", null)
            return
        }
        stopScan()
        mainHandler.removeCallbacks(readerOff)
        pending = result
        val options = Bundle().apply {
            putInt(NfcAdapter.EXTRA_READER_PRESENCE_CHECK_DELAY, PRESENCE_CHECK_DELAY_MILLIS)
        }
        // onTag runs on a binder thread, so blocking card I/O is fine there.
        adapter.enableReaderMode(activity, { tag -> onTag(tag, result) }, READER_FLAGS, options)
    }

    /** Ends the current scan; its caller gets null ("cancelled"). */
    fun stopScan() {
        val waiting = pending ?: return
        pending = null
        turnReaderOff()
        waiting.success(null)
    }

    /** For when the activity goes away: nothing may run after this. */
    fun dispose() {
        stopScan()
        mainHandler.removeCallbacks(readerOff)
        turnReaderOff()
    }

    private fun turnReaderOff() {
        // Android turns the reader off itself for a destroyed activity, and
        // throws if asked to.
        if (!activity.isDestroyed) adapter?.disableReaderMode(activity)
    }

    private fun onTag(tag: Tag, scan: MethodChannel.Result) {
        if (pending !== scan) return // Same card seen again after a result.
        var errorCode = "unreadable"
        val card = try {
            readCard(tag)
        } catch (_: IOException) {
            errorCode = "moved" // Card left the field mid-read.
            null
        } catch (_: RuntimeException) {
            // E.g. SecurityException for a stale tag. Never surface details:
            // they could contain card bytes.
            null
        }
        activity.runOnUiThread {
            // Ignore a late read from a scan that was cancelled or replaced.
            if (pending !== scan) return@runOnUiThread
            pending = null
            mainHandler.postDelayed(readerOff, READER_OFF_DELAY_MILLIS)
            if (card == null) {
                scan.error(errorCode, "Card could not be read", null)
            } else {
                scan.success(
                    mapOf(
                        "first6" to card.first6,
                        "last4" to card.last4,
                        "network" to card.network,
                        "isDebit" to card.isDebit,
                    ),
                )
            }
        }
    }

    private fun readCard(tag: Tag): ScannedCard? {
        val isoDep = IsoDep.get(tag) ?: return null
        return isoDep.use {
            it.connect()
            it.timeout = CARD_TIMEOUT_MILLIS
            EmvCardReader(it::transceive).read()
        }
    }
}
