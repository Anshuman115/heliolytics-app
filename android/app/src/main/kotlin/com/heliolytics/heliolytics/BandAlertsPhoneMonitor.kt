package com.heliolytics.heliolytics

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.telephony.PhoneStateListener
import android.telephony.TelephonyCallback
import android.telephony.TelephonyManager
import androidx.core.app.ActivityCompat

/**
 * Emits one ring per call. Answered and ended calls are separate events so the
 * Dart side can tell "this source stopped ringing" from "the call is answered".
 */
class BandAlertsPhoneMonitor(private val context: Context) {
    private val telephony =
        context.getSystemService(Context.TELEPHONY_SERVICE) as TelephonyManager?
    private var ringing = false
    private var started = false

    private val telephonyCallback =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            object : TelephonyCallback(), TelephonyCallback.CallStateListener {
                override fun onCallStateChanged(state: Int) {
                    handleState(state, null)
                }
            }
        } else {
            null
        }

    @Suppress("DEPRECATION")
    private val phoneStateListener = object : PhoneStateListener() {
        override fun onCallStateChanged(state: Int, phoneNumber: String?) {
            handleState(state, phoneNumber)
        }
    }

    fun start() {
        if (started) return
        if (!hasPhonePermission()) return
        started = true
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && telephonyCallback != null) {
            telephony?.registerTelephonyCallback(context.mainExecutor, telephonyCallback)
        } else {
            @Suppress("DEPRECATION")
            telephony?.listen(phoneStateListener, PhoneStateListener.LISTEN_CALL_STATE)
        }
    }

    fun stop() {
        if (started) {
            started = false
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && telephonyCallback != null) {
                telephony?.unregisterTelephonyCallback(telephonyCallback)
            } else {
                @Suppress("DEPRECATION")
                telephony?.listen(phoneStateListener, PhoneStateListener.LISTEN_NONE)
            }
        }
        ringing = false
    }

    private fun hasPhonePermission(): Boolean =
        ActivityCompat.checkSelfPermission(
            context,
            Manifest.permission.READ_PHONE_STATE,
        ) == PackageManager.PERMISSION_GRANTED

    private fun handleState(state: Int, number: String?) {
        when (state) {
            TelephonyManager.CALL_STATE_RINGING -> {
                if (ringing) return
                ringing = true
                BandAlertsEventHub.emit(
                    "call_ring",
                    mapOf(
                        "callerName" to (number ?: ""),
                        "callerNumber" to (number ?: ""),
                        "source" to SOURCE,
                    ),
                )
            }
            TelephonyManager.CALL_STATE_OFFHOOK -> {
                if (!ringing) return
                ringing = false
                BandAlertsEventHub.emit("call_answered", mapOf("source" to SOURCE))
            }
            TelephonyManager.CALL_STATE_IDLE -> {
                if (!ringing) return
                ringing = false
                BandAlertsEventHub.emit("call_end", mapOf("source" to SOURCE))
            }
        }
    }

    companion object {
        private const val SOURCE = "phone"
    }
}
