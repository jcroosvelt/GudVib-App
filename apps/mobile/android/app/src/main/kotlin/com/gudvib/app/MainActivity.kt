package com.gudvib.app

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.ActivityNotFoundException
import android.content.ComponentName
import android.content.ContentUris
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Paint
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.MediaStore
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// The fingerprint and face prompt needs a fragment activity.
class MainActivity : FlutterFragmentActivity() {
    private val nearby by lazy { NearbyChannel(this) }
    private val vault by lazy { VaultChannel(this) }

    @Deprecated("The folder picker answers here.")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        vault.answered(requestCode, if (resultCode == RESULT_OK) data else null)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        nearby.answered(requestCode, grantResults)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        overLockForCall(intent)
    }

    override fun onNewIntent(intent: Intent) {
        overLockForCall(intent)
        super.onNewIntent(intent)
    }

    // Only a ringing call lifts the screen over the lock; Flutter takes it
    // back when the call is over.
    private fun overLockForCall(intent: Intent?) {
        val payload = intent?.getStringExtra("payload") ?: return
        if (payload.contains("\"call\":")) overLock(true)
    }

    private fun overLock(on: Boolean) {
        if (Build.VERSION.SDK_INT >= 27) {
            setShowWhenLocked(on)
            setTurnScreenOn(on)
        } else {
            val flags = WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
            if (on) window.addFlags(flags) else window.clearFlags(flags)
        }
    }

    // Once the application is looked at, what warned of it goes, and with it
    // the number on the icon.
    override fun onResume() {
        super.onResume()
        getSystemService(NotificationManager::class.java).cancelAll()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        createNotificationChannels()
        DeviceChannel.register(this, flutterEngine.dartExecutor.binaryMessenger)
        UpdateChannel.register(this, flutterEngine.dartExecutor.binaryMessenger)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "gudvib/share")
            .setMethodCallHandler(ShareChannel(applicationContext))
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "gudvib/nearby")
            .setMethodCallHandler(nearby)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "gudvib/vault")
            .setMethodCallHandler(vault)
        // Refuses screenshots and recordings while a protected screen is shown,
        // and keeps the screen lit during a live broadcast.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "gudvib/screen")
            .setMethodCallHandler { call, result ->
                if (call.method == "overLock") {
                    overLock(call.arguments == true)
                    result.success(null)
                    return@setMethodCallHandler
                }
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
        // Whether the phone may put the application to sleep, which can hold
        // back notifications, and the system's question to prevent it.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "gudvib/battery")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "free" -> result.success(isFree())
                    "ask" -> {
                        askToStayFree()
                        result.success(true)
                    }
                    else -> result.notImplemented()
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
        // The ringtones and message sounds of the resources.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "gudvib/sound")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "play" -> result.success(
                        play(
                            call.argument<String>("name") ?: "",
                            call.argument<Boolean>("loop") ?: false,
                            call.argument<Boolean>("ring") ?: false,
                            call.argument<Int>("limit"),
                        ),
                    )
                    "stop" -> {
                        stopRinging()
                        result.success(true)
                    }
                    "channels" -> {
                        useSounds(
                            call.argument<Map<String, String>>("messages") ?: emptyMap(),
                            call.argument<Map<String, String>>("calls") ?: emptyMap(),
                        )
                        result.success(true)
                    }
                    else -> result.notImplemented()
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
                    // A disguised icon must not be named in the share menus.
                    packageManager.setComponentEnabledSetting(
                        ComponentName(this, ShareActivity::class.java),
                        if (wanted in disguises) {
                            PackageManager.COMPONENT_ENABLED_STATE_DISABLED
                        } else {
                            PackageManager.COMPONENT_ENABLED_STATE_DEFAULT
                        },
                        PackageManager.DONT_KILL_APP,
                    )
                    result.success(null)
                }
            }
    }

    private fun isFree(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
            getSystemService(PowerManager::class.java)
                .isIgnoringBatteryOptimizations(packageName)

    private fun askToStayFree() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return
        val app = Uri.parse("package:$packageName")
        try {
            startActivity(Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, app))
        } catch (error: ActivityNotFoundException) {
            // Some makers removed the question: their page of the application.
            startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, app))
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

    // The ringtone being played: only one at a time.
    private var ringing: MediaPlayer? = null

    // A sound of the application, or "media:" and the number of an audio file
    // of the phone.
    private fun soundUri(name: String): Uri =
        if (name.startsWith("media:")) {
            ContentUris.withAppendedId(
                MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
                name.removePrefix("media:").toLong(),
            )
        } else {
            Uri.parse("android.resource://$packageName/raw/$name")
        }

    // The ringer's volume and silent mode apply, not the media's.
    private fun soundUse(ring: Boolean): AudioAttributes = AudioAttributes.Builder()
        .setUsage(
            if (ring) AudioAttributes.USAGE_NOTIFICATION_RINGTONE
            else AudioAttributes.USAGE_NOTIFICATION,
        )
        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
        .build()

    private fun play(name: String, loop: Boolean, ring: Boolean, limit: Int?): Boolean {
        val player = MediaPlayer()
        try {
            player.setAudioAttributes(soundUse(ring))
            player.setDataSource(this, soundUri(name))
            player.isLooping = loop
            player.prepare()
        } catch (error: Exception) {
            player.release()
            return false
        }
        if (ring) {
            stopRinging()
            ringing = player
        }
        var done = false
        player.setOnCompletionListener {
            done = true
            if (ringing === it) ringing = null
            it.release()
        }
        player.start()
        if (limit != null) {
            // A file of the phone may be a whole song.
            Handler(Looper.getMainLooper()).postDelayed(
                {
                    if (ringing === player) {
                        stopRinging()
                    } else if (!done) {
                        player.release()
                    }
                },
                limit.toLong(),
            )
        }
        return true
    }

    private fun stopRinging() {
        ringing?.release()
        ringing = null
    }

    override fun onDestroy() {
        stopRinging()
        super.onDestroy()
    }

    // A notification's sound belongs to its channel and cannot be changed: one
    // channel for each chosen sound, named by the server after what the phone
    // told it. The others are taken away.
    private fun useSounds(messages: Map<String, String>, calls: Map<String, String>) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java)
        val wanted = mutableSetOf<String>()
        fun add(kind: String, label: Int, file: String, chosen: Map<String, String>) {
            for ((tone, title) in chosen) {
                val id = "${kind}_$tone"
                wanted.add(id)
                val name =
                    if (title.isEmpty()) getString(label) else "${getString(label)} · $title"
                val channel =
                    NotificationChannel(id, name, NotificationManager.IMPORTANCE_HIGH)
                val number = tone.toLongOrNull() ?: 0
                if (number == 0L) {
                    channel.setSound(null, null)
                } else if (number >= OWN_SOUND) {
                    val uri = soundUri("media:${number - OWN_SOUND}")
                    // The system plays it: it must be let read it.
                    try {
                        grantUriPermission(
                            "com.android.systemui",
                            uri,
                            Intent.FLAG_GRANT_READ_URI_PERMISSION,
                        )
                    } catch (error: SecurityException) {
                        // It reads the phone's media anyway on most phones.
                    }
                    channel.setSound(uri, soundUse(kind == "calls"))
                } else {
                    channel.setSound(soundUri("$file$tone"), soundUse(kind == "calls"))
                }
                if (kind == "calls") channel.enableVibration(true)
                manager.createNotificationChannel(channel)
            }
        }
        add("messages", R.string.channel_messages, "tone_", messages)
        add("calls", R.string.channel_calls, "ring_", calls)
        manager.notificationChannels
            .map { it.id }
            .filter { (it.startsWith("messages_") || it.startsWith("calls_")) && it !in wanted }
            .forEach { manager.deleteNotificationChannel(it) }
    }

    // Numbers from here on are audio files of the phone, as in the application.
    private val OWN_SOUND = 1000L

    private val icons = listOf("Default", "Night", "Violet", "Notes", "Calc", "Weather")
    private val disguises = listOf("Notes", "Calc", "Weather")

    private fun enable(icon: String, on: Boolean) {
        packageManager.setComponentEnabledSetting(
            ComponentName(this, "com.gudvib.app.Icon$icon"),
            if (on) PackageManager.COMPONENT_ENABLED_STATE_ENABLED
            else PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
            PackageManager.DONT_KILL_APP,
        )
    }
}
