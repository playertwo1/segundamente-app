package com.memexlab.memex.channels

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class FloatingChatChannelHandlerTest {
    @Test
    fun `only the typing modes open the keyboard`() {
        for (mode in listOf("type", "note", "todo_add")) assertTrue(mode, FloatingChatChannelHandler.opensKeyboard(mode))
        for (mode in listOf("bubble", "talk", "photo", "paste", "todo_complete:1", null)) {
            assertFalse("$mode", FloatingChatChannelHandler.opensKeyboard(mode))
        }
    }
}
