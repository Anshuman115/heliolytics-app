package com.heliolytics.heliolytics

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * An update ends the process. This starts the app again without a screen;
 * Dart decides whether the strap is to be connected.
 */
class AppUpdatedReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Intent.ACTION_MY_PACKAGE_REPLACED) return
        StrapEngine.wake(context, "app updated")
    }
}
