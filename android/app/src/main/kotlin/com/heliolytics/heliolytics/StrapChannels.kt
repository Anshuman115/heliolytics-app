package com.heliolytics.heliolytics

import android.Manifest
import android.app.Activity
import android.bluetooth.BluetoothAdapter
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.app.ActivityCompat
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.atomic.AtomicBoolean

/**
 * The app's own platform channels. The method channels are registered with the
 * application context for a background start and again with the activity
 * while one is attached.
 */
object StrapChannels {
    const val COMPANION = "com.heliolytics/companion"
    private const val BAND_ALERTS = "com.heliolytics/band_alerts"
    private const val BAND_ALERTS_EVENTS = "com.heliolytics/band_alerts_events"
    private const val PHONE = "com.heliolytics/phone"
    private const val SERVICE_START_TIMEOUT_MS = 3_000L

    fun register(engine: FlutterEngine, context: Context) {
        val messenger = engine.dartExecutor.binaryMessenger
        MethodChannel(messenger, BAND_ALERTS).setMethodCallHandler { call, result ->
            when (call.method) {
                "isNotificationListenerEnabled" -> {
                    result.success(isNotificationListenerEnabled(context))
                }
                "openNotificationListenerSettings" -> {
                    context.startActivity(
                        Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS),
                    )
                    result.success(null)
                }
                "startForegroundService" -> startAlertsService(context, result)
                "stopForegroundService" -> {
                    BandAlertsForegroundService.stop(context)
                    result.success(null)
                }
                "setStrapConnected" -> {
                    BandAlertsForegroundService.setStrapConnected(call.arguments == true)
                    result.success(null)
                }
                "getBluetoothAdapterName" -> {
                    result.success(readBluetoothAdapterName(context))
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(messenger, COMPANION).setMethodCallHandler { call, result ->
            val mac = call.arguments as? String
            when (call.method) {
                "status" -> result.success(CompanionLink.status(context, mac))
                "link" -> if (context is Activity && mac != null) {
                    CompanionLink.associate(context, mac, result)
                } else {
                    result.success(CompanionLink.FAILED)
                }
                "unlink" -> {
                    CompanionLink.remove(context)
                    result.success(null)
                }
                "setWorkoutActive" -> {
                    StrapEngine.workoutActive = call.arguments == true
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(messenger, PHONE).setMethodCallHandler { call, result ->
            when (call.method) {
                "model" -> result.success("${Build.MANUFACTURER} ${Build.MODEL}")
                "androidVersion" -> result.success(Build.VERSION.RELEASE)
                else -> result.notImplemented()
            }
        }
    }

    /** Once per engine: a second handler would lose the open stream. */
    fun registerEvents(engine: FlutterEngine) {
        EventChannel(engine.dartExecutor.binaryMessenger, BAND_ALERTS_EVENTS)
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
    private fun startAlertsService(context: Context, result: MethodChannel.Result) {
        val main = Handler(Looper.getMainLooper())
        val replied = AtomicBoolean(false)
        fun reply(error: String?) {
            if (!replied.compareAndSet(false, true)) return
            if (error == null) {
                result.success(null)
            } else {
                result.error("band_alerts_service", error, null)
            }
        }
        main.postDelayed(
            { reply("Band alerts service did not start") },
            SERVICE_START_TIMEOUT_MS,
        )
        BandAlertsForegroundService.start(context) { error ->
            main.post { reply(error) }
        }
    }

    private fun isNotificationListenerEnabled(context: Context): Boolean {
        val flat = Settings.Secure.getString(
            context.contentResolver,
            "enabled_notification_listeners",
        ) ?: return false
        val component = ComponentName(context, BandAlertsNotificationListener::class.java)
        return flat.contains(component.flattenToString())
    }

    private fun readBluetoothAdapterName(context: Context): String? {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
            ActivityCompat.checkSelfPermission(context, Manifest.permission.BLUETOOTH_CONNECT)
            != PackageManager.PERMISSION_GRANTED
        ) {
            return null
        }
        return BluetoothAdapter.getDefaultAdapter()?.name
    }
}
