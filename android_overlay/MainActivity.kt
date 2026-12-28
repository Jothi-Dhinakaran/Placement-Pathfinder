package com.sarc.placement_pathfinder

import android.app.ActivityManager
import android.content.Context
import android.os.Build
import android.os.Bundle
import android.os.SystemClock
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var focusLosses = 0
    private var pauses = 0

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(
            WindowManager.LayoutParams.FLAG_SECURE or
                WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
        )
        if (Build.VERSION.SDK_INT >= 31) window.setHideOverlayWindows(true)
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (!hasFocus) focusLosses++
    }

    override fun onPause() {
        pauses++
        super.onPause()
    }

    private fun isOn(name: String) = Settings.Global.getInt(contentResolver, name, 0) != 0

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pathfinder/guard")
            .setMethodCallHandler { call, result ->
                val am = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
                val pinned = am.lockTaskModeState != ActivityManager.LOCK_TASK_MODE_NONE
                when (call.method) {
                    "state" -> result.success(
                        mapOf(
                            "airplane" to isOn(Settings.Global.AIRPLANE_MODE_ON),
                            "wifi" to isOn(Settings.Global.WIFI_ON),
                            "bluetooth" to isOn(Settings.Global.BLUETOOTH_ON),
                            "multiWindow" to isInMultiWindowMode,
                            "pinned" to pinned,
                            "focusLosses" to focusLosses,
                            "pauses" to pauses,
                            "now" to SystemClock.elapsedRealtime()
                        )
                    )
                    "save" -> {
                        getPreferences(Context.MODE_PRIVATE).edit()
                            .putString("result", call.arguments as String).commit()
                        result.success(null)
                    }
                    "load" -> result.success(
                        getPreferences(Context.MODE_PRIVATE).getString("result", null)
                    )
                    "pin" -> { startLockTask(); result.success(null) }
                    "unpin" -> { if (pinned) stopLockTask(); result.success(null) }
                    else -> result.notImplemented()
                }
            }
    }
}
