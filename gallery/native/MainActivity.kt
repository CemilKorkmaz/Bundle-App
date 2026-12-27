package com.cemil.bundle.gallery

import android.content.ContentResolver
import android.media.RingtoneManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.TimeZone

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // The workout template originally supplied this channel in its activity.
        // Keep it in the shared host as well, otherwise its async main cannot start.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dexterx.dev/workout")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getTimeZoneName" -> result.success(TimeZone.getDefault().id)
                    "getAlarmUri" -> result.success(RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)?.toString())
                    "drawableToUri" -> {
                        val name = call.arguments as? String
                        val id = resources.getIdentifier(name, "drawable", packageName)
                        if (id == 0) result.error("resource_not_found", "Drawable not found: $name", null)
                        else result.success("${ContentResolver.SCHEME_ANDROID_RESOURCE}://$packageName/drawable/$name")
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
