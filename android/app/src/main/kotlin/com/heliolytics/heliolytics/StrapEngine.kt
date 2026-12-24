package com.heliolytics.heliolytics

import android.content.Context
import android.util.Log
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel

/**
 * The one Flutter engine of the process, so only one Dart side can own the
 * strap. It runs with or without an activity. Main thread only.
 */
object StrapEngine {
    private const val ID = "heliolytics"
    private const val TAG = "StrapEngine"
    private const val BACKGROUND_ARG = "background"

    /** True once an activity was attached to the running engine. */
    var hasShownUi = false

    /** Activities alive over the engine; it is not released under one. */
    var activities = 0

    /** True while Dart records a workout, paused included. */
    var workoutActive = false

    fun obtain(context: Context, inBackground: Boolean = false): FlutterEngine {
        val cache = FlutterEngineCache.getInstance()
        cache.get(ID)?.let { return it }
        val app = context.applicationContext
        val engine = FlutterEngine(app)
        StrapChannels.register(engine, app)
        StrapChannels.registerEvents(engine)
        engine.dartExecutor.executeDartEntrypoint(
            DartExecutor.DartEntrypoint.createDefault(),
            if (inBackground) listOf(BACKGROUND_ARG) else emptyList(),
        )
        cache.put(ID, engine)
        return engine
    }

    /**
     * For a process Android restarted: does [wake] when no engine runs, so
     * two services restarted together start the app once.
     */
    fun wakeIfDead(context: Context, reason: String) {
        if (FlutterEngineCache.getInstance().get(ID) == null) wake(context, reason)
    }

    /**
     * Starts the app without a screen when it is not running and asks it to
     * connect. Flutter keeps the call until Dart listens.
     */
    fun wake(context: Context, reason: String) {
        Log.i(TAG, "wake: $reason")
        val engine = obtain(context, inBackground = true)
        MethodChannel(engine.dartExecutor.binaryMessenger, StrapChannels.COMPANION)
            .invokeMethod("strapInRange", null)
    }

    fun release() {
        val cache = FlutterEngineCache.getInstance()
        cache.get(ID)?.destroy()
        cache.remove(ID)
        hasShownUi = false
    }
}
