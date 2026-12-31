package com.gudvib.app

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.DocumentsContract
import android.provider.DocumentsContract.Document
import android.provider.MediaStore
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.OutputStream
import java.security.SecureRandom
import java.util.concurrent.Executors
import javax.crypto.Cipher
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.SecretKeySpec

// A folder of the phone's files: what is written there stays when the
// application is removed. From Android 10 the application makes it itself
// (Documents/GudVib), asking nothing; after a new installation Android lets it
// read the old files only once the person has confirmed that folder. Before
// Android 10 the person chooses one. Everything written is sealed
// (AES-256-GCM, the nonce in front) and read back only with the same key.
class VaultChannel(private val activity: Activity) : MethodChannel.MethodCallHandler {
    private val prefs = activity.getSharedPreferences("vault", Context.MODE_PRIVATE)
    private val work = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private var picking: MethodChannel.Result? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "pick" -> pick(result)
            "folder" -> background(result) {
                folder()?.let { name(it) } ?: if (automatic) OWN else null
            }
            "hasOld" -> background(result) { folder() == null && hasOld() }
            "list" -> background(result) {
                val tree = folder()
                if (tree == null) {
                    // A file the person removed is written again.
                    ownFiles().filterValues { there(it) }.keys.toList()
                } else {
                    children(tree).keys.toList()
                }
            }
            "read" -> background(result) {
                val name = call.argument<String>("name")!!
                val tree = folder()
                val file = if (tree == null) {
                    ownFiles()[name]
                } else {
                    children(tree)[name]?.let { document(tree, it) }
                }
                file?.let { open(it, call) }
            }
            "write" -> background(result) {
                if (folder() == null) writeOwn(call) else write(call)
                true
            }
            "delete" -> background(result) {
                val name = call.argument<String>("name")!!
                val tree = folder()
                if (tree == null) {
                    deleteOwn(name)
                } else {
                    children(tree)[name]?.let { delete(tree, it) }
                }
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
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).addFlags(
            Intent.FLAG_GRANT_READ_URI_PERMISSION or
                Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION,
        )
        // Opens on the application's folder: only a confirmation is left.
        if (Build.VERSION.SDK_INT >= 26) {
            intent.putExtra(
                DocumentsContract.EXTRA_INITIAL_URI,
                DocumentsContract.buildDocumentUri(
                    "com.android.externalstorage.documents",
                    "primary:$OWN",
                ),
            )
        }
        try {
            activity.startActivityForResult(intent, REQUEST)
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

    private val automatic = Build.VERSION.SDK_INT >= 29

    // A folder left by an earlier installation: its files are not yet ours.
    private fun hasOld(): Boolean =
        automatic &&
            !prefs.getBoolean(MADE, false) &&
            File(Environment.getExternalStorageDirectory(), OWN).isDirectory

    // The files this installation made, by the name asked for: Android may
    // have given another one if an old file had it.
    private fun ownFiles(): Map<String, Uri> =
        prefs.all.entries
            .filter { it.key.startsWith(FILE) }
            .associate { it.key.removePrefix(FILE) to Uri.parse(it.value as String) }

    private fun there(file: Uri): Boolean =
        runCatching {
            activity.contentResolver.query(
                file,
                arrayOf(MediaStore.MediaColumns._ID),
                null,
                null,
                null,
            )?.use { it.moveToFirst() } == true
        }.getOrDefault(false)

    private fun writeOwn(call: MethodCall) {
        check(automatic)
        val name = call.argument<String>("name")!!
        val resolver = activity.contentResolver
        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, name)
            put(MediaStore.MediaColumns.MIME_TYPE, "application/octet-stream")
            put(MediaStore.MediaColumns.RELATIVE_PATH, "$OWN/")
            put(MediaStore.MediaColumns.IS_PENDING, 1)
        }
        val made = resolver.insert(MediaStore.Files.getContentUri("external"), values)!!
        try {
            resolver.openOutputStream(made)!!.use { seal(call, it) }
            resolver.update(
                made,
                ContentValues().apply { put(MediaStore.MediaColumns.IS_PENDING, 0) },
                null,
                null,
            )
        } catch (error: Throwable) {
            runCatching { resolver.delete(made, null, null) }
            throw error
        }
        // The old one goes only once the new one is whole.
        val old = ownFiles()[name]
        prefs.edit().putString(FILE + name, made.toString()).putBoolean(MADE, true).apply()
        old?.let { runCatching { resolver.delete(it, null, null) } }
    }

    private fun deleteOwn(name: String) {
        ownFiles()[name]?.let { runCatching { activity.contentResolver.delete(it, null, null) } }
        prefs.edit().remove(FILE + name).apply()
    }

    private fun seal(call: MethodCall, into: OutputStream) {
        val nonce = ByteArray(12).also { SecureRandom().nextBytes(it) }
        val sealed = cipher(Cipher.ENCRYPT_MODE, call, nonce)
            .doFinal(call.argument<ByteArray>("bytes")!!)
        into.write(nonce)
        into.write(sealed)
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

    private fun open(file: Uri, call: MethodCall): ByteArray {
        val sealed = activity.contentResolver.openInputStream(file)!!.use {
            it.readBytes()
        }
        return cipher(Cipher.DECRYPT_MODE, call, sealed.copyOfRange(0, 12))
            .doFinal(sealed, 12, sealed.size - 12)
    }

    private fun write(call: MethodCall) {
        val tree = folder()!!
        val name = call.argument<String>("name")!!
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
        activity.contentResolver.openOutputStream(made)!!.use { seal(call, it) }
        there[name]?.let { delete(tree, it) }
        DocumentsContract.renameDocument(activity.contentResolver, made, name)
    }

    private fun delete(tree: Uri, id: String) {
        DocumentsContract.deleteDocument(activity.contentResolver, document(tree, id))
    }

    private companion object {
        const val REQUEST = 4207
        const val OWN = "Documents/GudVib"
        const val MADE = "made"
        const val FILE = "file:"
    }
}
