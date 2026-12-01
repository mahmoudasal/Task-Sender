package com.example.task_sender

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.DocumentsContract
import androidx.core.content.FileProvider
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.io.FileNotFoundException
import java.io.InputStream
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

/** FileProvider subclass so our manifest entry never clashes with plugins'. */
class TaskFileProvider : FileProvider()

/**
 * Handles the `task_sender/native` channel: SAF folder picking/listing and
 * sharing a PDF to WhatsApp.
 *
 * Every pending [MethodChannel.Result] is completed exactly once: on
 * success, on any error path, or in [dispose] when the engine detaches.
 */
class NativeBridge(private val activity: Activity) : MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL = "task_sender/native"
        const val FILE_PROVIDER_SUFFIX = ".taskfileprovider"
        private const val REQ_PICK_TREE = 7101
        private const val REQ_SHARE = 7102
        private const val SHARE_DIR = "shared_tasks"

        private const val ERR_PERMISSION = "PERMISSION_LOST"
        private const val ERR_NOT_FOUND = "NOT_FOUND"
        private const val ERR_NOT_INSTALLED = "NOT_INSTALLED"
        private const val ERR_BUSY = "BUSY"
        private const val ERR_BAD_ARGS = "BAD_ARGS"
        private const val ERR_FAILED = "FAILED"
    }

    private val io: ExecutorService = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    private var pendingTree: MethodChannel.Result? = null

    /** Set synchronously when a share starts, so concurrent calls get BUSY. */
    private var pendingShare: MethodChannel.Result? = null
    private var pendingShareMode = "direct"
    private var sharedFile: File? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "pickTree" -> pickTree(result)
            "hasTreePermission" -> {
                val treeUri = call.argument<String>("treeUri")
                    ?: return result.error(ERR_BAD_ARGS, "treeUri missing", null)
                result.success(hasTreePermission(treeUri))
            }
            "listChildren" -> {
                val treeUri = call.argument<String>("treeUri")
                    ?: return result.error(ERR_BAD_ARGS, "treeUri missing", null)
                listChildren(treeUri, call.argument<String>("documentId"), result)
            }
            "installedPackages" -> result.success(
                call.argument<List<String>>("packages").orEmpty().filter(::isInstalled),
            )
            "sharePdf" -> sharePdf(call, result)
            else -> result.notImplemented()
        }
    }

    /** Called when the Flutter engine detaches: stop work, fail pending calls. */
    fun dispose() {
        io.shutdownNow()
        pendingTree?.error(ERR_FAILED, "Activity closed.", null)
        pendingTree = null
        pendingShare?.error(ERR_FAILED, "Activity closed.", null)
        pendingShare = null
    }

    /** Returns true when the result belonged to this bridge. */
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        when (requestCode) {
            REQ_PICK_TREE -> {
                val result = pendingTree
                pendingTree = null
                val uri = data?.data
                if (resultCode != Activity.RESULT_OK || uri == null) {
                    result?.success(null)
                    return true
                }
                try {
                    // Persist even if the Dart call was lost (activity
                    // recreated), so the grant is not wasted.
                    activity.contentResolver.takePersistableUriPermission(
                        uri,
                        Intent.FLAG_GRANT_READ_URI_PERMISSION,
                    )
                    releaseOtherTreeGrants(keep = uri)
                    result?.success(mapOf("uri" to uri.toString(), "name" to treeName(uri)))
                } catch (e: SecurityException) {
                    result?.error(ERR_PERMISSION, "Could not keep access to the folder.", null)
                }
                return true
            }
            REQ_SHARE -> {
                // WhatsApp's result code is meaningless; we only need to know
                // the user came back.
                sharedFile?.parentFile?.deleteRecursively()
                sharedFile = null
                pendingShare?.success(pendingShareMode)
                pendingShare = null
                return true
            }
        }
        return false
    }

    private fun pickTree(result: MethodChannel.Result) {
        if (pendingTree != null) {
            result.error(ERR_BUSY, "Folder picker already open.", null)
            return
        }
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).addFlags(
            Intent.FLAG_GRANT_READ_URI_PERMISSION or
                Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION,
        )
        pendingTree = result
        try {
            activity.startActivityForResult(intent, REQ_PICK_TREE)
        } catch (e: ActivityNotFoundException) {
            pendingTree = null
            result.error("NO_PICKER", "No folder picker available on this device.", null)
        }
    }

    /** Only one tasks folder is used, so drop grants for older picks. */
    private fun releaseOtherTreeGrants(keep: Uri) {
        val resolver = activity.contentResolver
        for (perm in resolver.persistedUriPermissions) {
            if (perm.uri != keep && DocumentsContract.isTreeUri(perm.uri)) {
                try {
                    resolver.releasePersistableUriPermission(
                        perm.uri,
                        Intent.FLAG_GRANT_READ_URI_PERMISSION,
                    )
                } catch (e: SecurityException) {
                    // Already gone; nothing to release.
                }
            }
        }
    }

    private fun hasTreePermission(treeUri: String): Boolean {
        localRoot(treeUri)?.let { return it.isDirectory }
        val wanted = Uri.parse(treeUri)
        return activity.contentResolver.persistedUriPermissions.any {
            it.uri == wanted && it.isReadPermission
        }
    }

    /**
     * For a folder the app downloaded from Drive (`file://` URI) returns its
     * directory, but only if it lives inside app-private storage.
     */
    private fun localRoot(treeUri: String): File? {
        val uri = Uri.parse(treeUri)
        if (uri.scheme != "file") return null
        val dir = File(uri.path ?: return null).canonicalFile
        val allowed = activity.filesDir.parentFile?.canonicalFile ?: return null
        return if (dir.path.startsWith(allowed.path + File.separator)) dir else null
    }

    /** Resolves a document id (absolute path) inside a local root. */
    private fun localFile(root: File, documentId: String?): File {
        val file = if (documentId == null) root else File(documentId).canonicalFile
        if (file != root && !file.path.startsWith(root.path + File.separator)) {
            throw SecurityException("Outside the tasks folder")
        }
        return file
    }

    private fun treeName(tree: Uri): String {
        val docUri = DocumentsContract.buildDocumentUriUsingTree(
            tree,
            DocumentsContract.getTreeDocumentId(tree),
        )
        return try {
            activity.contentResolver.query(
                docUri,
                arrayOf(DocumentsContract.Document.COLUMN_DISPLAY_NAME),
                null, null, null,
            )?.use { c -> if (c.moveToFirst()) c.getString(0) else null }
        } catch (e: Exception) {
            null
        } ?: "Tasks"
    }

    private fun listChildren(treeUri: String, documentId: String?, result: MethodChannel.Result) {
        if (!hasTreePermission(treeUri)) {
            result.error(ERR_PERMISSION, "Folder permission lost.", null)
            return
        }
        localRoot(treeUri)?.let { root ->
            io.execute { listLocal(root, documentId, result) }
            return
        }
        io.execute {
            try {
                val tree = Uri.parse(treeUri)
                val parentId = documentId ?: DocumentsContract.getTreeDocumentId(tree)
                val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(tree, parentId)
                val items = mutableListOf<Map<String, Any?>>()
                val cursor = activity.contentResolver.query(
                    childrenUri,
                    arrayOf(
                        DocumentsContract.Document.COLUMN_DOCUMENT_ID,
                        DocumentsContract.Document.COLUMN_DISPLAY_NAME,
                        DocumentsContract.Document.COLUMN_MIME_TYPE,
                    ),
                    null, null, null,
                ) ?: throw FileNotFoundException()
                cursor.use { c ->
                    while (c.moveToNext()) {
                        val mime = c.getString(2)
                        items.add(
                            mapOf(
                                "id" to c.getString(0),
                                "name" to c.getString(1),
                                "mime" to mime,
                                "isDir" to (mime == DocumentsContract.Document.MIME_TYPE_DIR),
                            ),
                        )
                    }
                }
                main.post { result.success(items) }
            } catch (e: SecurityException) {
                main.post { result.error(ERR_PERMISSION, "Folder permission lost.", null) }
            } catch (e: Exception) {
                // FileNotFoundException / IllegalArgumentException: folder gone.
                main.post { result.error(ERR_NOT_FOUND, "Folder not found.", null) }
            }
        }
    }

    private fun listLocal(root: File, documentId: String?, result: MethodChannel.Result) {
        try {
            val dir = localFile(root, documentId)
            val children = dir.listFiles() ?: throw FileNotFoundException()
            val items = children.map { f ->
                mapOf(
                    "id" to f.path,
                    "name" to f.name,
                    "mime" to if (f.isDirectory) {
                        DocumentsContract.Document.MIME_TYPE_DIR
                    } else if (f.name.endsWith(".pdf", ignoreCase = true)) {
                        "application/pdf"
                    } else {
                        null
                    },
                    "isDir" to f.isDirectory,
                )
            }
            main.post { result.success(items) }
        } catch (e: SecurityException) {
            main.post { result.error(ERR_PERMISSION, "Outside the tasks folder.", null) }
        } catch (e: Exception) {
            main.post { result.error(ERR_NOT_FOUND, "Folder not found.", null) }
        }
    }

    private fun isInstalled(packageName: String): Boolean = try {
        @Suppress("DEPRECATION")
        activity.packageManager.getPackageInfo(packageName, 0)
        true
    } catch (e: PackageManager.NameNotFoundException) {
        false
    }

    private fun sharePdf(call: MethodCall, result: MethodChannel.Result) {
        val treeUri = call.argument<String>("treeUri")
        val documentId = call.argument<String>("documentId")
        val fileName = call.argument<String>("fileName")
        val packageName = call.argument<String>("packageName")
        val jid = call.argument<String>("jid")
        if (treeUri == null || documentId == null || fileName == null ||
            packageName == null || jid == null
        ) {
            result.error(ERR_BAD_ARGS, "Missing share arguments.", null)
            return
        }
        val caption = call.argument<String>("caption").orEmpty()
        val forceShareSheet = call.argument<Boolean>("forceShareSheet") ?: false

        if (pendingShare != null) {
            result.error(ERR_BUSY, "A share is already in progress.", null)
            return
        }
        if (!isInstalled(packageName)) {
            result.error(ERR_NOT_INSTALLED, "$packageName is not installed.", null)
            return
        }
        if (!hasTreePermission(treeUri)) {
            result.error(ERR_PERMISSION, "Folder permission lost.", null)
            return
        }

        // Claim the share slot before any async work so a second tap is BUSY.
        pendingShare = result

        io.execute {
            val copy: File = try {
                copyToCache(openTaskFile(treeUri, documentId), fileName)
            } catch (e: SecurityException) {
                main.post { failShare(ERR_PERMISSION, "Folder permission lost.") }
                return@execute
            } catch (e: Exception) {
                main.post { failShare(ERR_NOT_FOUND, "File not found.") }
                return@execute
            }
            main.post { launchShare(copy, caption, packageName, jid, forceShareSheet) }
        }
    }

    private fun failShare(code: String, message: String) {
        sharedFile?.parentFile?.deleteRecursively()
        sharedFile = null
        pendingShare?.error(code, message, null)
        pendingShare = null
    }

    private fun openTaskFile(treeUri: String, documentId: String): InputStream {
        localRoot(treeUri)?.let { root ->
            val file = localFile(root, documentId)
            if (!file.isFile) throw FileNotFoundException(file.name)
            return FileInputStream(file)
        }
        val docUri = DocumentsContract.buildDocumentUriUsingTree(Uri.parse(treeUri), documentId)
        return activity.contentResolver.openInputStream(docUri)
            ?: throw FileNotFoundException(documentId)
    }

    private fun copyToCache(input: InputStream, fileName: String): File {
        val root = File(activity.cacheDir, SHARE_DIR)
        root.deleteRecursively() // leftovers from an interrupted share
        // Unique directory per share; the file keeps its display name so the
        // recipient sees "Session 3.pdf".
        val dir = File(root, System.nanoTime().toString()).apply { mkdirs() }
        val safeName = fileName
            .replace(Regex("[\\\\/:*?\"<>|\\x00-\\x1f]"), "_")
            .trim('.', ' ')
            .ifEmpty { "task.pdf" }
        val out = File(dir, safeName)
        input.use { src -> out.outputStream().use { dst -> src.copyTo(dst) } }
        return out
    }

    private fun launchShare(
        file: File,
        caption: String,
        packageName: String,
        jid: String,
        forceShareSheet: Boolean,
    ) {
        sharedFile = file
        val uri = try {
            FileProvider.getUriForFile(
                activity,
                activity.packageName + FILE_PROVIDER_SUFFIX,
                file,
            )
        } catch (e: IllegalArgumentException) {
            failShare(ERR_FAILED, "Could not prepare the file for sharing.")
            return
        }

        fun baseIntent() = Intent(Intent.ACTION_SEND).apply {
            type = "application/pdf"
            setPackage(packageName)
            putExtra(Intent.EXTRA_STREAM, uri)
            putExtra(Intent.EXTRA_TEXT, caption)
            clipData = ClipData.newRawUri(file.name, uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }

        if (!forceShareSheet) {
            try {
                pendingShareMode = "direct"
                activity.startActivityForResult(baseIntent().putExtra("jid", jid), REQ_SHARE)
                return
            } catch (e: ActivityNotFoundException) {
                // Fall through to the regular share flow below.
            } catch (e: SecurityException) {
                // Fall through to the regular share flow below.
            }
        }
        try {
            pendingShareMode = "shareSheet"
            activity.startActivityForResult(baseIntent(), REQ_SHARE)
        } catch (e: ActivityNotFoundException) {
            failShare(ERR_NOT_INSTALLED, "$packageName cannot receive files.")
        } catch (e: SecurityException) {
            failShare(ERR_FAILED, "Could not open $packageName.")
        }
    }
}
