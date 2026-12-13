package com.memexlab.memex

import android.security.NetworkSecurityPolicy
import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Assert.fail
import org.junit.Test
import org.junit.runner.RunWith
import java.io.BufferedReader
import java.io.IOException
import java.io.InputStreamReader
import java.net.HttpURLConnection
import java.net.InetAddress
import java.net.ServerSocket
import java.net.URL
import java.util.concurrent.Executors
import javax.net.ssl.HttpsURLConnection

@RunWith(AndroidJUnit4::class)
class NetworkSecurityConfigTest {
    @Test
    fun policyPermitsCleartextOnlyForLoopback() {
        val policy = NetworkSecurityPolicy.getInstance()
        assertFalse(policy.isCleartextTrafficPermitted)
        assertTrue(policy.isCleartextTrafficPermitted("localhost"))
        assertTrue(policy.isCleartextTrafficPermitted("127.0.0.1"))
        assertFalse(policy.isCleartextTrafficPermitted("example.com"))
        assertFalse(policy.isCleartextTrafficPermitted("sub.localhost"))
    }

    @Test
    fun httpToLocalhostAndLoopbackIpSucceed() {
        val server = ServerSocket(0, 2, InetAddress.getByName("127.0.0.1"))
        val executor = Executors.newSingleThreadExecutor()
        try {
            val future = executor.submit {
                repeat(2) {
                    server.accept().use { socket ->
                        val reader = BufferedReader(InputStreamReader(socket.getInputStream()))
                        while (true) {
                            val line = reader.readLine() ?: break
                            if (line.isEmpty()) break
                        }
                        val response = "HTTP/1.1 200 OK\r\nContent-Length: 2\r\nConnection: close\r\n\r\nok"
                        socket.getOutputStream().write(response.toByteArray(Charsets.US_ASCII))
                        socket.getOutputStream().flush()
                    }
                }
            }

            for (host in listOf("127.0.0.1", "localhost")) {
                val conn = URL("http://$host:${server.localPort}/health").openConnection() as HttpURLConnection
                conn.connectTimeout = 3000
                conn.readTimeout = 3000
                try {
                    assertEquals(200, conn.responseCode)
                } finally {
                    conn.disconnect()
                }
            }
            future.get()
        } finally {
            executor.shutdownNow()
            server.close()
        }
    }

    @Test
    fun externalHttpIsBlockedByCleartextPolicy() {
        val conn = URL("http://example.com/").openConnection() as HttpURLConnection
        conn.connectTimeout = 3000
        conn.readTimeout = 3000
        try {
            conn.connect()
            fail("Expected external cleartext HTTP to be blocked")
        } catch (e: IOException) {
            val msg = e.message.orEmpty()
            assertTrue(
                "Expected CLEARTEXT policy error, got: ${e.javaClass.name}: $msg",
                msg.contains("CLEARTEXT", ignoreCase = true)
            )
        } finally {
            conn.disconnect()
        }
    }

    @Test
    fun externalHttpsSucceeds() {
        val conn = URL("https://example.com/").openConnection() as HttpsURLConnection
        conn.connectTimeout = 5000
        conn.readTimeout = 5000
        try {
            val code = conn.responseCode
            assertTrue("Expected 2xx/3xx HTTPS status, got $code", code in 200..399)
        } finally {
            conn.disconnect()
        }
    }
}
