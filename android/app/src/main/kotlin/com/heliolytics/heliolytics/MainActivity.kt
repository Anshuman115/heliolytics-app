package com.heliolytics.heliolytics

import android.Manifest
import android.bluetooth.BluetoothAdapter
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.app.ActivityCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.atomic.AtomicBoolean

class MainActivity : FlutterFragmentActivity() {
    private val channelName = "com.heliolytics/band_alerts"
    private val eventChannel = "com.heliolytics/band_alerts_events"

    companion object {
        private const val SERVICE_START_TIMEOUT_MS = 3_000L
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isNotificationListenerEnabled" -> {
                        result.success(isNotificationListenerEnabled())
                    }
                    "openNotificationListenerSettings" -> {
                        startActivity(Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS))
                        result.success(null)
                    }
                    "startForegroundService" -> startAlertsService(result)
                    "stopForegroundService" -> {
                        BandAlertsForegroundService.stop(this)
                        result.success(null)
                    }
                    "setStrapConnected" -> {
                        BandAlertsForegroundService.setStrapConnected(call.arguments == true)
                        result.success(null)
                    }
                    "getBluetoothAdapterName" -> {
                        result.success(readBluetoothAdapterName())
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.heliolytics/phone")
            .setMethodCallHandler { call, result ->
                if (call.method == "model") {
                    result.success("${Build.MANUFACTURER} ${Build.MODEL}")
                } else {
                    result.notImplemented()
                }
            }
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, eventChannel)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    BandAlertsEventHub.setSink(events)
                }

                override fun onCancel(arguments: Any?) {
                    BandAlertsEventHub.setSink(null)
                }
            })
    }

    /**
     * Answers once: the service reports its real start result, or a timeout
     * stops the Dart side from waiting forever.
     */
    private fun startAlertsService(result: MethodChannel.Result) {
        val replied = AtomicBoolean(false)
        fun reply(error: String?) {
            if (!replied.compareAndSet(false, true)) return
            if (error == null) {
                result.success(null)
            } else {
                result.error("band_alerts_service", error, null)
            }
        }
        Handler(Looper.getMainLooper()).postDelayed(
            { reply("Band alerts service did not start") },
            SERVICE_START_TIMEOUT_MS,
        )
        BandAlertsForegroundService.start(this) { error ->
            runOnUiThread { reply(error) }
        }
    }

    private fun isNotificationListenerEnabled(): Boolean {
        val flat = Settings.Secure.getString(
            contentResolver,
            "enabled_notification_listeners",
        ) ?: return false
        val component = ComponentName(this, BandAlertsNotificationListener::class.java)
        return flat.contains(component.flattenToString())
    }

    private fun readBluetoothAdapterName(): String? {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
            ActivityCompat.checkSelfPermission(this, Manifest.permission.BLUETOOTH_CONNECT)
            != PackageManager.PERMISSION_GRANTED
        ) {
            return null
        }
        return BluetoothAdapter.getDefaultAdapter()?.name
    }
}
