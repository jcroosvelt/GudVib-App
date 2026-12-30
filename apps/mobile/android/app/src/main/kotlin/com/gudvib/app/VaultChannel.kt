package com.gudvib.app

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.DocumentsContract
import android.provider.DocumentsContract.Document
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.security.SecureRandom
import java.util.concurrent.Executors
import javax.crypto.Cipher
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.SecretKeySpec

// A folder of the phone's files that the person chooses once: what is written
// there stays when the application is removed. Everything written is sealed
// (AES-256-GCM, the nonce in front) and read back only with the same key.
class VaultChannel(private val activity: Activity) : MethodChannel.MethodCallHandler {
    private val prefs = activity.getSharedPreferences("vault", Context.MODE_PRIVATE)
    private val work = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private var picking: MethodChannel.Result? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "pick" -> pick(result)
            "folder" -> background(result) { folder()?.let { name(it) } }
            "list" -> background(result) { children(folder()!!).keys.toList() }
            "read" -> background(result) {
                val tree = folder()!!
                children(tree)[call.argument<String>("name")!!]?.let {
                    open(tree, it, call)
                }
            }
            "write" -> background(result) {
                write(call)
                true
            }
            "delete" -> background(result) {
                val tree = folder()!!
                children(tree)[call.argument<String>("name")!!]?.let { delete(tree, it) }
                true
            }
            else -> result.notImplemented()
        }
    }

    private fun background(result: MethodChannel.Result, job: () -> Any?) {
        work.execute {
            try {
                val answer = job()
                main.post { result.success(answer) }
            } catch (error: Throwable) {
                // Never the content, nor the key.
                main.post { result.error("vault", error.javaClass.simpleName, null) }
            }
        }
    }

    private fun pick(result: MethodChannel.Result) {
        picking?.success(null)
        picking = result
        try {
            activity.startActivityForResult(
                Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).addFlags(
                    Intent.FLAG_GRANT_READ_URI_PERMISSION or
                        Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                        Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION,
                ),
                REQUEST,
            )
        } catch (_: ActivityNotFoundException) {
            picking = null
            result.success(null)
        }
    }

    fun answered(request: Int, data: Intent?) {
        if (request != REQUEST) return
        val result = picking ?: return
        picking = null
        val tree = data?.data
        if (tree == null) {
            result.success(null)
            return
        }
        activity.contentResolver.takePersistableUriPermission(
            tree,
            Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION,
        )
        prefs.edit().putString("tree", tree.toString()).apply()
        background(result) { name(tree) }
    }

    // Null once the folder was removed, or the permission taken back.
    private fun folder(): Uri? {
        val tree = prefs.getString("tree", null)?.let(Uri::parse) ?: return null
        val allowed = activity.contentResolver.persistedUriPermissions.any {
            it.uri == tree && it.isWritePermission
        }
        return if (allowed && runCatching { name(tree) }.getOrNull() != null) tree else null
    }

    private fun document(tree: Uri, id: String): Uri =
        DocumentsContract.buildDocumentUriUsingTree(tree, id)

    private fun name(tree: Uri): String? =
        activity.contentResolver.query(
            document(tree, DocumentsContract.getTreeDocumentId(tree)),
            arrayOf(Document.COLUMN_DISPLAY_NAME),
            null,
            null,
            null,
        )?.use { if (it.moveToFirst()) it.getString(0) else null }

    private fun children(tree: Uri): Map<String, String> {
        val found = mutableMapOf<String, String>()
        activity.contentResolver.query(
            DocumentsContract.buildChildDocumentsUriUsingTree(
                tree,
                DocumentsContract.getTreeDocumentId(tree),
            ),
            arrayOf(Document.COLUMN_DISPLAY_NAME, Document.COLUMN_DOCUMENT_ID),
            null,
            null,
            null,
        )?.use { while (it.moveToNext()) found[it.getString(0)] = it.getString(1) }
        return found
    }

    private fun cipher(mode: Int, call: MethodCall, nonce: ByteArray): Cipher {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(
            mode,
            SecretKeySpec(call.argument<ByteArray>("key")!!, "AES"),
            GCMParameterSpec(128, nonce),
        )
        // A file cannot be passed off as another, nor as another account's.
        cipher.updateAAD(call.argument<String>("about")!!.toByteArray())
        return cipher
    }

    private fun open(tree: Uri, id: String, call: MethodCall): ByteArray {
        val sealed = activity.contentResolver.openInputStream(document(tree, id))!!.use {
            it.readBytes()
        }
        return cipher(Cipher.DECRYPT_MODE, call, sealed.copyOfRange(0, 12))
            .doFinal(sealed, 12, sealed.size - 12)
    }

    private fun write(call: MethodCall) {
        val tree = folder()!!
        val name = call.argument<String>("name")!!
        val nonce = ByteArray(12).also { SecureRandom().nextBytes(it) }
        val sealed = cipher(Cipher.ENCRYPT_MODE, call, nonce)
            .doFinal(call.argument<ByteArray>("bytes")!!)
        // Beside the old one first: a phone switched off meanwhile keeps it.
        val there = children(tree)
        val partial = "$name.part"
        there[partial]?.let { delete(tree, it) }
        val made = DocumentsContract.createDocument(
            activity.contentResolver,
            document(tree, DocumentsContract.getTreeDocumentId(tree)),
            "application/octet-stream",
            partial,
        )!!
        activity.contentResolver.openOutputStream(made)!!.use {
            it.write(nonce)
            it.write(sealed)
        }
        there[name]?.let { delete(tree, it) }
        DocumentsContract.renameDocument(activity.contentResolver, made, name)
    }

    private fun delete(tree: Uri, id: String) {
        DocumentsContract.deleteDocument(activity.contentResolver, document(tree, id))
    }

    private companion object {
        const val REQUEST = 4207
    }
}
