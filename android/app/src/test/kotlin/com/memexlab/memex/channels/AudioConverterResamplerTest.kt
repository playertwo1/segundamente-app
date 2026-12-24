package com.memexlab.memex.channels

import com.memexlab.memex.channels.AudioConverterChannelHandler.Companion.MonoResampler
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Test

class AudioConverterResamplerTest {
    @Test
    fun `one second stays one second whatever the chunks`() {
        val resampler = MonoResampler(44100, 2)
        val chunk = 1024
        var frames = 0
        var out = 0
        while (frames < 44100) {
            val size = minOf(chunk, 44100 - frames)
            out += resampler.convert(ShortArray(size * 2)).size
            frames += size
        }
        assertEquals(16000, out)
    }

    @Test
    fun `channels are averaged and higher rates are thinned out`() {
        assertArrayEquals(
            shortArrayOf(15, 100),
            MonoResampler(32000, 2).convert(shortArrayOf(10, 20, 1, 1, 100, 100, 1, 1)),
        )
    }
}
