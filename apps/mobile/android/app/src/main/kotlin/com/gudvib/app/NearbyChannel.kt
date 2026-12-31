package com.gudvib.app

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.ContactsContract
import android.telephony.PhoneNumberUtils
import android.telephony.TelephonyManager
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.Locale
import java.util.concurrent.Executors

/**
 * The numbers of the phone book and the position of the phone. Each asks for
 * its permission when first used, never before.
 */
class NearbyChannel(private val activity: Activity) : MethodChannel.MethodCallHandler {
    private val main = Handler(Looper.getMainLooper())
    private val waiting = mutableMapOf<Int, (Boolean) -> Unit>()

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "contacts" -> withPermission(
                CONTACTS,
                arrayOf(Manifest.permission.READ_CONTACTS),
                call.argument<Boolean>("ask") != false,
            ) { granted -> if (granted) numbers(result) else result.success(null) }
            "position" -> {
                val precise = call.argument<Boolean>("precise") == true
                val wanted =
                    if (precise) {
                        arrayOf(
                            Manifest.permission.ACCESS_FINE_LOCATION,
                            Manifest.permission.ACCESS_COARSE_LOCATION,
                        )
                    } else {
                        arrayOf(Manifest.permission.ACCESS_COARSE_LOCATION)
                    }
                withPermission(LOCATION, wanted, call.argument<Boolean>("ask") != false) { granted ->
                    if (granted) position(result) else result.success(null)
                }
            }
            else -> result.notImplemented()
        }
    }

    /** The answer of the system to one of the two questions above. */
    fun answered(code: Int, results: IntArray) {
        // One yes is enough: an approximate position is a position.
        waiting.remove(code)?.invoke(results.any { it == PackageManager.PERMISSION_GRANTED })
    }

    private fun withPermission(
        code: Int,
        names: Array<String>,
        ask: Boolean,
        then: (Boolean) -> Unit,
    ) {
        val held = Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
            names.any { activity.checkSelfPermission(it) == PackageManager.PERMISSION_GRANTED }
        if (held) return then(true)
        if (!ask || waiting.containsKey(code)) return then(false)
        waiting[code] = then
        activity.requestPermissions(names, code)
    }

    // Numbers written without a country code are those of the SIM's country.
    private fun country(): String {
        val phone = activity.getSystemService(TelephonyManager::class.java)
        val code = phone?.simCountryIso?.ifEmpty { null }
            ?: phone?.networkCountryIso?.ifEmpty { null }
            ?: Locale.getDefault().country
        return code.uppercase(Locale.ROOT)
    }

    private fun numbers(result: MethodChannel.Result) {
        val country = country()
        Executors.newSingleThreadExecutor().execute {
            val found = LinkedHashSet<String>()
            try {
                val columns = arrayOf(
                    ContactsContract.CommonDataKinds.Phone.NUMBER,
                    ContactsContract.CommonDataKinds.Phone.NORMALIZED_NUMBER,
                )
                activity.contentResolver.query(
                    ContactsContract.CommonDataKinds.Phone.CONTENT_URI,
                    columns,
                    null,
                    null,
                    null,
                )?.use { rows ->
                    while (rows.moveToNext() && found.size < MAX_NUMBERS) {
                        val typed = rows.getString(0) ?: continue
                        val full = PhoneNumberUtils.formatNumberToE164(typed, country)
                            ?: rows.getString(1)
                        if (full != null) found.add(full)
                    }
                }
                main.post { result.success(found.toList()) }
            } catch (error: Exception) {
                main.post { result.success(null) }
            }
        }
    }

    @SuppressLint("MissingPermission")
    private fun position(result: MethodChannel.Result) {
        val manager = activity.getSystemService(LocationManager::class.java)
        val providers = listOf("fused", LocationManager.NETWORK_PROVIDER, LocationManager.GPS_PROVIDER)
            .filter { runCatching { manager.isProviderEnabled(it) }.getOrDefault(false) }
        if (providers.isEmpty()) return result.success(mapOf("off" to true))

        var done = false
        val listeners = mutableListOf<LocationListener>()
        fun finish(location: Location?) {
            if (done) return
            done = true
            listeners.forEach { manager.removeUpdates(it) }
            result.success(
                location?.let { mapOf("lat" to it.latitude, "lng" to it.longitude) },
            )
        }
        try {
            for (provider in providers) {
                // Every method spelled out: older Androids have no defaults.
                val listener = object : LocationListener {
                    override fun onLocationChanged(location: Location) = finish(location)
                    override fun onProviderEnabled(provider: String) {}
                    override fun onProviderDisabled(provider: String) {}

                    @Deprecated("Asked by Android before 11")
                    override fun onStatusChanged(
                        provider: String?,
                        status: Int,
                        extras: android.os.Bundle?,
                    ) {}
                }
                listeners.add(listener)
                manager.requestLocationUpdates(provider, 0L, 0f, listener, Looper.getMainLooper())
            }
        } catch (error: SecurityException) {
            // Only an approximate position was allowed: the others still answer.
        }
        main.postDelayed(
            {
                finish(
                    providers.mapNotNull {
                        runCatching { manager.getLastKnownLocation(it) }.getOrNull()
                    }.maxByOrNull { it.time },
                )
            },
            WAIT_MILLIS,
        )
    }

    companion object {
        const val CONTACTS = 4101
        const val LOCATION = 4102
        private const val MAX_NUMBERS = 3000
        private const val WAIT_MILLIS = 15_000L
    }
}
