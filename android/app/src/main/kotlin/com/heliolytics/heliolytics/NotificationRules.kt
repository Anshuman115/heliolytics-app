package com.heliolytics.heliolytics

import android.app.Notification

/** Which phone notifications reach the strap. Plain values in, so it is unit tested. */
object NotificationRules {
    /**
     * False for what the phone itself does not alert for: the summary of a group whose messages
     * arrive on their own, a repost that asks to alert only once, and ongoing notifications.
     */
    fun alerts(flags: Int, alreadyShown: Boolean): Boolean {
        if (flags and Notification.FLAG_GROUP_SUMMARY != 0) return false
        if (flags and Notification.FLAG_ONGOING_EVENT != 0) return false
        if (flags and Notification.FLAG_FOREGROUND_SERVICE != 0) return false
        return !(alreadyShown && flags and Notification.FLAG_ONLY_ALERT_ONCE != 0)
    }

    /**
     * True while a WhatsApp call rings. A ringing call offers Decline and Answer; a call that is
     * dialling out or already answered only offers to hang up. The words in a message never count.
     */
    fun isRinging(category: String?, channelId: String?, callType: Int, actionCount: Int): Boolean {
        val isCall = category == Notification.CATEGORY_CALL ||
            channelId.orEmpty().startsWith("voip", ignoreCase = true)
        if (!isCall) return false
        if (callType != CALL_TYPE_UNKNOWN) return callType == CALL_TYPE_INCOMING
        return actionCount > 1
    }

    // Values of Notification.EXTRA_CALL_TYPE, which is public only from Android 12.
    const val EXTRA_CALL_TYPE = "android.callType"
    const val CALL_TYPE_UNKNOWN = 0
    private const val CALL_TYPE_INCOMING = 1
}
