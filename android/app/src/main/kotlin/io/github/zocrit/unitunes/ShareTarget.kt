package io.github.zocrit.unitunes

import android.content.Context
import android.content.Intent
import androidx.core.app.Person
import androidx.core.content.pm.ShortcutInfoCompat
import androidx.core.content.pm.ShortcutManagerCompat
import androidx.core.graphics.drawable.IconCompat

private const val SHORTCUT_CATEGORY = "io.github.zocrit.unitunes.category.MUSIC_SHARE"

class ShareTarget(val id: String, val alias: String, val label: Int, val icon: Int)

val SHARE_TARGETS = listOf(
    ShareTarget("youtube_music", "ShareToYouTubeMusic", R.string.share_youtube_music, R.mipmap.ic_share_youtube_music),
    ShareTarget("tidal", "ShareToTidal", R.string.share_tidal, R.mipmap.ic_share_tidal),
    ShareTarget("spotify", "ShareToSpotify", R.string.share_spotify, R.mipmap.ic_share_spotify),
)

fun publishSharingShortcuts(context: Context) {
    val shortcuts = SHARE_TARGETS.map { target ->
        val label = context.getString(target.label)
        ShortcutInfoCompat.Builder(context, target.id)
            .setShortLabel(label)
            .setIcon(IconCompat.createWithResource(context, target.icon))
            .setIntent(Intent(Intent.ACTION_SEND).apply { type = "text/plain" })
            .setLongLived(true)
            .setCategories(setOf(SHORTCUT_CATEGORY))
            .setPerson(Person.Builder().setName(label).setBot(true).build())
            .build()
    }

    ShortcutManagerCompat.setDynamicShortcuts(context, shortcuts)
}
