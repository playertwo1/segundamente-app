package com.memexlab.memex

import android.content.Intent
import android.os.Bundle
import android.view.WindowManager
import android.view.inputmethod.InputMethodManager
import com.memexlab.memex.channels.ChannelRegistrar
import com.memexlab.memex.channels.FloatingChatChannelHandler
import io.flutter.embedding.android.FlutterActivityLaunchConfigs.BackgroundMode
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import java.lang.ref.WeakReference

/** Translucent chat sheet over the home screen (F15-02). Shares the engine with MainActivity. */
open class FloatingChatActivity : FlutterFragmentActivity() {

    companion object {
        const val EXTRA_MODE = "floating_chat_mode"
        var current: WeakReference<FloatingChatActivity>? = null
    }

    protected open val defaultMode: String? = null
    private var showKeyboardOnFocus = false

    override fun onCreate(savedInstanceState: Bundle?) {
        // One engine, one host: the full app gives way to the sheet.
        SharedFlutterEngine.releaseHost(MainActivity.current?.get())
        SharedFlutterEngine.releaseHost(current?.get())
        FloatingChatChannelHandler.setPendingMode(intent?.getStringExtra(EXTRA_MODE) ?: defaultMode)
        // A restored Flutter fragment looks the engine up inside super.onCreate. After the system
        // kills the process the cache is empty, so the engine must exist before that.
        SharedFlutterEngine.ensure(this)
        super.onCreate(savedInstanceState)
        applyKeyboardState(intent)
        current = WeakReference(this)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        applyKeyboardState(intent)
        FloatingChatChannelHandler.setPendingMode(intent.getStringExtra(EXTRA_MODE) ?: defaultMode)
        FloatingChatChannelHandler.notifyOpen()
    }

    /**
     * Modes that open typing. The window often gets focus after Dart asked for the keyboard (the quick
     * settings panel is still closing) and Android drops that request, so it is repeated on focus.
     * With an unspecified state Android would also hide the keyboard at that moment.
     */
    private fun applyKeyboardState(intent: Intent?) {
        showKeyboardOnFocus = FloatingChatChannelHandler.opensKeyboard(intent?.getStringExtra(EXTRA_MODE))
        val state = if (showKeyboardOnFocus) {
            WindowManager.LayoutParams.SOFT_INPUT_STATE_VISIBLE
        } else {
            WindowManager.LayoutParams.SOFT_INPUT_STATE_UNSPECIFIED
        }
        @Suppress("DEPRECATION")
        window.setSoftInputMode(state or WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE)
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (!hasFocus || !showKeyboardOnFocus) return
        // Once per opening: a keyboard the user hid stays hidden.
        showKeyboardOnFocus = false
        window.decorView.post {
            currentFocus?.let { getSystemService(InputMethodManager::class.java).showSoftInput(it, 0) }
        }
    }

    override fun onDestroy() {
        if (current?.get() === this) current = null
        super.onDestroy()
    }

    override fun getCachedEngineId(): String = SharedFlutterEngine.ensure(this)

    override fun shouldDestroyEngineWithHost(): Boolean = false

    override fun getBackgroundMode(): BackgroundMode = BackgroundMode.transparent

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        ChannelRegistrar.registerAll(flutterEngine, this)
        FloatingChatChannelHandler.notifyOpen()
    }
}
