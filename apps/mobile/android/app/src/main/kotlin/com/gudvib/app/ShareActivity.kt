package com.gudvib.app

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.provider.OpenableColumns
import androidx.core.content.IntentCompat
import androidx.core.content.pm.ShortcutManagerCompat
import java.io.File
import java.util.UUID
import kotlin.concurrent.thread

/**
 * Receives what another application shares with GudVib. It shows nothing: it
 * keeps a copy of what was shared, brings the application forward and leaves.
 * Nothing is sent from here: the application asks first.
 */
class ShareActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val incoming = intent
        incoming.getStringExtra(Intent.EXTRA_SHORTCUT_ID)?.let {
            ShortcutManagerCompat.reportShortcutUsed(this, it)
        }
        thread {
            val taken = read(incoming)
            runOnUiThread {
                if (taken != null) pending = taken
                packageManager.getLaunchIntentForPackage(packageName)?.let {
                    startActivity(it.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                }
                finish()
            }
        }
    }

    private fun read(intent: Intent): Map<String, Any?>? {
        // Chosen among the recent conversations of the share menu.
        val chat = intent.getStringExtra(Intent.EXTRA_SHORTCUT_ID)
            ?: intent.getStringExtra(CHAT)
        val text = intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()?.take(4000)
        val uris: List<Uri> = when (intent.action) {
            Intent.ACTION_SEND -> listOfNotNull(
                IntentCompat.getParcelableExtra(intent, Intent.EXTRA_STREAM, Uri::class.java),
            )
            Intent.ACTION_SEND_MULTIPLE -> IntentCompat
                .getParcelableArrayListExtra(intent, Intent.EXTRA_STREAM, Uri::class.java)
                .orEmpty()
            else -> emptyList()
        }
        val root = File(cacheDir, "shared")
        forgetOld(root)
        val files = uris.take(MAX_FILES).mapNotNull { copy(it, root) }
        if (files.isEmpty() && text.isNullOrBlank() && chat == null) return null
        return mapOf(
            "text" to (text ?: ""),
            "files" to files,
            "chat" to chat,
            // Told to the person when something could not be read.
            "missed" to uris.size - files.size,
        )
    }

    // Only what another application hands over: never a file of our own.
    private fun copy(uri: Uri, root: File): Map<String, String>? {
        if (uri.scheme != "content") return null
        val authority = uri.authority?.substringAfterLast('@') ?: return null
        val owner = packageManager.resolveContentProvider(authority, 0)?.packageName
        if (owner == packageName || authority.startsWith(packageName)) return null
        return try {
            var name = "fichier"
            contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
                ?.use { if (it.moveToFirst()) name = it.getString(0) ?: name }
            name = name.replace(Regex("[/\\\\\\p{Cntrl}]"), "_").trimStart('.').takeLast(100)
            if (name.isEmpty()) name = "fichier"
            val folder = File(root, UUID.randomUUID().toString())
            folder.mkdirs()
            val target = File(folder, name)
            var whole = false
            contentResolver.openInputStream(uri)?.use { input ->
                target.outputStream().use { output ->
                    val buffer = ByteArray(64 * 1024)
                    var total = 0L
                    while (true) {
                        val read = input.read(buffer)
                        if (read < 0) {
                            whole = true
                            break
                        }
                        total += read
                        if (total > MAX_BYTES) break
                        output.write(buffer, 0, read)
                    }
                }
            }
            if (!whole) {
                folder.deleteRecursively()
                return null
            }
            mapOf(
                "path" to target.path,
                "name" to name,
                "mime" to (contentResolver.getType(uri) ?: ""),
            )
        } catch (error: Exception) {
            null
        }
    }

    // Copies left by a share that was never finished.
    private fun forgetOld(root: File) {
        val limit = System.currentTimeMillis() - 24 * 60 * 60 * 1000
        root.listFiles()?.filter { it.lastModified() < limit }?.forEach { it.deleteRecursively() }
    }

    companion object {
        const val CHAT = "chat"
        private const val MAX_FILES = 10
        private const val MAX_BYTES = 1024L * 1024 * 1024

        /** What waits for the application to take it. */
        @Volatile
        var pending: Map<String, Any?>? = null
    }
}
