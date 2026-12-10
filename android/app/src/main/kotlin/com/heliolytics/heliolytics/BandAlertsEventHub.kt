package com.heliolytics.heliolytics

import io.flutter.plugin.common.EventChannel
import java.util.ArrayDeque

/**
 * Buffer between the Android listeners and the Dart forwarder.
 *
 * Events that arrive while Dart is not listening are held only briefly: an
 * ordinary notification is never queued, an old call is never replayed, and
 * detaching the Dart listener (a session boundary) clears the buffer.
 */
object BandAlertsEventHub {
    private const val MAX_PENDING = 32
    private const val MAX_AGE_MS = 5_000L

    private class Buffered(val payload: Map<String, Any?>, val at: Long)

    private var sink: EventChannel.EventSink? = null
    private val pending = ArrayDeque<Buffered>()

    fun setSink(events: EventChannel.EventSink?) {
        sink = events
        if (events == null) {
            // Dart session ended; nothing from it may reach the next session.
            pending.clear()
            return
        }
        val now = System.currentTimeMillis()
        while (pending.isNotEmpty()) {
            val entry = pending.removeFirst()
            if (now - entry.at > MAX_AGE_MS) continue
            events.success(entry.payload)
        }
    }

    fun emit(type: String, fields: Map<String, Any?>) {
        val payload = HashMap<String, Any?>(fields.size + 2)
        payload.putAll(fields)
        payload["type"] = type
        payload["emittedAtMillis"] = System.currentTimeMillis()
        val active = sink
        if (active == null) {
            // Notifications are never queued for a later reconnect.
            if (type == "app_notification") return
            while (pending.size >= MAX_PENDING) pending.removeFirst()
            pending.addLast(Buffered(payload, System.currentTimeMillis()))
            return
        }
        active.success(payload)
    }
}
