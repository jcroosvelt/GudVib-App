package com.gudvib.widget

import android.content.Context
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodChannel

/** Keeps what the widget shows, and redraws it. */
class GudvibWidgetPlugin : FlutterPlugin {
    private var channel: MethodChannel? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        val context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "gudvib/widget").also {
            it.setMethodCallHandler { call, result ->
                val content = call.arguments as? String
                if (call.method == "show" && content != null) {
                    context.getSharedPreferences(RecentWidget.STORE, Context.MODE_PRIVATE)
                        .edit().putString(RecentWidget.CONTENT, content).apply()
                    RecentWidget.redraw(context)
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel?.setMethodCallHandler(null)
        channel = null
    }
}
