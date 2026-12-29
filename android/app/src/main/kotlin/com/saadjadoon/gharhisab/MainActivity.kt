package com.saadjadoon.gharhisab

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import androidx.core.app.NotificationCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val channelName = "hisaab_kitaab/native"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    // Previous app (v6.0) mirror: SharedPreferences
                    // "hisaabkitaab", keys hk_db / hk_onboarded. Reading it
                    // here is what carries the user's records over on an
                    // in-place update.
                    "getLegacy" -> {
                        val prefs = getSharedPreferences("hisaabkitaab", MODE_PRIVATE)
                        result.success(
                            mapOf(
                                "hk_db" to prefs.getString("hk_db", null),
                                "hk_onboarded" to prefs.getString("hk_onboarded", null)
                            )
                        )
                    }
                    "saveLegacy" -> {
                        val prefs = getSharedPreferences("hisaabkitaab", MODE_PRIVATE)
                        prefs.edit()
                            .putString("hk_db", call.argument<String>("hk_db"))
                            .putString("hk_onboarded", call.argument<String>("hk_onboarded"))
                            .apply()
                        result.success(true)
                    }
                    "saveDownload" -> {
                        val name = call.argument<String>("name") ?: "file"
                        val bytes = call.argument<ByteArray>("bytes") ?: ByteArray(0)
                        val mime = call.argument<String>("mime") ?: "application/octet-stream"
                        result.success(saveToDownloads(name, bytes, mime))
                    }
                    "shareFile" -> {
                        val name = call.argument<String>("name") ?: "file"
                        val bytes = call.argument<ByteArray>("bytes") ?: ByteArray(0)
                        val mime = call.argument<String>("mime") ?: "application/octet-stream"
                        result.success(shareFile(name, bytes, mime))
                    }
                    "notify" -> {
                        val title = call.argument<String>("title") ?: "Hisaab Kitaab"
                        val text = call.argument<String>("text") ?: ""
                        showNotification(title, text)
                        result.success(true)
                    }
                    "requestNotify" -> {
                        if (Build.VERSION.SDK_INT >= 33 &&
                            checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) !=
                            PackageManager.PERMISSION_GRANTED
                        ) {
                            requestPermissions(
                                arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), 41
                            )
                        }
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun saveToDownloads(name: String, bytes: ByteArray, mime: String): Boolean {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val values = ContentValues().apply {
                    put(MediaStore.Downloads.DISPLAY_NAME, name)
                    put(MediaStore.Downloads.MIME_TYPE, mime)
                    put(MediaStore.Downloads.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
                    put(MediaStore.Downloads.IS_PENDING, 1)
                }
                val resolver = contentResolver
                val uri: Uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                    ?: return false
                resolver.openOutputStream(uri)?.use { it.write(bytes) } ?: return false
                values.clear()
                values.put(MediaStore.Downloads.IS_PENDING, 0)
                resolver.update(uri, values, null, null)
                true
            } else {
                // Android 9 and below: write to the public Downloads folder
                // when permitted; otherwise report failure so the app falls
                // back to the share sheet instead of hiding the file in
                // app-private storage while claiming it is in Downloads.
                if (checkSelfPermission(android.Manifest.permission.WRITE_EXTERNAL_STORAGE) !=
                    PackageManager.PERMISSION_GRANTED
                ) {
                    requestPermissions(
                        arrayOf(android.Manifest.permission.WRITE_EXTERNAL_STORAGE), 42
                    )
                    return false
                }
                @Suppress("DEPRECATION")
                val dir = Environment.getExternalStoragePublicDirectory(
                    Environment.DIRECTORY_DOWNLOADS
                )
                if (!dir.exists()) dir.mkdirs()
                File(dir, name).writeBytes(bytes)
                true
            }
        } catch (e: Exception) {
            false
        }
    }

    private fun shareFile(name: String, bytes: ByteArray, mime: String): Boolean {
        return try {
            val dir = File(cacheDir, "shared").apply { mkdirs() }
            val file = File(dir, name)
            file.writeBytes(bytes)
            val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
            val intent = Intent(Intent.ACTION_SEND).apply {
                type = mime
                putExtra(Intent.EXTRA_STREAM, uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivity(Intent.createChooser(intent, "Share file"))
            true
        } catch (e: Exception) {
            false
        }
    }

    private fun showNotification(title: String, text: String) {
        try {
            if (Build.VERSION.SDK_INT >= 33 &&
                checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) !=
                PackageManager.PERMISSION_GRANTED
            ) {
                // Ask now; the notification itself is delivered next time,
                // once permission is granted (posting before the grant
                // would silently drop it anyway).
                requestPermissions(
                    arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), 41
                )
                return
            }
            val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val channel = NotificationChannel(
                    "month_summary", "Month Summary",
                    NotificationManager.IMPORTANCE_DEFAULT
                ).apply { description = "Month-end hisaab summary" }
                manager.createNotificationChannel(channel)
            }
            val notification = NotificationCompat.Builder(this, "month_summary")
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle(title)
                .setContentText(text)
                .setStyle(NotificationCompat.BigTextStyle().bigText(text))
                .setAutoCancel(true)
                .build()
            manager.notify(1001, notification)
        } catch (e: Exception) {
            // Notifications are best-effort; the in-app bell always works.
        }
    }
}
