package com.antigravity.downloader.downloader_app

import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.media.MediaScannerConnection
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.StatFs
import android.provider.MediaStore
import androidx.annotation.NonNull
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.antigravity.downloader/native"

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "scanMediaFile" -> {
                    val filePath = call.argument<String>("filePath")
                    val mimeType = call.argument<String>("mimeType")
                    if (filePath != null) {
                        MediaScannerConnection.scanFile(
                            applicationContext,
                            arrayOf(filePath),
                            if (mimeType != null) arrayOf(mimeType) else null
                        ) { _, _ -> }
                        result.success(true)
                    } else {
                        result.error("INVALID_PATH", "File path cannot be null", null)
                    }
                }
                "saveToPublicDownloads" -> {
                    val sourcePath = call.argument<String>("sourcePath")
                    val displayName = call.argument<String>("displayName")
                    val mimeType = call.argument<String>("mimeType") ?: "application/octet-stream"

                    if (sourcePath.isNullOrBlank() || displayName.isNullOrBlank()) {
                        result.error("INVALID_ARGS", "sourcePath and displayName are required", null)
                        return@setMethodCallHandler
                    }

                    Thread {
                        try {
                            val saved = saveFileToPublicDownloads(sourcePath, displayName, mimeType)
                            runOnUiThread { result.success(saved) }
                        } catch (e: Exception) {
                            runOnUiThread {
                                result.error("SAVE_ERROR", e.localizedMessage ?: "Failed to save to Downloads", null)
                            }
                        }
                    }.start()
                }
                "isOnWifi" -> {
                    result.success(checkIsOnWifi())
                }
                "openExternalUrl" -> {
                    val url = call.argument<String>("url")
                    if (url != null && (url.startsWith("https://") || url.startsWith("http://"))) {
                        try {
                            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("OPEN_URL_ERROR", e.localizedMessage, null)
                        }
                    } else {
                        result.error("INVALID_URL", "Only http/https URLs are supported", null)
                    }
                }
                "getAvailableStorage" -> {
                    try {
                        val path = Environment.getDataDirectory()
                        val stat = StatFs(path.path)
                        val availableBytes = stat.availableBlocksLong * stat.blockSizeLong
                        result.success(availableBytes)
                    } catch (e: Exception) {
                        result.error("STORAGE_ERROR", e.localizedMessage, null)
                    }
                }
                else -> {
                    result.notImplemented()
                }
            }
        }
    }

    private fun checkIsOnWifi(): Boolean {
        val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager ?: return false
        val network = cm.activeNetwork ?: return false
        val caps = cm.getNetworkCapabilities(network) ?: return false
        return caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)
    }

    private fun sanitizeDisplayName(rawName: String): String {
        val base = rawName.substringAfterLast('/').substringAfterLast('\\')
        val cleaned = base
            .replace("..", "_")
            .replace(Regex("[<>:\"/\\\\|?*\\x00-\\x1F\\x7F]"), "_")
            .trimStart('.', ' ')
            .trim()
        return if (cleaned.isEmpty()) "media_${System.currentTimeMillis()}.mp4" else cleaned
    }

    private fun saveFileToPublicDownloads(
        sourcePath: String,
        displayName: String,
        mimeType: String
    ): Map<String, String> {
        val safeDisplayName = sanitizeDisplayName(displayName)
        val sourceFile = File(sourcePath)
        if (!sourceFile.exists() || sourceFile.length() == 0L) {
            throw IllegalStateException("Source media file is missing or empty")
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val resolver = applicationContext.contentResolver
            val relativePath = "${Environment.DIRECTORY_DOWNLOADS}/UniversalDownloader"
            val values = ContentValues().apply {
                put(MediaStore.Downloads.DISPLAY_NAME, safeDisplayName)
                put(MediaStore.Downloads.MIME_TYPE, mimeType)
                put(MediaStore.Downloads.RELATIVE_PATH, relativePath)
                put(MediaStore.Downloads.IS_PENDING, 1)
            }

            val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                ?: throw IllegalStateException("Failed to create MediaStore entry")

            try {
                resolver.openOutputStream(uri)?.use { out ->
                    FileInputStream(sourceFile).use { input ->
                        input.copyTo(out)
                    }
                } ?: throw IllegalStateException("Failed to open MediaStore output stream")

                val publishValues = ContentValues().apply {
                    put(MediaStore.Downloads.IS_PENDING, 0)
                }
                resolver.update(uri, publishValues, null, null)

                var actualName = safeDisplayName
                resolver.query(
                    uri,
                    arrayOf(MediaStore.Downloads.DISPLAY_NAME),
                    null,
                    null,
                    null
                )?.use { cursor ->
                    if (cursor.moveToFirst()) {
                        val idx = cursor.getColumnIndex(MediaStore.Downloads.DISPLAY_NAME)
                        if (idx >= 0) {
                            actualName = cursor.getString(idx) ?: safeDisplayName
                        }
                    }
                }

                sourceFile.delete()
                val publicDir = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS)
                val targetPath = File(File(publicDir, "UniversalDownloader"), actualName).absolutePath

                return mapOf(
                    "uri" to uri.toString(),
                    "filePath" to targetPath,
                    "displayName" to actualName
                )
            } catch (e: Exception) {
                resolver.delete(uri, null, null)
                throw e
            }
        } else {
            val downloadsDir = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS)
            val appDir = File(downloadsDir, "UniversalDownloader")
            if (!appDir.exists()) {
                appDir.mkdirs()
            }

            val targetFile = resolveUniqueFile(appDir, safeDisplayName)
            FileInputStream(sourceFile).use { input ->
                FileOutputStream(targetFile).use { out ->
                    input.copyTo(out)
                }
            }
            sourceFile.delete()

            MediaScannerConnection.scanFile(
                applicationContext,
                arrayOf(targetFile.absolutePath),
                arrayOf(mimeType),
                null
            )

            return mapOf(
                "filePath" to targetFile.absolutePath,
                "displayName" to targetFile.name
            )
        }
    }

    private fun resolveUniqueFile(dir: File, name: String): File {
        var candidate = File(dir, name)
        if (!candidate.exists()) return candidate

        val dotIndex = name.lastIndexOf('.')
        val base = if (dotIndex > 0) name.substring(0, dotIndex) else name
        val ext = if (dotIndex > 0) name.substring(dotIndex) else ""

        var counter = 1
        while (candidate.exists()) {
            candidate = File(dir, "$base ($counter)$ext")
            counter++
        }
        return candidate
    }
}
