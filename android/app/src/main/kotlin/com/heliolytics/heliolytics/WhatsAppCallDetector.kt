package com.heliolytics.heliolytics

import android.app.Notification
import android.service.notification.StatusBarNotification

object WhatsAppCallDetector {
    private val packages = setOf("com.whatsapp", "com.whatsapp.w4b")

    fun isWhatsAppPackage(packageName: String): Boolean = packageName in packages

    fun isIncomingCall(sbn: StatusBarNotification): Boolean {
        if (!isWhatsAppPackage(sbn.packageName)) return false
        val notification = sbn.notification ?: return false
        val extras = notification.extras ?: return false

        return NotificationRules.isRinging(
            category = notification.category,
            channelId = notification.channelId,
            callType = extras.getInt(
                NotificationRules.EXTRA_CALL_TYPE,
                NotificationRules.CALL_TYPE_UNKNOWN,
            ),
            actionCount = notification.actions?.size ?: 0,
        )
    }

    fun callerName(sbn: StatusBarNotification): String {
        val extras = sbn.notification?.extras ?: return ""
        return extras.getCharSequence(Notification.EXTRA_TITLE)?.toString()?.trim() ?: ""
    }
}
