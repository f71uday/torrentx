package com.torrentx.torrentx

import android.net.Uri
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    companion object {
        private const val CONTENT_URI_CHANNEL = "com.torrentx.torrentx/content_uri"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CONTENT_URI_CHANNEL,
        ).setMethodCallHandler { call, result ->
            if (call.method == "copyContentUri") {
                val uriString = call.argument<String>("uri")
                if (uriString.isNullOrBlank()) {
                    result.error("INVALID_URI", "URI is empty", null)
                    return@setMethodCallHandler
                }
                try {
                    val uri = Uri.parse(uriString)
                    val displayName = resolveDisplayName(uri) ?: "incoming.torrent"
                    val safeName = displayName
                        .replace(Regex("[^a-zA-Z0-9._-]"), "_")
                        .let { if (it.lowercase().endsWith(".torrent")) it else "$it.torrent" }
                    val outDir = File(cacheDir, "incoming_torrents").apply { mkdirs() }
                    val outFile = File(outDir, "${System.currentTimeMillis()}_$safeName")
                    val input = contentResolver.openInputStream(uri)
                        ?: run {
                            result.error("OPEN_FAILED", "Could not open input stream for $uriString", null)
                            return@setMethodCallHandler
                        }
                    input.use { src ->
                        outFile.outputStream().use { dst ->
                            src.copyTo(dst)
                        }
                    }
                    result.success(outFile.absolutePath)
                } catch (e: Exception) {
                    result.error("COPY_FAILED", e.message ?: "Failed to read content URI", null)
                }
            } else {
                result.notImplemented()
            }
        }
    }

    private fun resolveDisplayName(uri: Uri): String? {
        return try {
            contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
                ?.use { cursor ->
                    if (cursor.moveToFirst()) {
                        val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                        if (idx >= 0) cursor.getString(idx) else null
                    } else {
                        null
                    }
                }
        } catch (_: Exception) {
            null
        }
    }
}
