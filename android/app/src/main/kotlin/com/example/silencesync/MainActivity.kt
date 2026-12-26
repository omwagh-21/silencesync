package com.example.silencesync

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var authLinkChannel: MethodChannel? = null
    private var pendingAuthLink: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        flutterEngine.plugins.add(SoundSchedulerPlugin())

        if (intent?.action == Intent.ACTION_VIEW) {
            pendingAuthLink = intent.dataString
        }

        authLinkChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.example.silencesync/auth_links"
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                if (call.method == "getInitialLink") {
                    result.success(pendingAuthLink)
                    pendingAuthLink = null
                } else {
                    result.notImplemented()
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (intent.action == Intent.ACTION_VIEW) {
            val link = intent.dataString
            if (!link.isNullOrEmpty()) {
                authLinkChannel?.invokeMethod("onLink", link)
            }
        }
    }
}
