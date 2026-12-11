package com.lifesync.lifesync

import android.content.Context
import android.net.Uri
import android.provider.DocumentsContract
import android.provider.DocumentsContract.Document

/** Files in a user-picked folder (tree URI), via the Storage Access Framework. */
object Backups {
    private fun children(tree: Uri): Uri =
        DocumentsContract.buildChildDocumentsUriUsingTree(tree, DocumentsContract.getTreeDocumentId(tree))

    fun folderName(ctx: Context, folder: String): String? {
        val tree = Uri.parse(folder)
        val doc = DocumentsContract.buildDocumentUriUsingTree(tree, DocumentsContract.getTreeDocumentId(tree))
        ctx.contentResolver.query(doc, arrayOf(Document.COLUMN_DISPLAY_NAME), null, null, null)?.use {
            if (it.moveToFirst()) return it.getString(0)
        }
        return null
    }

    /** [{name, uri, modified (ms)}] of every .json file in the folder. */
    fun list(ctx: Context, folder: String): List<Map<String, Any?>> {
        val tree = Uri.parse(folder)
        val out = mutableListOf<Map<String, Any?>>()
        val cols = arrayOf(Document.COLUMN_DOCUMENT_ID, Document.COLUMN_DISPLAY_NAME, Document.COLUMN_LAST_MODIFIED)
        ctx.contentResolver.query(children(tree), cols, null, null, null)?.use {
            while (it.moveToNext()) {
                val name = it.getString(1) ?: continue
                if (!name.endsWith(".json", ignoreCase = true)) continue
                out += mapOf(
                    "name" to name,
                    "uri" to DocumentsContract.buildDocumentUriUsingTree(tree, it.getString(0)).toString(),
                    "modified" to it.getLong(2),
                )
            }
        }
        return out
    }

    fun read(ctx: Context, uri: String): String =
        ctx.contentResolver.openInputStream(Uri.parse(uri))!!.bufferedReader().use { it.readText() }

    /** Creates [name] in the folder, or overwrites it if it already exists. */
    fun write(ctx: Context, folder: String, name: String, content: String) {
        val tree = Uri.parse(folder)
        val existing = list(ctx, folder).firstOrNull { it["name"] == name }?.get("uri") as String?
        val target = existing?.let(Uri::parse)
            ?: DocumentsContract.createDocument(
                ctx.contentResolver,
                DocumentsContract.buildDocumentUriUsingTree(tree, DocumentsContract.getTreeDocumentId(tree)),
                "application/json",
                name,
            )!!
        // "wt" truncates, so a shorter backup doesn't leave old bytes behind.
        ctx.contentResolver.openOutputStream(target, "wt")!!.bufferedWriter().use { it.write(content) }
    }
}
