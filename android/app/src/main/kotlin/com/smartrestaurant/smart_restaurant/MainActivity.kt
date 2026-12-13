package com.smartrestaurant.smart_restaurant

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.content.ContentValues
import android.provider.MediaStore
import android.os.Build

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "smart_restaurant/qr_export")
            .setMethodCallHandler { call, result ->
                if (call.method != "savePng") { result.notImplemented(); return@setMethodCallHandler }
                val bytes = call.argument<ByteArray>("bytes")
                val filename = call.argument<String>("filename")
                if (Build.VERSION.SDK_INT < 29 || bytes == null || filename == null ||
                    !filename.matches(Regex("smart-restaurant-[A-Za-z0-9_-]+\\.png"))) {
                    result.error("unsupported", "PNG export requires Android 10+.", null)
                    return@setMethodCallHandler
                }
                try {
                    val values = ContentValues().apply {
                        put(MediaStore.Downloads.DISPLAY_NAME, filename)
                        put(MediaStore.Downloads.MIME_TYPE, "image/png")
                        put(MediaStore.Downloads.IS_PENDING, 1)
                    }
                    val uri = contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                        ?: throw IllegalStateException()
                    try {
                        contentResolver.openOutputStream(uri)!!.use { it.write(bytes) }
                        values.clear(); values.put(MediaStore.Downloads.IS_PENDING, 0)
                        contentResolver.update(uri, values, null, null)
                        result.success(null)
                    } catch (error: Exception) {
                        contentResolver.delete(uri, null, null); throw error
                    }
                } catch (_: Exception) { result.error("export_failed", "PNG export failed.", null) }
            }
    }
}
