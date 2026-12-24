package com.memexlab.memex.channels

import android.app.Activity
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.BufferedOutputStream
import java.io.FileOutputStream
import java.io.OutputStream
import java.io.RandomAccessFile
import java.nio.ByteBuffer
import java.nio.ByteOrder

/**
 * Handles `com.memexlab.memex/audio_converter` MethodChannel.
 * Converts any audio file to WAV 16 kHz mono using MediaCodec.
 */
class AudioConverterChannelHandler {

    companion object {
        private const val CHANNEL = "com.memexlab.memex/audio_converter"
        private const val TARGET_RATE = 16000
        private const val WAV_HEADER_SIZE = 44

        fun register(flutterEngine: FlutterEngine, activity: Activity) {
            MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
                .setMethodCallHandler { call, result ->
                    when (call.method) {
                        "convertToWav" -> {
                            val inputPath = call.argument<String>("inputPath")
                            val outputPath = call.argument<String>("outputPath")
                            if (inputPath == null || outputPath == null) {
                                result.error("INVALID_ARGUMENTS", "Missing inputPath or outputPath", null)
                                return@setMethodCallHandler
                            }
                            Thread {
                                try {
                                    convertToWav(inputPath, outputPath)
                                    activity.runOnUiThread { result.success(outputPath) }
                                } catch (e: Exception) {
                                    activity.runOnUiThread { result.error("CONVERT_ERROR", e.message, null) }
                                }
                            }.start()
                        }
                        else -> result.notImplemented()
                    }
                }
        }

        // -- Audio conversion logic --

        private fun convertToWav(inputPath: String, outputPath: String) {
            val extractor = MediaExtractor()
            var decoder: MediaCodec? = null
            try {
                extractor.setDataSource(inputPath)
                val track = (0 until extractor.trackCount).firstOrNull {
                    extractor.getTrackFormat(it).getString(MediaFormat.KEY_MIME)
                        ?.startsWith("audio/") == true
                } ?: throw Exception("No audio track found")
                extractor.selectTrack(track)
                val inputFormat = extractor.getTrackFormat(track)
                decoder = MediaCodec.createDecoderByType(
                    inputFormat.getString(MediaFormat.KEY_MIME)!!,
                )
                decoder.configure(inputFormat, null, null, 0)
                decoder.start()

                // Streams to disk: a long recording (50 min ≈ 96 MB of 16 kHz PCM) must
                // not be held in memory, or the whole app dies with OutOfMemoryError.
                val written = BufferedOutputStream(FileOutputStream(outputPath), 1 shl 16).use {
                    it.write(ByteArray(WAV_HEADER_SIZE))
                    decodeTo(it, extractor, decoder, inputFormat)
                }
                patchWavHeader(outputPath, written * 2)
            } finally {
                decoder?.release()
                extractor.release()
            }
        }

        /** Writes the decoded track as 16 kHz mono and returns the sample count. */
        private fun decodeTo(
            out: OutputStream,
            extractor: MediaExtractor,
            decoder: MediaCodec,
            inputFormat: MediaFormat,
        ): Long {
            var resampler = MonoResampler(
                inputFormat.getInteger(MediaFormat.KEY_SAMPLE_RATE),
                inputFormat.getInteger(MediaFormat.KEY_CHANNEL_COUNT),
            )
            var written = 0L
            val bufferInfo = MediaCodec.BufferInfo()
            var inputDone = false

            while (true) {
                if (!inputDone) {
                    val inputBufferIndex = decoder.dequeueInputBuffer(10000)
                    if (inputBufferIndex >= 0) {
                        val inputBuffer = decoder.getInputBuffer(inputBufferIndex)!!
                        val sampleSize = extractor.readSampleData(inputBuffer, 0)
                        if (sampleSize < 0) {
                            decoder.queueInputBuffer(inputBufferIndex, 0, 0, 0,
                                MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                            inputDone = true
                        } else {
                            decoder.queueInputBuffer(inputBufferIndex, 0, sampleSize,
                                extractor.sampleTime, 0)
                            extractor.advance()
                        }
                    }
                }

                val outputBufferIndex = decoder.dequeueOutputBuffer(bufferInfo, 10000)
                if (outputBufferIndex == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                    // HE-AAC decodes to twice the rate (and maybe channels) the
                    // container declares; only the decoder knows the real ones.
                    val format = decoder.outputFormat
                    resampler = MonoResampler(
                        format.getInteger(MediaFormat.KEY_SAMPLE_RATE),
                        format.getInteger(MediaFormat.KEY_CHANNEL_COUNT),
                    )
                } else if (outputBufferIndex >= 0) {
                    val outputBuffer = decoder.getOutputBuffer(outputBufferIndex)!!
                    val shortBuffer = outputBuffer.order(ByteOrder.LITTLE_ENDIAN).asShortBuffer()
                    val samples = ShortArray(shortBuffer.remaining())
                    shortBuffer.get(samples)
                    val resampled = resampler.convert(samples)
                    val bytes = ByteBuffer.allocate(resampled.size * 2).order(ByteOrder.LITTLE_ENDIAN)
                    bytes.asShortBuffer().put(resampled)
                    out.write(bytes.array())
                    written += resampled.size

                    decoder.releaseOutputBuffer(outputBufferIndex, false)
                    if (bufferInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) {
                        return written
                    }
                }
            }
        }

        /** Nearest-sample resampling to 16 kHz mono, continuous across chunks. */
        internal class MonoResampler(sampleRate: Int, private val channels: Int) {
            private val ratio = sampleRate.toDouble() / TARGET_RATE
            private var outIndex = 0L
            private var chunkStart = 0L

            fun convert(samples: ShortArray): ShortArray {
                val frames = samples.size / channels
                val end = chunkStart + frames
                val out = ShortArray((frames / ratio).toInt() + 2)
                var count = 0
                while ((outIndex * ratio).toLong() < end) {
                    val frame = ((outIndex * ratio).toLong() - chunkStart).toInt()
                    var sum = 0
                    for (ch in 0 until channels) sum += samples[frame * channels + ch]
                    out[count++] = (sum / channels).toShort()
                    outIndex++
                }
                chunkStart = end
                return out.copyOf(count)
            }
        }

        private fun patchWavHeader(path: String, dataSize: Long) {
            val header = ByteBuffer.allocate(WAV_HEADER_SIZE).order(ByteOrder.LITTLE_ENDIAN)
            header.put("RIFF".toByteArray()).putInt((36 + dataSize).toInt())
            header.put("WAVE".toByteArray()).put("fmt ".toByteArray())
            header.putInt(16).putShort(1).putShort(1)
            header.putInt(TARGET_RATE).putInt(TARGET_RATE * 2).putShort(2).putShort(16)
            header.put("data".toByteArray()).putInt(dataSize.toInt())
            RandomAccessFile(path, "rw").use { it.write(header.array()) }
        }
    }
}
