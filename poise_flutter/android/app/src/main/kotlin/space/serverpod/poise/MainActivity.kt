package space.serverpod.poise

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        MethodChannel(flutterEngine!!.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { _, result -> result.success(null) }
        handleShareIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleShareIntent(intent)
    }

    private fun handleShareIntent(intent: Intent?) {
        val action = intent?.action ?: return
        if (action != Intent.ACTION_SEND && action != Intent.ACTION_SEND_MULTIPLE) return
        val text = intent.getStringExtra(Intent.EXTRA_TEXT) ?: intent.dataString ?: return
        if (text.isBlank()) return
        // Persist first so a cold start (engine not yet warm) still
        // delivers the share once Dart reads it on resume.
        // Write where Dart's SharedPreferences plugin reads (prefixed key),
        // so a cold-started engine still sees the share on resume.
        getSharedPreferences("FlutterSharedPreferences", MODE_PRIVATE)
            .edit()
            .putString("flutter.poise_pending_share_text", text)
            .apply()
        try {
            MethodChannel(flutterEngine!!.dartExecutor.binaryMessenger, CHANNEL)
                .invokeMethod("sharedText", text)
        } catch (_: Exception) {
            // Dart also checks the persisted value on resume.
        }
    }

    private companion object {
        const val CHANNEL = "poise/share_intent"
    }
}
