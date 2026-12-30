package com.powerbunk.host.powerbunkhost

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    /** Opened with "Voice search" on the app icon; the app asks once. */
    private var voiceAsked = false

    override fun onCreate(savedInstanceState: Bundle?) {
        // Coming back from Recents repeats the old intent: that is not a new
        // tap, and the microphone must not turn on by itself.
        val again = intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        voiceAsked = savedInstanceState == null && !again && intent.action == VOICE_SEARCH
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        flutterEngine.platformViewsController.registry.registerViewFactory(
            StreetViewFactory.VIEW_TYPE,
            StreetViewFactory(flutterEngine.dartExecutor.binaryMessenger, lifecycle),
        )
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "powerbunk/voice")
            .setMethodCallHandler { call, result ->
                if (call.method == "take") {
                    result.success(voiceAsked)
                    voiceAsked = false
                } else {
                    result.notImplemented()
                }
            }
    }

    private companion object {
        const val VOICE_SEARCH = "com.powerbunk.app.VOICE_SEARCH"
    }
}
