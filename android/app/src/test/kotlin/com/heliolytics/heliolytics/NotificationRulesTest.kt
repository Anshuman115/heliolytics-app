package com.heliolytics.heliolytics

import android.app.Notification
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class NotificationRulesTest {
    @Test
    fun aMessageAlertsAndItsGroupSummaryDoesNot() {
        assertTrue(NotificationRules.alerts(0, alreadyShown = false))
        assertTrue(NotificationRules.alerts(0, alreadyShown = true))
        assertFalse(NotificationRules.alerts(Notification.FLAG_GROUP_SUMMARY, false))
    }

    @Test
    fun aRepostThatAlertsOnceIsQuietButItsFirstPostIsNot() {
        val once = Notification.FLAG_ONLY_ALERT_ONCE
        assertTrue(NotificationRules.alerts(once, alreadyShown = false))
        assertFalse(NotificationRules.alerts(once, alreadyShown = true))
    }

    @Test
    fun ongoingNotificationsStayOnThePhone() {
        assertFalse(NotificationRules.alerts(Notification.FLAG_ONGOING_EVENT, false))
        assertFalse(NotificationRules.alerts(Notification.FLAG_FOREGROUND_SERVICE, false))
    }

    @Test
    fun onlyACallWithAnswerAndDeclineRings() {
        fun ringing(type: Int, actions: Int, category: String? = "call") =
            NotificationRules.isRinging(category, "voip_notification_9", type, actions)

        assertTrue(ringing(type = 1, actions = 0))
        assertTrue(ringing(type = 0, actions = 2))
        assertTrue(ringing(type = 0, actions = 2, category = null))
        assertFalse("answered or dialling out", ringing(type = 2, actions = 2))
        assertFalse("one hang up button", ringing(type = 0, actions = 1))
    }

    @Test
    fun aMessageOrAMissedCallNeverRings() {
        assertFalse(NotificationRules.isRinging("msg", "group_chat_defaults_4", 0, 3))
        assertFalse(NotificationRules.isRinging("missed_call", "missed_calls", 0, 2))
    }
}
