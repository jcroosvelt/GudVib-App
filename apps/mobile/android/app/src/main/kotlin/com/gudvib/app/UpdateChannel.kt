package com.gudvib.app

import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInstaller
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File

// GudVib installs its own updates. Android accepts the file only if it is
// signed with the same key as the application already there.
object UpdateChannel {
    var failed: (() -> Unit)? = null

    fun register(activity: MainActivity, messenger: BinaryMessenger) {
        val channel = MethodChannel(messenger, "gudvib/update")
        val main = Handler(Looper.getMainLooper())
        failed = { main.post { channel.invokeMethod("failed", null) } }
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "allowed" -> result.success(
                    Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
                        activity.packageManager.canRequestPackageInstalls(),
                )
                "allow" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        activity.startActivity(
                            Intent(
                                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                Uri.parse("package:${activity.packageName}"),
                            ),
                        )
                    }
                    result.success(null)
                }
                // What a chosen file holds, if it is GudVib.
                "inspect" -> {
                    val about = activity.packageManager
                        .getPackageArchiveInfo(call.arguments as String, 0)
                    result.success(
                        about?.takeIf { it.packageName == activity.packageName }?.let {
                            mapOf(
                                "version" to it.versionName,
                                "build" to if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                                    it.longVersionCode.toInt()
                                } else {
                                    @Suppress("DEPRECATION")
                                    it.versionCode
                                },
                            )
                        },
                    )
                }
                "install" -> {
                    val path = call.arguments as String
                    // Copying some forty megabytes is not for the screen's thread.
                    Thread {
                        try {
                            install(activity.applicationContext, File(path))
                            main.post { result.success(null) }
                        } catch (error: Exception) {
                            main.post { result.error("install", error.javaClass.simpleName, null) }
                        }
                    }.start()
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun install(context: Context, file: File) {
        val installer = context.packageManager.packageInstaller
        val params = PackageInstaller.SessionParams(
            PackageInstaller.SessionParams.MODE_FULL_INSTALL,
        )
        // Nothing but GudVib can be installed this way.
        params.setAppPackageName(context.packageName)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            params.setRequireUserAction(
                PackageInstaller.SessionParams.USER_ACTION_NOT_REQUIRED,
            )
        }
        val id = installer.createSession(params)
        installer.openSession(id).use { session ->
            session.openWrite("gudvib", 0, file.length()).use { out ->
                file.inputStream().use { it.copyTo(out) }
                session.fsync(out)
            }
            // Android fills in how it went, so the intent stays open to it.
            val flags = PendingIntent.FLAG_UPDATE_CURRENT or
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    PendingIntent.FLAG_MUTABLE
                } else {
                    0
                }
            val done = PendingIntent.getBroadcast(
                context,
                id,
                Intent(context, InstallReceiver::class.java),
                flags,
            )
            session.commit(done.intentSender)
        }
    }
}

class InstallReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE)) {
            // Older phones, or the first time: Android asks to confirm.
            PackageInstaller.STATUS_PENDING_USER_ACTION -> {
                val confirm = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    intent.getParcelableExtra(Intent.EXTRA_INTENT, Intent::class.java)
                } else {
                    @Suppress("DEPRECATION")
                    intent.getParcelableExtra(Intent.EXTRA_INTENT)
                }
                confirm?.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                confirm?.let(context::startActivity)
            }
            PackageInstaller.STATUS_SUCCESS -> {}
            else -> UpdateChannel.failed?.invoke()
        }
    }
}

// Android closes an application it updates: a notification opens it again.
class UpdatedReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Intent.ACTION_MY_PACKAGE_REPLACED) return
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val open = context.packageManager.getLaunchIntentForPackage(context.packageName) ?: return
        val manager = context.getSystemService(NotificationManager::class.java)
        if (manager.getNotificationChannel("messages") == null) return
        val notification = android.app.Notification.Builder(context, "messages")
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(context.getString(R.string.updated_title))
            .setContentText(context.getString(R.string.updated_text))
            .setContentIntent(
                PendingIntent.getActivity(context, 0, open, PendingIntent.FLAG_IMMUTABLE),
            )
            .setAutoCancel(true)
            .build()
        manager.notify(9001, notification)
    }
}
