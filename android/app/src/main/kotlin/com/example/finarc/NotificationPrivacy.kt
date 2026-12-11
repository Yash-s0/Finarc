package com.yashsharma.finarc

import android.content.Context
import androidx.core.app.NotificationCompat

/**
 * Finance notifications carry amounts and merchants. Hide the details on a
 * secured lock screen and show a generic placeholder until the device is
 * unlocked.
 */
fun NotificationCompat.Builder.hideDetailsOnLockScreen(
    context: Context,
    channelId: String,
): NotificationCompat.Builder {
    val publicVersion = NotificationCompat.Builder(context, channelId)
        .setSmallIcon(R.mipmap.ic_launcher)
        .setContentTitle("Finarc")
        .setContentText("Unlock your device to view details.")
        .build()
    return setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
        .setPublicVersion(publicVersion)
}
