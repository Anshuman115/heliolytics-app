package com.heliolytics.heliolytics

import android.companion.CompanionDeviceService
import android.companion.DevicePresenceEvent
import android.os.Build
import androidx.annotation.RequiresApi

/**
 * Bound by Android while the associated strap is near. It only wakes the app
 * and asks it to connect; the Dart session service owns the connection.
 */
@RequiresApi(Build.VERSION_CODES.S)
class BandCompanionService : CompanionDeviceService() {
    /**
     * After the process dies Android binds this service again but may report
     * no presence change, so being created is the request to connect.
     */
    override fun onCreate() {
        super.onCreate()
        StrapEngine.wakeIfDead(this, "companion service bound")
    }

    /** Android 12 to 15; Android 13 and later reach it through the default. */
    @Deprecated("Android 16 reports onDevicePresenceEvent")
    override fun onDeviceAppeared(address: String) {
        StrapEngine.wake(this, "strap appeared")
    }

    /** Abstract on Android 12, so it must exist. */
    @Deprecated("Android 16 reports onDevicePresenceEvent")
    override fun onDeviceDisappeared(address: String) = Unit

    @RequiresApi(Build.VERSION_CODES.BAKLAVA)
    override fun onDevicePresenceEvent(event: DevicePresenceEvent) {
        if (event.event == DevicePresenceEvent.EVENT_BLE_APPEARED ||
            event.event == DevicePresenceEvent.EVENT_BT_CONNECTED
        ) {
            StrapEngine.wake(this, "strap presence ${event.event}")
        }
    }
}
