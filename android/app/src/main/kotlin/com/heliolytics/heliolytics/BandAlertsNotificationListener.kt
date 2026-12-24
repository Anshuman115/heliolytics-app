package com.heliolytics.heliolytics

import android.app.Notification
import android.os.Bundle
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification

class BandAlertsNotificationListener : NotificationListenerService() {
    private val activeWhatsAppCalls = mutableSetOf<String>()

    /** Keys of the notifications in the shade, to tell a new one from a repost. */
    private val shown = mutableSetOf<String>()

    override fun onListenerConnected() {
        shown.clear()
        activeNotifications?.forEach { shown.add(it.key) }
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        if (sbn == null) return
        if (sbn.packageName == packageName) return
        val alreadyShown = !shown.add(sbn.key)

        if (WhatsAppCallDetector.isIncomingCall(sbn)) {
            val key = sbn.key
            if (activeWhatsAppCalls.add(key)) {
                BandAlertsEventHub.emit(
                    "call_ring",
                    mapOf(
                        "callerName" to WhatsAppCallDetector.callerName(sbn),
                        "callerNumber" to "",
                        "source" to sbn.packageName,
                    ),
                )
            }
            return
        }
        if (activeWhatsAppCalls.remove(sbn.key)) {
            // The same notification without Answer: the call was taken.
            BandAlertsEventHub.emit("call_answered", mapOf("source" to sbn.packageName))
        }

        val n = sbn.notification ?: return
        if (!NotificationRules.alerts(n.flags, alreadyShown)) return

        val extras = n.extras ?: Bundle.EMPTY
        val title = readTitle(extras)
        val body = readBody(extras)
        if (title.isEmpty() && body.isEmpty()) return

        BandAlertsEventHub.emit(
            "app_notification",
            mapOf(
                "id" to sbn.id,
                "package" to sbn.packageName,
                "title" to title,
                "body" to body,
            ),
        )
    }

    override fun onNotificationRemoved(sbn: StatusBarNotification?) {
        if (sbn == null) return
        val key = sbn.key
        shown.remove(key)
        if (!activeWhatsAppCalls.remove(key)) return
        BandAlertsEventHub.emit(
            "call_end",
            mapOf("source" to sbn.packageName),
        )
    }

    private fun readTitle(extras: Bundle): String {
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString()
        if (!title.isNullOrBlank()) return title.trim()
        val big = extras.getCharSequence(Notification.EXTRA_TITLE_BIG)?.toString()
        return big?.trim() ?: ""
    }

    private fun readBody(extras: Bundle): String {
        val text = extras.getCharSequence(Notification.EXTRA_TEXT)?.toString()
        if (!text.isNullOrBlank()) return text.trim()
        val big = extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString()
        if (!big.isNullOrBlank()) return big.trim()
        val lines = extras.getCharSequenceArray("android.textLines")
        if (lines != null && lines.isNotEmpty()) {
            return lines.mapNotNull { it?.toString()?.trim() }
                .filter { it.isNotEmpty() }
                .joinToString(" ")
        }
        return ""
    }
}
