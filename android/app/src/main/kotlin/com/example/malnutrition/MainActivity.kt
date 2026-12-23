package com.example.malnutrition

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        // Opens the developer's profile links and email (footer) in the
        // browser, the platform's app or the mail app. The other app does the
        // networking, so this app still needs no INTERNET permission.
        MethodChannel(messenger, "malnutrition/links").setMethodCallHandler { call, result ->
            if (call.method != "open") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val url = call.argument<String>("url")
            val intent = when {
                url == null -> null
                url.startsWith("https://") -> Intent(Intent.ACTION_VIEW, Uri.parse(url))
                url.startsWith("mailto:") -> Intent(Intent.ACTION_SENDTO, Uri.parse(url))
                else -> null
            }
            if (intent == null) {
                result.success(false)
                return@setMethodCallHandler
            }
            try {
                startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                result.success(true)
            } catch (e: ActivityNotFoundException) {
                result.success(false)
            }
        }

        // Remembers the language the user picked ("en" or "ar"). One setting,
        // no children's data.
        val prefs = getSharedPreferences("malnutrition_settings", Context.MODE_PRIVATE)
        MethodChannel(messenger, "malnutrition/settings").setMethodCallHandler { call, result ->
            when (call.method) {
                "getLanguage" -> result.success(prefs.getString("language", null))
                "setLanguage" -> {
                    val code = call.argument<String>("code")
                    if (code == "en" || code == "ar") {
                        prefs.edit().putString("language", code).apply()
                        result.success(true)
                    } else {
                        result.success(false)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }
}
