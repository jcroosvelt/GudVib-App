package com.gudvib.app

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.ComponentName
import android.content.pm.PackageManager
import android.graphics.Paint
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.Build
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// The fingerprint and face prompt needs a fragment activity.
class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        createNotificationChannels()
        // Refuses screenshots and recordings while a protected screen is shown,
        // and keeps the screen lit during a live broadcast.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "gudvib/screen")
            .setMethodCallHandler { call, result ->
                val flag = when (call.method) {
                    "secure" -> WindowManager.LayoutParams.FLAG_SECURE
                    "keepOn" -> WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
                    else -> null
                }
                if (flag == null) {
                    result.notImplemented()
                } else {
                    if (call.arguments == true) {
                        window.addFlags(flag)
                    } else {
                        window.clearFlags(flag)
                    }
                    result.success(null)
                }
            }
        // Which of the aliases of the manifest is on the home screen.
        // Which emojis this version of Android can draw.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "gudvib/emoji")
            .setMethodCallHandler { call, result ->
                val asked = call.arguments as? List<*>
                if (call.method != "supported" || asked == null) {
                    result.notImplemented()
                } else {
                    val paint = Paint()
                    result.success(asked.map { it is String && paint.hasGlyph(it) })
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "gudvib/icon")
            .setMethodCallHandler { call, result ->
                val wanted = call.arguments as? String
                if (call.method != "set" || wanted !in icons) {
                    result.notImplemented()
                } else {
                    // The new one first: never a moment without any.
                    enable(wanted!!, true)
                    icons.filter { it != wanted }.forEach { enable(it, false) }
                    result.success(null)
                }
            }
    }

    // Named on the server's notifications: messages, and calls which ring.
    private fun createNotificationChannels() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(
            NotificationChannel(
                "messages",
                getString(R.string.channel_messages),
                NotificationManager.IMPORTANCE_HIGH,
            ),
        )
        val calls = NotificationChannel(
            "calls",
            getString(R.string.channel_calls),
            NotificationManager.IMPORTANCE_HIGH,
        )
        calls.setSound(
            RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE),
            AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_NOTIFICATION_RINGTONE)
                .build(),
        )
        calls.enableVibration(true)
        manager.createNotificationChannel(calls)
    }

    private val icons = listOf("Default", "Night", "Violet", "Notes", "Calc", "Weather")

    private fun enable(icon: String, on: Boolean) {
        packageManager.setComponentEnabledSetting(
            ComponentName(this, "com.gudvib.app.Icon$icon"),
            if (on) PackageManager.COMPONENT_ENABLED_STATE_ENABLED
            else PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
            PackageManager.DONT_KILL_APP,
        )
    }
}
