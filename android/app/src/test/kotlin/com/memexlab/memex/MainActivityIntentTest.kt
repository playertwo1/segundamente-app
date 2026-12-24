package com.memexlab.memex

import android.content.Intent
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class MainActivityIntentTest {
    private val history = Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY

    @Test
    fun `an old shared or opened file is not handled twice`() {
        assertTrue(isReplayedFileIntent(true, Intent.ACTION_SEND, 0))
        assertTrue(isReplayedFileIntent(false, Intent.ACTION_VIEW, history))
    }

    @Test
    fun `new files and other intents are kept`() {
        assertFalse(isReplayedFileIntent(false, Intent.ACTION_VIEW, 0))
        assertFalse(isReplayedFileIntent(true, Intent.ACTION_MAIN, history))
        assertFalse(isReplayedFileIntent(true, null, history))
    }
}
