package com.paramitsolutions.gativx

import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.performScrollToNode
import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class GativxLaunchSmokeTest {
    @get:Rule
    val composeRule = createAndroidComposeRule<MainActivity>()

    @Test
    fun dashboardLaunchesAndActivityNavigationOpensTracker() {
        composeRule.onNodeWithText("GATIVX", useUnmergedTree = true).assertExists()

        composeRule.onNodeWithTag("gativx-nav-activity").performClick()

        composeRule.onNodeWithText("Activity & Workouts").assertExists()
        composeRule.onNodeWithTag("gativx-screen-content").performScrollToNode(hasText("Walk · Run · Cycle · Workout"))
        composeRule.onNodeWithText("Walk · Run · Cycle · Workout").assertExists()
        composeRule.onNodeWithText("Sign in to start walk").assertIsNotEnabled()
        composeRule.onNodeWithText("Sync saved activities").assertIsNotEnabled()
    }
}
