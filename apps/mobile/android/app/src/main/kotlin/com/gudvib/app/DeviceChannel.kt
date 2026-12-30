package com.gudvib.app

import android.content.Context
import android.media.MediaScannerConnection
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.Build
import android.telephony.TelephonyManager
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** What the application asks of the phone itself. */
object DeviceChannel {
    fun register(context: Context, messenger: BinaryMessenger) {
        MethodChannel(messenger, "gudvib/device").setMethodCallHandler { call, result ->
            when (call.method) {
                "network" -> result.success(network(context))
                // Creates the folders Android keeps for the application.
                "mediaDirs" -> result.success(
                    context.externalMediaDirs.filterNotNull().map { it.absolutePath },
                )
                // So that the gallery sees a file at once, or forgets it.
                "scan" -> {
                    val path = call.arguments as? String
                    if (path != null) {
                        MediaScannerConnection.scanFile(context, arrayOf(path), null, null)
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun network(context: Context): String {
        val manager = context.getSystemService(ConnectivityManager::class.java)
        val caps = manager.getNetworkCapabilities(manager.activeNetwork) ?: return "none"
        if (caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) ||
            caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET)
        ) {
            return "wifi"
        }
        val roaming = if (Build.VERSION.SDK_INT >= 28) {
            !caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_ROAMING)
        } else {
            context.getSystemService(TelephonyManager::class.java).isNetworkRoaming
        }
        return if (roaming) "roaming" else "mobile"
    }
}
