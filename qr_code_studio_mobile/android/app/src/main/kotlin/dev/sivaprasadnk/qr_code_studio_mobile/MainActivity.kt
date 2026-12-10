package dev.sivaprasadnk.qr_code_studio_mobile

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

class MainActivity : FlutterActivity() {
    private val shareChannelName = "dev.sivaprasadnk.qr_code_studio_mobile/share_intent"
    private var shareChannel: MethodChannel? = null
    private var initialSharedPayload: Map<String, String>? = null
    private var pendingResumedPayload: Map<String, String>? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        initialSharedPayload = consumeShareIntent(intent)
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        shareChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            shareChannelName
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "getInitialSharedPayload" -> {
                        val payload = initialSharedPayload ?: consumeShareIntent(intent)
                        initialSharedPayload = null
                        result.success(payload)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val payload = consumeShareIntent(intent)
        if (payload != null) {
            if (shareChannel != null) {
                pendingResumedPayload = payload
            } else {
                initialSharedPayload = payload
            }
        }
    }

    override fun onResume() {
        super.onResume()
        val payload = pendingResumedPayload
        val channel = shareChannel
        if (payload != null && channel != null) {
            pendingResumedPayload = null
            window?.decorView?.post {
                channel.invokeMethod("onSharedPayload", payload)
            }
        }
    }

    private fun consumeShareIntent(intent: Intent?): Map<String, String>? {
        if (intent == null || intent.action != Intent.ACTION_SEND) return null
        val mime = intent.type?.lowercase() ?: ""

        var payload: Map<String, String>? = null
        if (mime.startsWith("text/")) {
            val direct = intent.getStringExtra(Intent.EXTRA_TEXT)
                ?: intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()
            val subject = intent.getStringExtra(Intent.EXTRA_SUBJECT)
            val combined = if (!direct.isNullOrBlank()) {
                direct.trim()
            } else {
                subject?.trim()
            }
            if (!combined.isNullOrBlank()) {
                payload = mapOf("type" to "text", "value" to combined)
            }
        } else if (mime.startsWith("image/")) {
            val streamUri: Uri? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
            } else {
                @Suppress("DEPRECATION")
                intent.getParcelableExtra(Intent.EXTRA_STREAM)
            }
            val effectiveUri = streamUri ?: if (intent.clipData != null && intent.clipData!!.itemCount > 0) {
                intent.clipData!!.getItemAt(0)?.uri
            } else {
                null
            }
            if (effectiveUri != null) {
                val cachedPath = copySharedImageToCache(effectiveUri)
                if (!cachedPath.isNullOrBlank()) {
                    payload = mapOf("type" to "image", "value" to cachedPath)
                }
            }
        }

        if (payload != null) {
            intent.action = Intent.ACTION_MAIN
            intent.removeExtra(Intent.EXTRA_TEXT)
            intent.removeExtra(Intent.EXTRA_STREAM)
        }
        return payload
    }

    private fun copySharedImageToCache(uri: Uri): String? {
        return try {
            val sharedDir = File(cacheDir, "shared_qr_images").apply {
                if (!exists()) mkdirs()
            }
            // Keep cache tidy by removing old shared temp files
            sharedDir.listFiles()?.forEach { old ->
                if (System.currentTimeMillis() - old.lastModified() > 3600_000L) {
                    try {
                        old.delete()
                    } catch (_: Exception) {
                    }
                }
            }
            val outFile = File(sharedDir, "shared_${System.currentTimeMillis()}.png")
            contentResolver.openInputStream(uri)?.use { input ->
                FileOutputStream(outFile).use { output ->
                    input.copyTo(output, bufferSize = 64 * 1024)
                }
            }
            if (outFile.exists() && outFile.length() > 0L) outFile.absolutePath else null
        } catch (_: Exception) {
            null
        }
    }
}
