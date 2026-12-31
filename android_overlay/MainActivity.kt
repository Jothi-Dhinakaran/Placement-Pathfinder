package com.sarc.placement_pathfinder

import android.app.ActivityManager
import android.content.Context
import android.content.Intent
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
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
    private var picking: MethodChannel.Result? = null

    private fun isOnline(): Boolean {
        val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        val caps = cm.getNetworkCapabilities(cm.activeNetwork) ?: return false
        return caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED)
    }

    // Returns the text of the file chosen in Android's file picker.
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != 7) return super.onActivityResult(requestCode, resultCode, data)
        val reply = picking ?: return
        picking = null
        val uri = data?.data ?: return reply.success(null)
        try {
            val text = contentResolver.openInputStream(uri)!!.bufferedReader().use { it.readText() }
            reply.success(text)
        } catch (e: Exception) {
            reply.error("read", "Could not read the file", null)
        }
    }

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

    private fun setting(name: String) = Settings.Global.getInt(contentResolver, name, 0)

    // Android keeps a non-zero value when airplane mode itself turned a radio off:
    // Wi-Fi 3 and Bluetooth 2. Those count as off. Wi-Fi 2 is on during airplane mode.
    private fun wifiOn() = setting(Settings.Global.WIFI_ON) in 1..2
    private fun bluetoothOn() = setting(Settings.Global.BLUETOOTH_ON) == 1

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pathfinder/guard")
            .setMethodCallHandler { call, result ->
                val am = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
                val pinned = am.lockTaskModeState != ActivityManager.LOCK_TASK_MODE_NONE
                when (call.method) {
                    "state" -> result.success(
                        mapOf(
                            "airplane" to (setting(Settings.Global.AIRPLANE_MODE_ON) != 0),
                            "wifi" to wifiOn(),
                            "bluetooth" to bluetoothOn(),
                            "multiWindow" to isInMultiWindowMode,
                            "pinned" to pinned,
                            "focusLosses" to focusLosses,
                            "pauses" to pauses,
                            "online" to isOnline(),
                            "now" to SystemClock.elapsedRealtime()
                        )
                    )
                    "save" -> {
                        getPreferences(Context.MODE_PRIVATE).edit()
                            .putString("result", call.arguments as String)
                            .remove("progress").commit()
                        result.success(null)
                    }
                    "saveProgress" -> {
                        getPreferences(Context.MODE_PRIVATE).edit()
                            .putString("progress", call.arguments as String).commit()
                        result.success(null)
                    }
                    "loadProgress" -> result.success(
                        getPreferences(Context.MODE_PRIVATE).getString("progress", null)
                    )
                    "load" -> result.success(
                        getPreferences(Context.MODE_PRIVATE).getString("result", null)
                    )
                    "pickFile" -> {
                        picking = result
                        startActivityForResult(
                            Intent(Intent.ACTION_OPEN_DOCUMENT)
                                .addCategory(Intent.CATEGORY_OPENABLE)
                                .setType("*/*"), 7
                        )
                    }
                    "saveBank" -> {
                        getPreferences(Context.MODE_PRIVATE).edit()
                            .putString("bank", call.arguments as String?).commit()
                        result.success(null)
                    }
                    "loadBank" -> result.success(
                        getPreferences(Context.MODE_PRIVATE).getString("bank", null)
                    )
                    "saveSize" -> {
                        getPreferences(Context.MODE_PRIVATE).edit()
                            .putString("size", call.arguments as String).commit()
                        result.success(null)
                    }
                    "loadSize" -> result.success(
                        getPreferences(Context.MODE_PRIVATE).getString("size", null)
                    )
                    "saveLink" -> {
                        getPreferences(Context.MODE_PRIVATE).edit()
                            .putString("link", call.arguments as String).commit()
                        result.success(null)
                    }
                    "loadLink" -> result.success(
                        getPreferences(Context.MODE_PRIVATE).getString("link", null)
                    )
                    "clearResult" -> {
                        getPreferences(Context.MODE_PRIVATE).edit()
                            .remove("result").remove("progress").commit()
                        result.success(null)
                    }
                    "pin" -> { startLockTask(); result.success(null) }
                    "unpin" -> { if (pinned) stopLockTask(); result.success(null) }
                    else -> result.notImplemented()
                }
            }
    }
}
