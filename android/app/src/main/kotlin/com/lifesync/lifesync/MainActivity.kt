package com.lifesync.lifesync

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * One channel for everything Dart can't do itself: the backup folder
 * (Storage Access Framework), home-screen widget refresh and taps, app
 * version, and opening the update download link.
 */
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var pendingFolder: MethodChannel.Result? = null
    private var link: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        link = intent?.data?.toString()
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "lifesync/native").apply {
            setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "takeLink" -> result.success(link).also { link = null }
                        "version" -> result.success(packageManager.getPackageInfo(packageName, 0).versionName)
                        "openUrl" -> {
                            startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(call.arguments as String)))
                            result.success(null)
                        }
                        "updateWidget" -> {
                            ExpenseWidget.save(this@MainActivity, call.arguments as String)
                            result.success(null)
                        }
                        "pickFolder" -> {
                            pendingFolder = result
                            startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT_TREE), PICK_FOLDER)
                        }
                        "folderName" -> result.success(Backups.folderName(this@MainActivity, call.arguments as String))
                        "list" -> result.success(Backups.list(this@MainActivity, call.arguments as String))
                        "read" -> result.success(Backups.read(this@MainActivity, call.arguments as String))
                        "delete" -> {
                            DocumentsContract.deleteDocument(contentResolver, Uri.parse(call.arguments as String))
                            result.success(null)
                        }
                        "write" -> {
                            Backups.write(this@MainActivity, call.argument<String>("folder")!!, call.argument<String>("name")!!, call.argument<String>("content")!!)
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("failed", e.message, null)
                }
            }
        }
    }

    // singleTop: a widget tap while the app is open lands here.
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        intent.data?.let { channel?.invokeMethod("link", it.toString()) }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != PICK_FOLDER) return
        val uri = data?.data
        if (resultCode == Activity.RESULT_OK && uri != null) {
            contentResolver.takePersistableUriPermission(
                uri, Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
            )
            pendingFolder?.success(uri.toString())
        } else {
            pendingFolder?.success(null)
        }
        pendingFolder = null
    }

    companion object {
        private const val PICK_FOLDER = 4201
    }
}
