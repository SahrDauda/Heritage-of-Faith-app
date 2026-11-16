package com.example.hofapp

import android.Manifest
import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    companion object {
        private const val CHANNEL_NAME = "com.hofchurch.app/notifications"
        private const val PREFS_NAME = "hof_scheduled_notifications"
        private const val KEY_IDS = "scheduled_ids"
        private const val KEY_PERMISSION_ASKED = "asked_notification_permission"
        private const val REQ_POST_NOTIFICATIONS = 9401
    }

    private var notificationChannel: MethodChannel? = null
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var initialPayload: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        HofNotificationReceiver.ensureChannel(this)
        initialPayload = intent?.getStringExtra(HofNotificationReceiver.EXTRA_PAYLOAD)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val payload = intent.getStringExtra(HofNotificationReceiver.EXTRA_PAYLOAD)
        if (!payload.isNullOrEmpty()) {
            if (notificationChannel != null) {
                notificationChannel?.invokeMethod("onNotificationTap", payload)
            } else {
                initialPayload = payload
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        notificationChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)
        notificationChannel?.setMethodCallHandler { call, result ->
            handleNotificationCall(call, result)
        }
    }

    private fun handleNotificationCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "hasPermission" -> result.success(hasNotificationPermission())

            "getPermissionStatus" -> result.success(getNotificationPermissionStatus())

            "openNotificationSettings" -> {
                result.success(openAppNotificationSettings())
            }

            "requestPermission" -> {
                val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                prefs.edit().putBoolean(KEY_PERMISSION_ASKED, true).apply()
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    if (hasNotificationPermission()) {
                        result.success(true)
                    } else {
                        pendingPermissionResult?.success(false)
                        pendingPermissionResult = result
                        ActivityCompat.requestPermissions(
                            this,
                            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                            REQ_POST_NOTIFICATIONS
                        )
                    }
                } else {
                    result.success(NotificationManagerCompat.from(this).areNotificationsEnabled())
                }
            }

            "consumeInitialPayload" -> {
                val payload = initialPayload
                initialPayload = null
                result.success(payload)
            }

            "showNow" -> {
                val id = call.argument<Int>("id") ?: 3001
                val title = call.argument<String>("title") ?: ""
                val body = call.argument<String>("body") ?: ""
                val payload = call.argument<String>("payload")
                if (title.isNotEmpty() && body.isNotEmpty()) {
                    HofNotificationReceiver.showNotification(this, id, title, body, payload)
                }
                result.success(null)
            }

            "syncScheduledReminders" -> {
                val reminders = call.argument<List<Map<String, Any>>>("reminders") ?: emptyList()
                syncScheduledReminders(reminders)
                result.success(null)
            }

            else -> result.notImplemented()
        }
    }

    private fun hasNotificationPermission(): Boolean {
        val enabled = NotificationManagerCompat.from(this).areNotificationsEnabled()
        if (!enabled) return false
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            return ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.POST_NOTIFICATIONS
            ) == PackageManager.PERMISSION_GRANTED
        }
        return true
    }

    private fun getNotificationPermissionStatus(): String {
        if (hasNotificationPermission()) return "granted"
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            return "denied"
        }
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val askedBefore = prefs.getBoolean(KEY_PERMISSION_ASKED, false)
        val canShowRationale = ActivityCompat.shouldShowRequestPermissionRationale(
            this,
            Manifest.permission.POST_NOTIFICATIONS
        )
        return if (!askedBefore || canShowRationale) "notDetermined" else "denied"
    }

    private fun openAppNotificationSettings(): Boolean {
        return try {
            val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
            }
            startActivity(intent)
            true
        } catch (_: Exception) {
            try {
                val fallback = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                    data = Uri.fromParts("package", packageName, null)
                }
                startActivity(fallback)
                true
            } catch (_: Exception) {
                false
            }
        }
    }

    private fun syncScheduledReminders(reminders: List<Map<String, Any>>) {
        val alarmManager = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val oldIds = prefs.getStringSet(KEY_IDS, emptySet()) ?: emptySet()

        for (rawId in oldIds) {
            val id = rawId.toIntOrNull() ?: continue
            val cancelIntent = Intent(this, HofNotificationReceiver::class.java)
            val existing = PendingIntent.getBroadcast(
                this,
                id,
                cancelIntent,
                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
            )
            if (existing != null) {
                alarmManager.cancel(existing)
                existing.cancel()
            }
        }

        val nowMillis = System.currentTimeMillis()
        val newIds = mutableSetOf<String>()

        for (item in reminders) {
            val id = (item["id"] as? Number)?.toInt() ?: continue
            val title = item["title"] as? String ?: continue
            val body = item["body"] as? String ?: continue
            val triggerAtMillis = (item["triggerAtMillis"] as? Number)?.toLong() ?: continue
            if (triggerAtMillis <= nowMillis) continue

            val payload = item["payload"] as? String
            val intent = Intent(this, HofNotificationReceiver::class.java).apply {
                putExtra(HofNotificationReceiver.EXTRA_ID, id)
                putExtra(HofNotificationReceiver.EXTRA_TITLE, title)
                putExtra(HofNotificationReceiver.EXTRA_BODY, body)
                if (!payload.isNullOrEmpty()) {
                    putExtra(HofNotificationReceiver.EXTRA_PAYLOAD, payload)
                }
            }
            val pendingIntent = PendingIntent.getBroadcast(
                this,
                id,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            alarmManager.setAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP,
                triggerAtMillis,
                pendingIntent
            )
            newIds.add(id.toString())
        }

        prefs.edit().putStringSet(KEY_IDS, newIds).apply()
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        if (requestCode == REQ_POST_NOTIFICATIONS) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingPermissionResult?.success(granted)
            pendingPermissionResult = null
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }
}
