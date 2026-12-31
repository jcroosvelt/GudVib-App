package com.gudvib.app

import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.Typeface
import androidx.core.content.pm.ShortcutInfoCompat
import androidx.core.content.pm.ShortcutManagerCompat
import androidx.core.graphics.drawable.IconCompat
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** What was shared to the application, and the recent chats of the share menu. */
class ShareChannel(private val context: Context) : MethodChannel.MethodCallHandler {
    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "take" -> {
                result.success(ShareActivity.pending)
                ShareActivity.pending = null
            }
            "recent" -> {
                val chats = call.arguments as? List<*> ?: emptyList<Any>()
                result.success(publish(chats.filterIsInstance<Map<*, *>>()))
            }
            else -> result.notImplemented()
        }
    }

    private fun publish(chats: List<Map<*, *>>): Boolean = try {
        // The system keeps long-lived shortcuts until told otherwise.
        val wanted = chats.mapNotNull { it["id"] as? String }
        val old = ShortcutManagerCompat.getShortcuts(
            context,
            ShortcutManagerCompat.FLAG_MATCH_DYNAMIC or ShortcutManagerCompat.FLAG_MATCH_CACHED,
        ).map { it.id }.filter { it !in wanted }
        if (old.isNotEmpty()) ShortcutManagerCompat.removeLongLivedShortcuts(context, old)
        val most = ShortcutManagerCompat.getMaxShortcutCountPerActivity(context).coerceAtMost(4)
        val shortcuts = chats.take(most).mapIndexedNotNull { rank, chat ->
            val id = chat["id"] as? String
            val name = (chat["name"] as? String)?.ifBlank { null }
            if (id == null || name == null) {
                null
            } else {
                ShortcutInfoCompat.Builder(context, id)
                    .setShortLabel(name)
                    .setLongLived(true)
                    .setRank(rank)
                    .setIcon(
                        if (id == APP) {
                            IconCompat.createWithResource(context, R.mipmap.ic_launcher)
                        } else {
                            picture(name, chat["photo"] as? ByteArray)
                        },
                    )
                    .setCategories(setOf(CATEGORY))
                    .setIntent(
                        Intent(context, ShareActivity::class.java)
                            .setAction(Intent.ACTION_VIEW)
                            .putExtra(ShareActivity.CHAT, id),
                    )
                    .build()
            }
        }
        val done = ShortcutManagerCompat.setDynamicShortcuts(context, shortcuts)
        // Android ranks its share menu by what is used.
        shortcuts.firstOrNull()?.let {
            ShortcutManagerCompat.reportShortcutUsed(context, it.id)
        }
        done
    } catch (error: Exception) {
        // A maker's launcher may refuse: the share menu then has no chats.
        false
    }

    // The photo of the chat, or its first letter.
    private fun picture(name: String, photo: ByteArray?): IconCompat {
        val size = 216
        val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val source = photo?.let { BitmapFactory.decodeByteArray(it, 0, it.size) }
        if (source != null) {
            val side = minOf(source.width, source.height)
            val left = (source.width - side) / 2
            val top = (source.height - side) / 2
            canvas.drawBitmap(
                source,
                Rect(left, top, left + side, top + side),
                Rect(0, 0, size, size),
                Paint(Paint.FILTER_BITMAP_FLAG),
            )
        } else {
            canvas.drawColor(Color.parseColor("#0B45E8"))
            val paint = Paint(Paint.ANTI_ALIAS_FLAG)
            paint.color = Color.WHITE
            paint.textSize = 88f
            paint.textAlign = Paint.Align.CENTER
            paint.typeface = Typeface.DEFAULT_BOLD
            val letter = String(Character.toChars(name.codePointAt(0))).uppercase()
            canvas.drawText(letter, size / 2f, size / 2f - (paint.ascent() + paint.descent()) / 2, paint)
        }
        return IconCompat.createWithAdaptiveBitmap(bitmap)
    }

    companion object {
        private const val APP = "gudvib"
        private const val CATEGORY = "com.gudvib.app.SHARE_TARGET"
    }
}
