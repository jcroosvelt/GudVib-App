package com.gudvib.app

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.media.MediaScannerConnection
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.Build
import android.os.PowerManager
import android.telephony.TelephonyManager
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/** What the application asks of the phone itself. */
object DeviceChannel {
    fun register(context: Context, messenger: BinaryMessenger) {
        EventChannel(messenger, "gudvib/proximity").setStreamHandler(Proximity(context))
        MethodChannel(messenger, "gudvib/device").setMethodCallHandler { call, result ->
            when (call.method) {
                "network" -> result.success(network(context))
                "timeZone" -> result.success(java.util.TimeZone.getDefault().id)
                // Where the phone is used, from the network or else the SIM card.
                "country" -> {
                    val phone = context.getSystemService(TelephonyManager::class.java)
                    result.success(phone.networkCountryIso.ifEmpty { phone.simCountryIso })
                }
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

/** Says when the phone is at the ear, and turns the screen off meanwhile. */
private class Proximity(context: Context) : EventChannel.StreamHandler, SensorEventListener {
    private val sensors = context.getSystemService(SensorManager::class.java)
    private val sensor = sensors.getDefaultSensor(Sensor.TYPE_PROXIMITY)
    private val screen: PowerManager.WakeLock? =
        context.getSystemService(PowerManager::class.java).let { power ->
            val level = PowerManager.PROXIMITY_SCREEN_OFF_WAKE_LOCK
            if (power.isWakeLockLevelSupported(level)) {
                power.newWakeLock(level, "gudvib:ear").apply { setReferenceCounted(false) }
            } else {
                null
            }
        }
    private var events: EventChannel.EventSink? = null

    override fun onListen(arguments: Any?, sink: EventChannel.EventSink) {
        events = sink
        if (sensor == null) return
        sensors.registerListener(this, sensor, SensorManager.SENSOR_DELAY_NORMAL)
        // Never for longer than a long voice note.
        screen?.acquire(30 * 60 * 1000L)
    }

    override fun onCancel(arguments: Any?) {
        events = null
        sensors.unregisterListener(this)
        if (screen?.isHeld == true) screen.release()
    }

    override fun onSensorChanged(event: SensorEvent) {
        val value = event.values.firstOrNull() ?: return
        // Some sensors give only near or far, others a distance in centimetres.
        events?.success(value < minOf(event.sensor.maximumRange, 5f))
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit
}
