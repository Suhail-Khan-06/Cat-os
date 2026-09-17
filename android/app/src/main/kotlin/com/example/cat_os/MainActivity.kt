package com.example.cat_os

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channel = "cat_os/battery"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channel).setMethodCallHandler {
                call,
                result ->
            if (call.method == "requestIgnoreBatteryOptimizations") {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    val pm = getSystemService(POWER_SERVICE) as PowerManager
                    if (!pm.isIgnoringBatteryOptimizations(packageName)) {
                        val intent =
                                Intent(
                                        android.provider.Settings
                                                .ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                                        Uri.parse("package:$packageName")
                                )
                        startActivity(intent)
                    }
                }
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
    }

    // Intercept the hardware back button / predictive-back gesture.
    // Flutter's own back handling runs first (pops routes, closes sheets, etc.)
    // -- this only fires when Flutter has nothing left to pop, i.e. the app
    // is about to close. At that point we send a message to Dart and let
    // it decide whether to show the confirmation dialog.
    @Deprecated("Deprecated in API 33 but needed for pre-33 back handling")
    override fun onBackPressed() {
        val messenger = flutterEngine?.dartExecutor?.binaryMessenger
        if (messenger != null) {
            MethodChannel(messenger, "cat_os/back").invokeMethod("onBack", null)
        } else {
            super.onBackPressed()
        }
    }
}
