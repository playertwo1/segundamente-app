package com.memexlab.memex.channels

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class AppUpdateChannelHandlerTest {
    @Test
    fun `wifi check requires wifi transport, internet capability, and validated capability`() {
        assertTrue(
            AppUpdateChannelHandler.hasWifiInternet(
                hasWifiTransport = true,
                hasInternetCapability = true,
                hasValidatedCapability = true,
            )
        )
        assertFalse(
            AppUpdateChannelHandler.hasWifiInternet(
                hasWifiTransport = true,
                hasInternetCapability = true,
                hasValidatedCapability = false,
            )
        )
        assertFalse(
            AppUpdateChannelHandler.hasWifiInternet(
                hasWifiTransport = true,
                hasInternetCapability = false,
                hasValidatedCapability = true,
            )
        )
        assertFalse(
            AppUpdateChannelHandler.hasWifiInternet(
                hasWifiTransport = false,
                hasInternetCapability = true,
                hasValidatedCapability = true,
            )
        )
        assertFalse(
            AppUpdateChannelHandler.hasWifiInternet(
                hasWifiTransport = false,
                hasInternetCapability = false,
                hasValidatedCapability = false,
            )
        )
    }
}
