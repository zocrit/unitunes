package io.github.zocrit.unitunes

import android.content.Intent
import androidx.core.app.Person
import androidx.core.content.pm.ShortcutInfoCompat
import androidx.core.content.pm.ShortcutManagerCompat
import androidx.core.graphics.drawable.IconCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private companion object {
        const val CHANNEL = "io.github.zocrit.unitunes/share_target"
        const val EVENT_CHANNEL = "io.github.zocrit.unitunes/share_target_events"
        const val SHORTCUT_CATEGORY = "io.github.zocrit.unitunes.category.MUSIC_SHARE"

        val TARGETS = listOf(
            Triple("youtube_music", "ShareToYouTubeMusic", R.string.share_youtube_music),
            Triple("tidal", "ShareToTidal", R.string.share_tidal),
            Triple("spotify", "ShareToSpotify", R.string.share_spotify),
        )
    }

    private var shareTargetType: String? = null
    private var eventSink: EventChannel.EventSink? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        publishSharingShortcuts()
        shareTargetType = resolveShareTarget(intent)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getShareTargetType" -> result.success(shareTargetType)
                "getShareText" -> result.success(intent?.getStringExtra(Intent.EXTRA_TEXT))
                else -> result.notImplemented()
            }
        }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                }
                override fun onCancel(arguments: Any?) {
                    eventSink = null
                }
            }
        )
    }

    override fun onNewIntent(intent: Intent) {
        setIntent(intent)
        resolveShareTarget(intent)?.let {
            shareTargetType = it
            eventSink?.success(it)
        }
        super.onNewIntent(intent)
    }

    private fun publishSharingShortcuts() {
        val icon = IconCompat.createWithResource(this, R.mipmap.ic_launcher)

        val shortcuts = TARGETS.map { (id, _, labelRes) ->
            val label = getString(labelRes)
            ShortcutInfoCompat.Builder(this, id)
                .setShortLabel(label)
                .setIcon(icon)
                .setIntent(Intent(Intent.ACTION_SEND).apply { type = "text/plain" })
                .setLongLived(true)
                .setCategories(setOf(SHORTCUT_CATEGORY))
                .setPerson(Person.Builder().setName(label).setBot(true).build())
                .build()
        }

        ShortcutManagerCompat.setDynamicShortcuts(this, shortcuts)
    }

    private fun resolveShareTarget(intent: Intent?): String? {
        if (intent?.action != Intent.ACTION_SEND) return null
        intent.getStringExtra(ShortcutManagerCompat.EXTRA_SHORTCUT_ID)?.let { return it }
        val className = intent.component?.className ?: return null
        return TARGETS.firstOrNull { (_, alias, _) -> className.endsWith(alias) }?.first
    }
}
