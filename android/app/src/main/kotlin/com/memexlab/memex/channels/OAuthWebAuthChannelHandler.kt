package com.memexlab.memex.channels

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import androidx.activity.ComponentActivity
import androidx.activity.result.ActivityResultLauncher
import androidx.browser.auth.AuthTabIntent
import androidx.browser.customtabs.CustomTabsClient
import androidx.browser.customtabs.CustomTabsIntent
import androidx.lifecycle.DefaultLifecycleObserver
import androidx.lifecycle.LifecycleOwner
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Per-Activity OAuth web session modeled after `AndroidWebAuthSession` in
 * `collectiveidea/oauth-kmp`.
 *
 * Registers an [AuthTabIntent] Activity Result launcher eagerly at construction
 * (must be called in `Activity.onCreate` before STARTED) so redelivered results
 * survive Activity recreation. Uses Chrome Auth Tab when the browser supports
 * it and the redirect uses a custom URL scheme; falls back to a Chrome Custom
 * Tab for older browsers or loopback (`http://localhost`) redirect URIs.
 */
class AndroidWebAuthSession(
    private val activity: ComponentActivity,
    private val completionHandler: (callbackUrl: String?, errorMessage: String?) -> Unit,
) {
    private val authTabLauncher: ActivityResultLauncher<Intent> =
        AuthTabIntent.registerActivityResultLauncher(activity) { result ->
            deliverAuthTabResult(result.resultCode, result.resultUri?.toString())
        }

    internal fun deliverAuthTabResult(
        resultCode: Int,
        callbackUrl: String?,
    ) {
        when (resultCode) {
            AuthTabIntent.RESULT_OK -> completionHandler(callbackUrl, null)
            AuthTabIntent.RESULT_CANCELED -> completionHandler(null, "CANCELLED")
            else -> completionHandler(null, "Sign in failed (result code $resultCode).")
        }
    }

    fun startSignIn(
        signInUrl: String,
        redirectUrl: String,
    ) {
        val parsedSignIn = Uri.parse(signInUrl)
        val redirectScheme = redirectUrl.substringBefore("://", missingDelimiterValue = "")
        val isCustomScheme =
            redirectScheme.isNotEmpty() &&
                !redirectScheme.equals("http", ignoreCase = true) &&
                !redirectScheme.equals("https", ignoreCase = true)

        if (isCustomScheme) {
            if (isAuthTabSupported()) {
                val authTabIntent = AuthTabIntent.Builder().build()
                authTabIntent.launch(authTabLauncher, parsedSignIn, redirectScheme)
            } else {
                val customTabsIntent = CustomTabsIntent.Builder().build()
                customTabsIntent.launchUrl(activity, parsedSignIn)
            }
        } else {
            // Loopback (`http://localhost`) OAuth flows (OpenAI, Claude, Gemini)
            // often trigger Google social sign-in popups (`accounts.google.com`)
            // that stall on a blank screen inside Chrome Custom Tabs. Launch the
            // full external browser instead so existing sessions and popups work.
            val browserIntent = Intent(Intent.ACTION_VIEW, parsedSignIn).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            activity.startActivity(browserIntent)
        }
    }

    private fun isAuthTabSupported(): Boolean {
        val browserPackage = CustomTabsClient.getPackageName(activity, emptyList()) ?: return false
        return CustomTabsClient.isAuthTabSupported(activity, browserPackage)
    }
}

/**
 * App-scoped holder modeled after `CurrentActivityWebAuthSession` in
 * `collectiveidea/oauth-kmp`, exposed to Flutter via the
 * `com.memexlab.memex/oauth_web_auth` MethodChannel.
 *
 * `MainActivity.onCreate` calls [bindTo] unconditionally before STARTED so the
 * Activity Result launcher is always registered in a deterministic order.
 */
object OAuthWebAuthChannelHandler {
    private const val CHANNEL = "com.memexlab.memex/oauth_web_auth"

    private val mainHandler = Handler(Looper.getMainLooper())
    private var channel: MethodChannel? = null
    private var currentSession: AndroidWebAuthSession? = null
    private var activeCustomRedirectPrefix: String? = null

    fun bindTo(activity: ComponentActivity) {
        val session = AndroidWebAuthSession(activity) { callbackUrl, errorMessage ->
            deliverResultToDart(callbackUrl, errorMessage)
        }
        currentSession = session

        activity.lifecycle.addObserver(
            object : DefaultLifecycleObserver {
                override fun onDestroy(owner: LifecycleOwner) {
                    if (currentSession === session) {
                        currentSession = null
                    }
                    owner.lifecycle.removeObserver(this)
                }
            },
        )
    }

    fun register(flutterEngine: FlutterEngine, activity: Activity) {
        val methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        channel = methodChannel
        methodChannel.setMethodCallHandler { call: MethodCall, result: MethodChannel.Result ->
            when (call.method) {
                "startSignIn" -> handleStartSignIn(call, result)
                "cancelSignIn" -> {
                    activeCustomRedirectPrefix = null
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    /**
     * Forwards custom-scheme redirects arriving via `onNewIntent` (Custom Tab
     * fallback on browsers without Auth Tab support).
     */
    fun handleIntent(intent: Intent?): Boolean {
        val data = intent?.data ?: return false
        val url = data.toString()
        val expectedPrefix = activeCustomRedirectPrefix ?: return false
        if (!url.startsWith(expectedPrefix)) return false
        activeCustomRedirectPrefix = null
        deliverResultToDart(url, null)
        return true
    }

    private fun handleStartSignIn(call: MethodCall, result: MethodChannel.Result) {
        val signInUrl = call.argument<String>("signInUrl")
        val redirectUrl = call.argument<String>("redirectUrl")
        if (signInUrl.isNullOrBlank() || redirectUrl.isNullOrBlank()) {
            result.error("INVALID_ARGS", "signInUrl and redirectUrl are required", null)
            return
        }

        val session = currentSession
        if (session == null) {
            result.error("NO_ACTIVITY", "No active Activity bound to OAuthWebAuthChannelHandler", null)
            return
        }

        val scheme = redirectUrl.substringBefore("://", missingDelimiterValue = "")
        activeCustomRedirectPrefix =
            if (scheme.isNotEmpty() && !scheme.equals("http", true) && !scheme.equals("https", true)) {
                redirectUrl
            } else {
                null
            }

        try {
            session.startSignIn(signInUrl = signInUrl, redirectUrl = redirectUrl)
            result.success(true)
        } catch (e: Exception) {
            activeCustomRedirectPrefix = null
            result.error("LAUNCH_FAILED", e.message, null)
        }
    }

    private fun deliverResultToDart(callbackUrl: String?, errorMessage: String?) {
        activeCustomRedirectPrefix = null
        val payload = mapOf(
            "callbackUrl" to callbackUrl,
            "errorMessage" to errorMessage,
        )
        mainHandler.post {
            channel?.invokeMethod("onAuthResult", payload)
        }
    }
}
