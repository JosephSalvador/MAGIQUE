package com.magiquegroup.client

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL

class MainActivity : FlutterActivity() {
    private val channelName = "com.magiquegroup/app_updater"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName).setMethodCallHandler { call, result ->
            when (call.method) {
                "openExternalUrl" -> {
                    val url = call.argument<String>("url") ?: ""
                    try {
                        val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("OPEN_URL_FAILED", e.message, null)
                    }
                }
                "downloadAndInstallApk" -> {
                    val url = call.argument<String>("url") ?: ""
                    val rawFileName = call.argument<String>("fileName") ?: "magique-update.apk"
                    val safeName = rawFileName.replace(Regex("[^a-zA-Z0-9._-]"), "_")
                    Thread {
                        try {
                            val updatesDir = File(cacheDir, "updates").apply { mkdirs() }
                            updatesDir.listFiles()?.forEach { it.delete() }
                            val targetFile = File(updatesDir, safeName)

                            val conn = (URL(url).openConnection() as HttpURLConnection).apply {
                                instanceFollowRedirects = true
                                connectTimeout = 20000
                                readTimeout = 120000
                                requestMethod = "GET"
                            }
                            conn.connect()
                            if (conn.responseCode !in 200..299) {
                                runOnUiThread {
                                    result.error("HTTP_${conn.responseCode}", "Download failed (${conn.responseCode})", null)
                                }
                                return@Thread
                            }
                            conn.inputStream.use { input ->
                                FileOutputStream(targetFile).use { output ->
                                    input.copyTo(output)
                                }
                            }
                            conn.disconnect()

                            runOnUiThread {
                                try {
                                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !packageManager.canRequestPackageInstalls()) {
                                        val permIntent = Intent(
                                            Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                            Uri.parse("package:$packageName")
                                        ).apply { addFlags(Intent.FLAG_ACTIVITY_NEW_TASK) }
                                        startActivity(permIntent)
                                        result.success("PERMISSION_REQUIRED")
                                        return@runOnUiThread
                                    }

                                    val apkUri = FileProvider.getUriForFile(
                                        this,
                                        "$packageName.fileprovider",
                                        targetFile
                                    )
                                    val installIntent = Intent(Intent.ACTION_VIEW).apply {
                                        setDataAndType(apkUri, "application/vnd.android.package-archive")
                                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
                                    }
                                    startActivity(installIntent)
                                    result.success("INSTALLER_LAUNCHED")
                                } catch (e: Exception) {
                                    result.error("INSTALL_INTENT_FAILED", e.message, null)
                                }
                            }
                        } catch (e: Exception) {
                            runOnUiThread {
                                result.error("DOWNLOAD_FAILED", e.message, null)
                            }
                        }
                    }.start()
                }
                else -> result.notImplemented()
            }
        }
    }
}
