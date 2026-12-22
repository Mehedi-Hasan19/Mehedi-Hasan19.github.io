package com.mehedi.learnera

import android.content.Intent
import android.net.Uri
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "learnera/lock")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setLock" -> {
                        val pkgs = call.argument<List<String>>("packages") ?: emptyList()
                        val until = call.argument<Number>("until")?.toLong() ?: 0L
                        val prefs = getSharedPreferences("lock", MODE_PRIVATE)
                        prefs.edit().putStringSet("packages", pkgs.toSet()).putLong("until", until).apply()
                        if (until > System.currentTimeMillis()) {
                            startService(Intent(this, LockService::class.java))
                        } else {
                            stopService(Intent(this, LockService::class.java))
                        }
                        result.success(true)
                    }
                    "openUsageSettings" -> {
                        startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
                        result.success(true)
                    }
                    "openOverlaySettings" -> {
                        startActivity(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:$packageName")))
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
