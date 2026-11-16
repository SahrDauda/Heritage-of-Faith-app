package com.example.hofapp

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat

class HofNotificationReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getIntExtra(EXTRA_ID, 2000)
        val title = intent.getStringExtra(EXTRA_TITLE) ?: return
        val body = intent.getStringExtra(EXTRA_BODY) ?: return
        val payload = intent.getStringExtra(EXTRA_PAYLOAD)
        showNotification(context, id, title, body, payload)
    }

    companion object {
        const val CHANNEL_ID = "hof_church_updates"
        const val CHANNEL_NAME = "Heritage of Faith Updates"
        const val EXTRA_ID = "hof_notif_id"
        const val EXTRA_TITLE = "hof_notif_title"
        const val EXTRA_BODY = "hof_notif_body"
        const val EXTRA_PAYLOAD = "hof_notif_payload"

        fun ensureChannel(context: Context) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                if (manager.getNotificationChannel(CHANNEL_ID) == null) {
                    val channel = NotificationChannel(
                        CHANNEL_ID,
                        CHANNEL_NAME,
                        NotificationManager.IMPORTANCE_HIGH
                    ).apply {
                        description = "Live service reminders, 40 DOT alerts, and newly posted messages"
                    }
                    manager.createNotificationChannel(channel)
                }
            }
        }

        fun showNotification(
            context: Context,
            id: Int,
            title: String,
            body: String,
            payload: String?
        ) {
            ensureChannel(context)
            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
                if (!payload.isNullOrEmpty()) {
                    putExtra(EXTRA_PAYLOAD, payload)
                }
            }
            val pendingIntent = PendingIntent.getActivity(
                context,
                id,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            val builder = NotificationCompat.Builder(context, CHANNEL_ID)
                .setSmallIcon(context.applicationInfo.icon)
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(NotificationCompat.BigTextStyle().bigText(body))
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setDefaults(NotificationCompat.DEFAULT_ALL)
                .setAutoCancel(true)
                .setContentIntent(pendingIntent)

            try {
                NotificationManagerCompat.from(context).notify(id, builder.build())
            } catch (_: SecurityException) {
                // Notification permission denied on Android 13+; fail silently.
            }
        }
    }
}
