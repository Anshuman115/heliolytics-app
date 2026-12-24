package com.heliolytics.heliolytics

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterFragmentActivity() {
    private var restored = false

    override fun onCreate(savedInstanceState: Bundle?) {
        restored = savedInstanceState != null
        StrapEngine.activities++
        StrapEngine.obtain(this)
        super.onCreate(savedInstanceState)
    }

    // An engine given by provideFlutterEngine is destroyed with the activity.
    override fun getCachedEngineId(): String = StrapEngine.ID

    override fun shouldDestroyEngineWithHost() = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        StrapChannels.register(flutterEngine, this)
        // Dart reads the launch intent once, so a tap that reopens a running
        // app is handed to the plugins as a new intent.
        if (StrapEngine.hasShownUi && !restored &&
            intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY == 0
        ) {
            flutterEngine.activityControlSurface.onNewIntent(intent)
        }
        StrapEngine.hasShownUi = true
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        StrapChannels.register(flutterEngine, applicationContext)
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (!CompanionLink.onActivityResult(requestCode, resultCode)) {
            super.onActivityResult(requestCode, resultCode, data)
        }
    }

    /**
     * The app keeps running unseen only for band alerts, the background link
     * or a workout that is not finished.
     */
    override fun onDestroy() {
        super.onDestroy()
        if (--StrapEngine.activities == 0 &&
            isFinishing &&
            !BandAlertsForegroundService.isRunning &&
            !CompanionLink.isLinked(this) &&
            !StrapEngine.workoutActive
        ) {
            StrapEngine.release()
        }
    }
}
