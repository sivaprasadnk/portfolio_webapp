package dev.sivaprasadnk.yt_downloader_mobile

import android.app.DownloadManager
import android.content.ContentValues
import android.content.Intent
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import android.media.MediaScannerConnection
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.nio.ByteBuffer
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val shareChannelName = "dev.sivaprasadnk.yt_downloader_mobile/share_intent"
    private val nativeMediaChannelName = "dev.sivaprasadnk.yt_downloader_mobile/native_media"

    private var initialSharedText: String? = null
    private var shareChannel: MethodChannel? = null
    private val ioExecutor = Executors.newCachedThreadPool()

    override fun onCreate(savedInstanceState: Bundle?) {
        initialSharedText = consumeIncomingLink(intent)
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        shareChannel = MethodChannel(messenger, shareChannelName).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "getInitialSharedText" -> {
                        val pending = initialSharedText ?: consumeIncomingLink(intent)
                        initialSharedText = null
                        result.success(pending)
                    }
                    else -> result.notImplemented()
                }
            }
        }

        MethodChannel(messenger, nativeMediaChannelName).setMethodCallHandler { call, result ->
            when (call.method) {
                "supportsAv1Muxing" -> {
                    result.success(Build.VERSION.SDK_INT >= 34)
                }

                "openDownloadsFolder" -> {
                    try {
                        val dmIntent = Intent(DownloadManager.ACTION_VIEW_DOWNLOADS).apply {
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(dmIntent)
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }

                "muxVideoAndAudio" -> {
                    val videoPath = call.argument<String>("videoPath")
                    val audioPath = call.argument<String>("audioPath")
                    val outputPath = call.argument<String>("outputPath")
                    val container = call.argument<String>("container") ?: "mp4"

                    if (videoPath.isNullOrBlank() || audioPath.isNullOrBlank() || outputPath.isNullOrBlank()) {
                        result.error("INVALID_ARGS", "Missing videoPath, audioPath, or outputPath", null)
                        return@setMethodCallHandler
                    }

                    ioExecutor.execute {
                        try {
                            muxVideoAndAudio(videoPath, audioPath, outputPath, container)
                            runOnUiThread { result.success(true) }
                        } catch (e: Exception) {
                            try {
                                File(outputPath).delete()
                            } catch (_: Exception) {
                            }
                            runOnUiThread {
                                result.error("MUX_FAILED", e.message ?: "MediaMuxer failed", null)
                            }
                        }
                    }
                }

                "saveFileToPublicDownloads" -> {
                    val filePath = call.argument<String>("filePath")
                    val fileName = call.argument<String>("fileName")
                    val mimeType = call.argument<String>("mimeType") ?: "application/octet-stream"

                    if (filePath.isNullOrBlank() || fileName.isNullOrBlank()) {
                        result.error("INVALID_ARGS", "Missing filePath or fileName", null)
                        return@setMethodCallHandler
                    }

                    ioExecutor.execute {
                        try {
                            val savedUri = saveFileToDownloads(filePath, fileName, mimeType)
                            runOnUiThread { result.success(savedUri) }
                        } catch (e: Exception) {
                            runOnUiThread {
                                result.error("DOWNLOADS_SAVE_FAILED", e.message ?: "Save failed", null)
                            }
                        }
                    }
                }

                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val shared = consumeIncomingLink(intent)
        if (!shared.isNullOrBlank()) {
            val channel = shareChannel
            if (channel != null) {
                channel.invokeMethod("onSharedText", shared)
            } else {
                initialSharedText = shared
            }
        }
    }

    override fun onDestroy() {
        ioExecutor.shutdown()
        super.onDestroy()
    }

    private fun consumeIncomingLink(intent: Intent?): String? {
        if (intent == null) return null
        val extracted: String? = when (intent.action) {
            Intent.ACTION_SEND -> {
                val direct = intent.getStringExtra(Intent.EXTRA_TEXT)
                    ?: intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()
                val fromClip = if (direct.isNullOrBlank() && intent.clipData != null && intent.clipData!!.itemCount > 0) {
                    intent.clipData!!.getItemAt(0)?.coerceToText(this)?.toString()
                } else {
                    null
                }
                val subject = intent.getStringExtra(Intent.EXTRA_SUBJECT)
                val combined = listOfNotNull(subject, direct ?: fromClip)
                    .map { it.trim() }
                    .filter { it.isNotEmpty() }
                    .joinToString(" ")
                combined.ifBlank { null }
            }

            Intent.ACTION_VIEW -> {
                intent.dataString?.trim()?.ifBlank { null }
            }

            else -> null
        }

        if (!extracted.isNullOrBlank()) {
            intent.action = Intent.ACTION_MAIN
            intent.removeExtra(Intent.EXTRA_TEXT)
        }
        return extracted
    }

    private fun muxVideoAndAudio(
        videoPath: String,
        audioPath: String,
        outputPath: String,
        container: String,
    ) {
        val outFile = File(outputPath)
        outFile.parentFile?.mkdirs()
        if (outFile.exists()) {
            outFile.delete()
        }

        val videoExtractor = MediaExtractor()
        val audioExtractor = MediaExtractor()
        var muxer: MediaMuxer? = null
        var muxerStarted = false

        try {
            videoExtractor.setDataSource(videoPath)
            audioExtractor.setDataSource(audioPath)

            var videoFormat: MediaFormat? = null
            for (i in 0 until videoExtractor.trackCount) {
                val fmt = videoExtractor.getTrackFormat(i)
                val mime = fmt.getString(MediaFormat.KEY_MIME) ?: ""
                if (mime.startsWith("video/")) {
                    videoExtractor.selectTrack(i)
                    videoFormat = fmt
                    break
                }
            }

            var audioFormat: MediaFormat? = null
            for (i in 0 until audioExtractor.trackCount) {
                val fmt = audioExtractor.getTrackFormat(i)
                val mime = fmt.getString(MediaFormat.KEY_MIME) ?: ""
                if (mime.startsWith("audio/")) {
                    audioExtractor.selectTrack(i)
                    audioFormat = fmt
                    break
                }
            }

            if (videoFormat == null || audioFormat == null) {
                throw IllegalStateException("Could not find valid video/audio tracks to mux.")
            }

            val outputFormat = if (container.lowercase().contains("webm")) {
                MediaMuxer.OutputFormat.MUXER_OUTPUT_WEBM
            } else {
                MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4
            }

            muxer = MediaMuxer(outputPath, outputFormat)
            val videoTrackIdx = muxer.addTrack(videoFormat)
            val audioTrackIdx = muxer.addTrack(audioFormat)
            muxer.start()
            muxerStarted = true

            var maxInputSize = 4 * 1024 * 1024 // 4 MB default
            if (videoFormat.containsKey(MediaFormat.KEY_MAX_INPUT_SIZE)) {
                val reported = videoFormat.getInteger(MediaFormat.KEY_MAX_INPUT_SIZE)
                if (reported > maxInputSize) {
                    maxInputSize = reported
                }
            }

            val buffer = ByteBuffer.allocateDirect(maxInputSize)
            val bufferInfo = MediaCodec.BufferInfo()

            var videoDurationUs = Long.MAX_VALUE
            if (videoFormat.containsKey(MediaFormat.KEY_DURATION)) {
                val dur = videoFormat.getLong(MediaFormat.KEY_DURATION)
                if (dur > 0L) videoDurationUs = dur
            }
            var maxObservedVideoPtsUs = 0L

            while (true) {
                buffer.clear()
                val sampleSize = videoExtractor.readSampleData(buffer, 0)
                if (sampleSize < 0) break
                val pts = videoExtractor.sampleTime
                if (pts < 0) break
                if (pts > maxObservedVideoPtsUs) {
                    maxObservedVideoPtsUs = pts
                }
                bufferInfo.offset = 0
                bufferInfo.size = sampleSize
                bufferInfo.presentationTimeUs = pts
                bufferInfo.flags = if ((videoExtractor.sampleFlags and MediaExtractor.SAMPLE_FLAG_SYNC) != 0) {
                    MediaCodec.BUFFER_FLAG_KEY_FRAME
                } else {
                    0
                }
                muxer.writeSampleData(videoTrackIdx, buffer, bufferInfo)
                videoExtractor.advance()
            }

            val audioCutoffUs = when {
                videoDurationUs != Long.MAX_VALUE -> videoDurationUs + 500_000L
                maxObservedVideoPtsUs > 0L -> maxObservedVideoPtsUs + 500_000L
                else -> Long.MAX_VALUE
            }

            var lastAudioPtsUs = -1L
            while (true) {
                buffer.clear()
                val sampleSize = audioExtractor.readSampleData(buffer, 0)
                if (sampleSize < 0) break
                val pts = audioExtractor.sampleTime
                if (pts < 0 || pts > audioCutoffUs) break
                if (pts <= lastAudioPtsUs) {
                    audioExtractor.advance()
                    continue
                }
                lastAudioPtsUs = pts
                bufferInfo.offset = 0
                bufferInfo.size = sampleSize
                bufferInfo.presentationTimeUs = pts
                bufferInfo.flags = if ((audioExtractor.sampleFlags and MediaExtractor.SAMPLE_FLAG_SYNC) != 0) {
                    MediaCodec.BUFFER_FLAG_KEY_FRAME
                } else {
                    0
                }
                muxer.writeSampleData(audioTrackIdx, buffer, bufferInfo)
                audioExtractor.advance()
            }

            muxer.stop()
            muxerStarted = false
        } finally {
            try {
                videoExtractor.release()
            } catch (_: Exception) {
            }
            try {
                audioExtractor.release()
            } catch (_: Exception) {
            }
            try {
                if (muxerStarted) {
                    muxer?.stop()
                }
            } catch (_: Exception) {
            }
            try {
                muxer?.release()
            } catch (_: Exception) {
            }
        }
    }

    private fun saveFileToDownloads(
        filePath: String,
        fileName: String,
        mimeType: String,
    ): String {
        val srcFile = File(filePath)
        if (!srcFile.exists()) {
            throw IllegalStateException("Source file does not exist: $filePath")
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val resolver = applicationContext.contentResolver
            val contentValues = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, fileName)
                put(MediaStore.MediaColumns.MIME_TYPE, mimeType)
                put(
                    MediaStore.MediaColumns.RELATIVE_PATH,
                    "${Environment.DIRECTORY_DOWNLOADS}/StreamSave Studio"
                )
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }

            val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, contentValues)
                ?: throw IllegalStateException("MediaStore.Downloads returned null URI")

            try {
                resolver.openOutputStream(uri)?.use { outStream ->
                    FileInputStream(srcFile).use { inStream ->
                        inStream.copyTo(outStream, bufferSize = 256 * 1024)
                    }
                } ?: throw IllegalStateException("Could not open MediaStore output stream")

                val doneValues = ContentValues().apply {
                    put(MediaStore.MediaColumns.IS_PENDING, 0)
                }
                resolver.update(uri, doneValues, null, null)
                return uri.toString()
            } catch (e: Exception) {
                try {
                    resolver.delete(uri, null, null)
                } catch (_: Exception) {
                }
                throw e
            }
        } else {
            @Suppress("DEPRECATION")
            val downloadsRoot = Environment.getExternalStoragePublicDirectory(
                Environment.DIRECTORY_DOWNLOADS
            )
            val targetDir = File(downloadsRoot, "StreamSave Studio")
            if (!targetDir.exists()) {
                targetDir.mkdirs()
            }
            val destFile = File(targetDir, fileName)
            FileInputStream(srcFile).use { inStream ->
                FileOutputStream(destFile).use { outStream ->
                    inStream.copyTo(outStream, bufferSize = 256 * 1024)
                }
            }
            MediaScannerConnection.scanFile(
                applicationContext,
                arrayOf(destFile.absolutePath),
                arrayOf(mimeType),
                null
            )
            return destFile.absolutePath
        }
    }
}
