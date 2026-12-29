package com.gudvib.app

import android.content.ComponentName
import android.content.pm.PackageManager
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// The fingerprint and face prompt needs a fragment activity.
class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Refuses screenshots and recordings while a protected screen is shown.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "gudvib/screen")
            .setMethodCallHandler { call, result ->
                if (call.method != "secure") {
                    result.notImplemented()
                } else {
                    if (call.arguments == true) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    }
                    result.success(null)
                }
            }
        // Which of the aliases of the manifest is on the home screen.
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
