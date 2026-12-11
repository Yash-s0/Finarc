package com.yashsharma.finarc

import android.content.Context
import android.content.Intent
import android.util.Base64
import java.security.MessageDigest
import java.security.SecureRandom
import javax.crypto.Mac
import javax.crypto.spec.SecretKeySpec

/**
 * MainActivity must be exported (launcher), so any app could start it with an
 * arbitrary `finarc_route` extra and trigger in-app actions such as confirming
 * or ignoring pending transactions. Routes created by Finarc's own
 * notifications are therefore signed with an app-private HMAC key; unsigned or
 * mis-signed routes are discarded.
 */
object RouteSigner {
    const val EXTRA_ROUTE = "finarc_route"
    const val EXTRA_ROUTE_SIG = "finarc_route_sig"

    private const val PREFS = "finarc_route_signer"
    private const val KEY_SECRET = "secret"
    private const val HMAC = "HmacSHA256"

    @Synchronized
    private fun secret(context: Context): ByteArray {
        val prefs = context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val existing = prefs.getString(KEY_SECRET, null)
        if (existing != null) {
            return Base64.decode(existing, Base64.NO_WRAP)
        }
        val fresh = ByteArray(32).also { SecureRandom().nextBytes(it) }
        prefs.edit().putString(KEY_SECRET, Base64.encodeToString(fresh, Base64.NO_WRAP)).apply()
        return fresh
    }

    fun sign(context: Context, route: String): String {
        val mac = Mac.getInstance(HMAC)
        mac.init(SecretKeySpec(secret(context), HMAC))
        return Base64.encodeToString(mac.doFinal(route.toByteArray(Charsets.UTF_8)), Base64.NO_WRAP)
    }

    fun verify(context: Context, route: String, signature: String?): Boolean {
        if (signature.isNullOrEmpty()) return false
        val expected = sign(context, route).toByteArray(Charsets.UTF_8)
        return MessageDigest.isEqual(expected, signature.toByteArray(Charsets.UTF_8))
    }

    /** Attaches the route and its signature to an intent created by Finarc. */
    fun attach(context: Context, intent: Intent, route: String): Intent {
        intent.putExtra(EXTRA_ROUTE, route)
        intent.putExtra(EXTRA_ROUTE_SIG, sign(context, route))
        return intent
    }

    /** Returns the route only if it carries a valid signature. */
    fun extractVerified(context: Context, intent: Intent?): String? {
        val route = intent?.getStringExtra(EXTRA_ROUTE)
        if (route.isNullOrBlank()) return null
        val signature = intent.getStringExtra(EXTRA_ROUTE_SIG)
        return if (verify(context, route, signature)) route else null
    }
}
