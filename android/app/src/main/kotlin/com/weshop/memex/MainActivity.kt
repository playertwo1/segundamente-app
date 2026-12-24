package com.memexlab.memex

import android.content.Intent
import com.memexlab.memex.channels.AgentBackgroundChannelHandler
import com.memexlab.memex.channels.AppActionChannelHandler
import com.memexlab.memex.channels.BackupImportChannelHandler
import com.memexlab.memex.channels.BackupStorageChannelHandler
import com.memexlab.memex.channels.ChannelRegistrar
import com.memexlab.memex.channels.ExternalFileImportChannelHandler
import com.memexlab.memex.channels.FloatingChatChannelHandler
import com.memexlab.memex.channels.OAuthWebAuthChannelHandler
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import java.lang.ref.WeakReference

// Outside the class so a JVM test can call it without loading the Activity.
internal fun isReplayedFileIntent(recreated: Boolean, action: String?, flags: Int): Boolean {
    val fromHistory = flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
    return (recreated || fromHistory) && action in setOf(
        Intent.ACTION_VIEW,
        Intent.ACTION_SEND,
        Intent.ACTION_SEND_MULTIPLE,
    )
}

class MainActivity : FlutterFragmentActivity() {

    companion object {
        var current: WeakReference<MainActivity>? = null
    }

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        // If the Activity is being recreated (system killed it in background),
        // clear the stale shortcut extra so the quick_actions plugin won't
        // re-deliver an already-consumed action on the next attach cycle.
        if (savedInstanceState != null) {
            intent?.removeExtra("some unique action key")
        }
        // Recreated or reopened from Recents, the Activity gets the old Intent
        // again; the shared or opened file in it was already handled.
        if (isReplayedFileIntent(savedInstanceState != null, intent?.action, intent?.flags ?: 0)) {
            intent = Intent(Intent.ACTION_MAIN).setClass(this, javaClass)
        }
        // One engine, one host: the floating sheet gives way to the full app.
        val floatingHost = FloatingChatActivity.current?.get()
        SharedFlutterEngine.releaseHost(floatingHost)
        // A restored Flutter fragment looks the engine up inside super.onCreate. After the system
        // kills the process the cache is empty, so the engine must exist before that.
        SharedFlutterEngine.ensure(this)
        super.onCreate(savedInstanceState)
        OAuthWebAuthChannelHandler.bindTo(this)
        current = WeakReference(this)
        if (floatingHost != null) FloatingChatChannelHandler.notifyMainOpened()
        AppActionChannelHandler.handleIntent(this, intent)
        BackupImportChannelHandler.handleIntent(this, intent)
        ExternalFileImportChannelHandler.handleIntent(this, intent)
        AgentBackgroundChannelHandler.handleIntent(intent)
        OAuthWebAuthChannelHandler.handleIntent(intent)
    }

    override fun onNewIntent(intent: android.content.Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        AppActionChannelHandler.handleIntent(this, intent)
        BackupImportChannelHandler.handleIntent(this, intent)
        ExternalFileImportChannelHandler.handleIntent(this, intent)
        AgentBackgroundChannelHandler.handleIntent(intent)
        OAuthWebAuthChannelHandler.handleIntent(intent)
    }

    override fun onResume() {
        super.onResume()
        ChatBubble.restore(this)
    }

    override fun onStop() {
        super.onStop()
        // "Open in app" ends the bubble task after onResume ran; bring the bubble back on the way out.
        if (!isFinishing && !isChangingConfigurations) ChatBubble.restore(this)
    }

    override fun onDestroy() {
        if (current?.get() === this) current = null
        super.onDestroy()
    }

    // The engine lives in SharedFlutterEngine so it survives this Activity.
    override fun getCachedEngineId(): String = SharedFlutterEngine.ensure(this)

    override fun shouldDestroyEngineWithHost(): Boolean = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Register all MethodChannel handlers
        ChannelRegistrar.registerAll(flutterEngine, this)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (BackupStorageChannelHandler.handleActivityResult(requestCode, resultCode, data)) {
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }
}
