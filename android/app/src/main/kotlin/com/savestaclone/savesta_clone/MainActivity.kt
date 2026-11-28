package com.savestaclone.savesta_clone

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private var pendingSharedText: String? = null
    private var shareEventsSink: EventChannel.EventSink? = null

    companion object {
        private const val METHOD_CHANNEL = "savesta_clone/share"
        private const val EVENT_CHANNEL = "savesta_clone/share_events"
        private val URL_REGEX = Regex("""https?://[^\s)\]<>"']+""")
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getInitialSharedText" -> {
                        result.success(pendingSharedText)
                        pendingSharedText = null
                    }
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    shareEventsSink = events
                }

                override fun onCancel(arguments: Any?) {
                    shareEventsSink = null
                }
            })
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        handleShareIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleShareIntent(intent)
    }

    private fun handleShareIntent(intent: Intent?) {
        if (intent == null) return
        if (intent.action != Intent.ACTION_SEND) return
        if (intent.type != "text/plain") return

        val shared = intent.getStringExtra(Intent.EXTRA_TEXT)?.trim().orEmpty()
        if (shared.isEmpty()) return

        // Extract the first URL from the shared text ("check this https://…").
        val extracted = URL_REGEX.find(shared)?.value?.trimEnd('.', ',', '!', '?', ';', ':')
        val url = if (!extracted.isNullOrEmpty()) extracted else shared

        pendingSharedText = url
        shareEventsSink?.success(url)
    }
}
