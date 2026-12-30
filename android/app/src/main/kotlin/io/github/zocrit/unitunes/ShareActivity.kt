package io.github.zocrit.unitunes

import android.content.Intent
import androidx.core.content.pm.ShortcutManagerCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.android.FlutterActivityLaunchConfigs.BackgroundMode
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class ShareActivity : FlutterActivity() {
    private companion object {
        const val CHANNEL = "io.github.zocrit.unitunes/share_target"
    }

    private var shareTargetType: String? = null

    override fun getBackgroundMode() = BackgroundMode.transparent

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        publishSharingShortcuts(this)
        shareTargetType = resolveShareTarget(intent)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getShareTargetType" -> result.success(shareTargetType)
                "getShareText" -> result.success(intent?.getStringExtra(Intent.EXTRA_TEXT))
                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        setIntent(intent)
        // must be set before super
        resolveShareTarget(intent)?.let { shareTargetType = it }
        super.onNewIntent(intent)
    }

    private fun resolveShareTarget(intent: Intent?): String? {
        if (intent?.action != Intent.ACTION_SEND) return null
        intent.getStringExtra(ShortcutManagerCompat.EXTRA_SHORTCUT_ID)?.let { return it }
        val className = intent.component?.className ?: return null
        return SHARE_TARGETS.firstOrNull { className.endsWith(it.alias) }?.id
    }
}
