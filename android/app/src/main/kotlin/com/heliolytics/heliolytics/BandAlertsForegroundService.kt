package com.heliolytics.heliolytics

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat

/**
 * Keeps the strap link alive for alerts. One instance owns one phone monitor
 * for its whole life; repeated starts reuse it instead of adding listeners.
 */
class BandAlertsForegroundService : Service() {
    private var phoneMonitor: BandAlertsPhoneMonitor? = null

    override fun onBind(intent: Intent?): IBinder? = null

    /** Android may restart this service in a new process: nothing runs Dart. */
    override fun onCreate() {
        super.onCreate()
        StrapEngine.wakeIfDead(this, "alerts service restarted")
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        createChannel()
        if (!enterForeground()) return START_NOT_STICKY
        if (phoneMonitor == null) {
            phoneMonitor = BandAlertsPhoneMonitor(this).also { it.start() }
        }
        running = true
        instance = this
        replyStart(null)
        return START_STICKY
    }

    private fun buildNotification(): Notification {
        val launch = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("Band alerts active")
            .setContentText(
                if (strapConnected) {
                    "Heliolytics is connected to your strap"
                } else {
                    "Waiting for your strap"
                },
            )
            .setSmallIcon(R.drawable.ic_stat_heliolytics)
            .setContentIntent(launch)
            .setOngoing(true)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .build()
    }

    private fun enterForeground(): Boolean {
        val notification = buildNotification()
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    NOTIFICATION_ID,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE,
                )
            } else {
                startForeground(NOTIFICATION_ID, notification)
            }
            true
        } catch (e: Exception) {
            // Android refused the service (background start or missing type).
            // The Dart side must not present this as forwarding.
            replyStart(e.message ?: "Band alerts service could not start")
            stopSelf()
            false
        }
    }

    override fun onDestroy() {
        phoneMonitor?.stop()
        phoneMonitor = null
        running = false
        instance = null
        stopForeground(STOP_FOREGROUND_REMOVE)
        super.onDestroy()
    }

    private fun createChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val mgr = getSystemService(NotificationManager::class.java) ?: return
        val channel = NotificationChannel(
            CHANNEL_ID,
            "Band alerts",
            NotificationManager.IMPORTANCE_LOW,
        )
        channel.description = "Keeps strap connection alive for alerts"
        mgr.createNotificationChannel(channel)
    }

    companion object {
        const val CHANNEL_ID = "band_alerts"
        private const val NOTIFICATION_ID = 41001

        @Volatile
        private var running = false
        val isRunning get() = running

        /** Both are touched on the main thread only. */
        private var instance: BandAlertsForegroundService? = null
        private var strapConnected = false

        /** Sets what the notification says about the strap. */
        fun setStrapConnected(connected: Boolean) {
            if (strapConnected == connected) return
            strapConnected = connected
            val service = instance ?: return
            service.getSystemService(NotificationManager::class.java)
                ?.notify(NOTIFICATION_ID, service.buildNotification())
        }

        private var pendingStart: ((String?) -> Unit)? = null

        private fun replyStart(error: String?) {
            val callback = pendingStart ?: return
            pendingStart = null
            callback(error)
        }

        /** Starts the service and reports the real outcome, not just the request. */
        fun start(context: Context, onStarted: (String?) -> Unit) {
            if (running) {
                onStarted(null)
                return
            }
            pendingStart = onStarted
            try {
                val intent = Intent(context, BandAlertsForegroundService::class.java)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    context.startForegroundService(intent)
                } else {
                    context.startService(intent)
                }
            } catch (e: Exception) {
                pendingStart = null
                onStarted(e.message ?: "Band alerts service could not start")
            }
        }

        fun stop(context: Context) {
            pendingStart = null
            running = false
            instance = null
            strapConnected = false
            context.stopService(Intent(context, BandAlertsForegroundService::class.java))
        }
    }
}
