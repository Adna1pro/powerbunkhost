package com.powerbunk.host.powerbunkhost

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        flutterEngine.platformViewsController.registry.registerViewFactory(
            StreetViewFactory.VIEW_TYPE,
            StreetViewFactory(flutterEngine.dartExecutor.binaryMessenger, lifecycle),
        )
    }
}
