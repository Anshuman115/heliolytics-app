package com.heliolytics.heliolytics

import android.app.Activity
import android.bluetooth.le.ScanFilter
import android.companion.AssociationRequest
import android.companion.BluetoothDeviceFilter
import android.companion.BluetoothLeDeviceFilter
import android.companion.CompanionDeviceManager
import android.companion.ObservingDevicePresenceRequest
import android.content.Context
import android.content.IntentSender
import android.content.pm.PackageManager
import android.os.Build
import android.util.Log
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

/** The Android companion association with the paired strap. Main thread only. */
object CompanionLink {
    const val FAILED = "failed"
    private const val LINKED = "linked"
    private const val DECLINED = "declined"
    private const val NOT_FOUND = "notFound"
    private const val TAG = "CompanionLink"
    private const val REQUEST_CODE = 0x4C4B

    /** `CompanionDeviceManager.RESULT_*`, named constants from API 34. */
    private const val RESULT_USER_REJECTED = 1
    private const val RESULT_DISCOVERY_TIMEOUT = 2

    private class Association(val id: Int?, val mac: String)

    private var pending: MethodChannel.Result? = null

    private fun manager(context: Context): CompanionDeviceManager? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            context.packageManager.hasSystemFeature(PackageManager.FEATURE_COMPANION_DEVICE_SETUP)
        ) {
            context.getSystemService(CompanionDeviceManager::class.java)
        } else {
            null
        }

    @Suppress("DEPRECATION")
    private fun associations(manager: CompanionDeviceManager): List<Association> =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            manager.myAssociations.mapNotNull { info ->
                info.deviceMacAddress?.let {
                    Association(info.id, it.toString().uppercase(Locale.ROOT))
                }
            }
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.associations.map { Association(null, it) }
        } else {
            emptyList()
        }

    fun isLinked(context: Context): Boolean =
        manager(context)?.let { associations(it).isNotEmpty() } ?: false

    /**
     * What the OS holds for the strap at [mac] now. Associations with other
     * straps are removed, and presence observation is asked for again.
     */
    fun status(context: Context, mac: String?): Map<String, Any?> {
        val manager = manager(context)
            ?: return mapOf("supported" to false, "linked" to false)
        val (mine, others) = associations(manager).partition {
            it.mac.equals(mac, ignoreCase = true)
        }
        others.forEach { disassociate(manager, it) }
        val association = mine.firstOrNull()
        if (association != null) observe(manager, association)
        return mapOf(
            "supported" to true,
            "linked" to (association != null),
            "id" to association?.id,
        )
    }

    @Suppress("DEPRECATION")
    private fun observe(manager: CompanionDeviceManager, association: Association) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return
        try {
            val id = association.id
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.BAKLAVA && id != null) {
                manager.startObservingDevicePresence(
                    ObservingDevicePresenceRequest.Builder().setAssociationId(id).build(),
                )
            } else {
                manager.startObservingDevicePresence(association.mac)
            }
        } catch (e: Exception) {
            Log.w(TAG, "presence observation not started", e)
        }
    }

    @Suppress("DEPRECATION")
    private fun disassociate(manager: CompanionDeviceManager, association: Association) {
        val id = association.id
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU && id != null) {
            manager.disassociate(id)
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.disassociate(association.mac)
        }
    }

    fun remove(context: Context) {
        val manager = manager(context) ?: return
        associations(manager).forEach { disassociate(manager, it) }
    }

    /**
     * Shows the system prompt for the strap at [mac]. A connected strap does
     * not advertise, so it is asked for with the classic filter, which also
     * matches connected devices, as well as with the LE scan filter.
     */
    @Suppress("DEPRECATION")
    fun associate(activity: Activity, mac: String, result: MethodChannel.Result) {
        val manager = manager(activity)
        if (manager == null || Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            result.success(FAILED)
            return
        }
        finish(FAILED)
        pending = result
        val address = mac.uppercase(Locale.ROOT)
        try {
            val request = AssociationRequest.Builder()
                .addDeviceFilter(BluetoothDeviceFilter.Builder().setAddress(address).build())
                .addDeviceFilter(
                    BluetoothLeDeviceFilter.Builder()
                        .setScanFilter(ScanFilter.Builder().setDeviceAddress(address).build())
                        .build(),
                )
                .setSingleDevice(true)
                .build()
            manager.associate(
                request,
                object : CompanionDeviceManager.Callback() {
                    private var prompted = false

                    override fun onDeviceFound(chooser: IntentSender) {
                        prompted = true
                        try {
                            activity.startIntentSenderForResult(
                                chooser, REQUEST_CODE, null, 0, 0, 0,
                            )
                        } catch (e: IntentSender.SendIntentException) {
                            Log.w(TAG, "prompt not shown", e)
                            finish(FAILED)
                        }
                    }

                    /** Once the prompt is up, its activity result is the answer. */
                    override fun onFailure(error: CharSequence?) {
                        Log.w(TAG, "association failed: $error")
                        if (!prompted) finish(FAILED)
                    }
                },
                null,
            )
        } catch (e: Exception) {
            Log.w(TAG, "association not started", e)
            finish(FAILED)
        }
    }

    fun onActivityResult(requestCode: Int, resultCode: Int): Boolean {
        if (requestCode != REQUEST_CODE) return false
        finish(
            when (resultCode) {
                Activity.RESULT_OK -> LINKED
                Activity.RESULT_CANCELED, RESULT_USER_REJECTED -> DECLINED
                RESULT_DISCOVERY_TIMEOUT -> NOT_FOUND
                else -> FAILED
            },
        )
        return true
    }

    private fun finish(outcome: String) {
        pending?.success(outcome)
        pending = null
    }
}
