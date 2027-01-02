package com.example.sosial_media

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.content.ContentUris
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.graphics.SurfaceTexture
import android.hardware.camera2.CameraCaptureSession
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraDevice
import android.hardware.camera2.CameraManager
import android.media.MediaPlayer
import android.media.MediaRecorder
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.util.Base64
import android.util.Size
import android.view.Surface
import android.view.TextureView
import android.view.View
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileOutputStream
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "qcumber/media_permissions"
        private const val PREFS_NAME = "qcumber_media_prefs"
        private const val KEY_FILE_ACCESS_GRANTED = "file_access_granted"
        private const val REQ_GALLERY = 4101
        private const val REQ_CAMERA = 4102
        private const val REQ_AUDIO = 4103
        private const val REQ_FILE = 4104
        private const val REQ_PICK_PDF = 4105
    }

    private var mediaChannel: MethodChannel? = null
    private var pendingGalleryResult: MethodChannel.Result? = null
    private var pendingCameraResult: MethodChannel.Result? = null
    private var pendingAudioResult: MethodChannel.Result? = null
    private var pendingFilePermResult: MethodChannel.Result? = null
    private var pendingPickPdfResult: MethodChannel.Result? = null

    private var mediaRecorder: MediaRecorder? = null
    private var activeVoiceFile: File? = null
    private var voiceStartMs: Long = 0L

    private var mediaPlayer: MediaPlayer? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        flutterEngine.platformViewsController.registry.registerViewFactory(
            "qcumber/live_camera_view",
            QcumberLiveCameraViewFactory()
        )
        mediaChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        mediaChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "hasGalleryPermission" -> result.success(hasGalleryAccess())
                "requestGalleryPermission" -> handleGalleryPermission(result)
                "requestCameraPermission" -> handleCameraPermission(result)
                "requestAudioPermission" -> handleAudioPermission(result)
                "hasFilePermission" -> result.success(hasFileAccess())
                "requestFilePermission" -> handleFilePermission(result)
                "confirmFilePermission" -> {
                    getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
                        .edit()
                        .putBoolean(KEY_FILE_ACCESS_GRANTED, true)
                        .apply()
                    result.success(true)
                }
                "loadGalleryImages" -> {
                    val limit = call.argument<Int>("limit") ?: 60
                    loadGalleryImages(limit, result)
                }
                "compressImageForChat" -> {
                    val path = call.argument<String>("path") ?: ""
                    compressImageForChat(path, result)
                }
                "startVoiceRecording" -> startVoiceRecording(result)
                "stopVoiceRecording" -> stopVoiceRecording(result)
                "cancelVoiceRecording" -> cancelVoiceRecording(result)
                "playVoiceNote" -> {
                    val data = call.argument<String>("data") ?: ""
                    val messageId = call.argument<String>("messageId") ?: ""
                    playVoiceNote(data, messageId, result)
                }
                "stopVoiceNote" -> {
                    stopVoicePlayer()
                    result.success(true)
                }
                "pickPdfFile" -> launchPdfPicker(result)
                "openDocument" -> {
                    val filePath = call.argument<String>("filePath")
                    val fileData = call.argument<String>("fileData")
                    val fileName = call.argument<String>("fileName") ?: "dokumen.pdf"
                    openDocument(filePath, fileData, fileName, result)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        releaseVoiceRecorder(deleteFile = true)
        stopVoicePlayer()
        super.onDestroy()
    }

    private fun isPermissionGranted(permission: String): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        return checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED
    }

    private fun hasGalleryAccess(): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            if (isPermissionGranted(Manifest.permission.READ_MEDIA_IMAGES)) {
                return true
            }
            if (Build.VERSION.SDK_INT >= 34 &&
                isPermissionGranted("android.permission.READ_MEDIA_VISUAL_USER_SELECTED")
            ) {
                return true
            }
            return false
        }
        return isPermissionGranted(Manifest.permission.READ_EXTERNAL_STORAGE)
    }

    private fun hasFileAccess(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            return isPermissionGranted(Manifest.permission.READ_EXTERNAL_STORAGE)
        }
        return getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
            .getBoolean(KEY_FILE_ACCESS_GRANTED, false)
    }

    private fun handleGalleryPermission(result: MethodChannel.Result) {
        if (hasGalleryAccess()) {
            result.success(true)
            return
        }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
            result.success(true)
            return
        }
        pendingGalleryResult?.success(false)
        pendingGalleryResult = result
        val perms = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            arrayOf(Manifest.permission.READ_MEDIA_IMAGES)
        } else {
            arrayOf(Manifest.permission.READ_EXTERNAL_STORAGE)
        }
        requestPermissions(perms, REQ_GALLERY)
    }

    private fun handleCameraPermission(result: MethodChannel.Result) {
        if (isPermissionGranted(Manifest.permission.CAMERA)) {
            result.success(true)
            return
        }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
            result.success(true)
            return
        }
        pendingCameraResult?.success(false)
        pendingCameraResult = result
        requestPermissions(arrayOf(Manifest.permission.CAMERA), REQ_CAMERA)
    }

    private fun handleAudioPermission(result: MethodChannel.Result) {
        if (isPermissionGranted(Manifest.permission.RECORD_AUDIO)) {
            result.success(true)
            return
        }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
            result.success(true)
            return
        }
        pendingAudioResult?.success(false)
        pendingAudioResult = result
        requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), REQ_AUDIO)
    }

    private fun handleFilePermission(result: MethodChannel.Result) {
        if (hasFileAccess()) {
            result.success(true)
            return
        }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            pendingFilePermResult?.success(false)
            pendingFilePermResult = result
            requestPermissions(arrayOf(Manifest.permission.READ_EXTERNAL_STORAGE), REQ_FILE)
            return
        }
        // Android 13+: signal Flutter to show one-time confirmation if needed
        result.success(false)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        when (requestCode) {
            REQ_GALLERY -> {
                val res = pendingGalleryResult
                pendingGalleryResult = null
                res?.success(hasGalleryAccess())
            }
            REQ_CAMERA -> {
                val res = pendingCameraResult
                pendingCameraResult = null
                val granted = grantResults.isNotEmpty() &&
                    grantResults[0] == PackageManager.PERMISSION_GRANTED
                res?.success(granted)
            }
            REQ_AUDIO -> {
                val res = pendingAudioResult
                pendingAudioResult = null
                val granted = grantResults.isNotEmpty() &&
                    grantResults[0] == PackageManager.PERMISSION_GRANTED
                res?.success(granted)
            }
            REQ_FILE -> {
                val res = pendingFilePermResult
                pendingFilePermResult = null
                val granted = grantResults.isNotEmpty() &&
                    grantResults[0] == PackageManager.PERMISSION_GRANTED
                if (granted) {
                    getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
                        .edit()
                        .putBoolean(KEY_FILE_ACCESS_GRANTED, true)
                        .apply()
                }
                res?.success(granted)
            }
        }
    }

    private fun startVoiceRecording(result: MethodChannel.Result) {
        if (!isPermissionGranted(Manifest.permission.RECORD_AUDIO)) {
            result.success(false)
            return
        }
        releaseVoiceRecorder(deleteFile = true)
        try {
            val outFile = File(cacheDir, "qc_voice_${System.currentTimeMillis()}.m4a")
            val recorder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                MediaRecorder(this)
            } else {
                @Suppress("DEPRECATION")
                MediaRecorder()
            }
            recorder.setAudioSource(MediaRecorder.AudioSource.MIC)
            recorder.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
            recorder.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
            recorder.setAudioSamplingRate(22050)
            recorder.setAudioEncodingBitRate(32000)
            recorder.setOutputFile(outFile.absolutePath)
            recorder.prepare()
            recorder.start()

            mediaRecorder = recorder
            activeVoiceFile = outFile
            voiceStartMs = System.currentTimeMillis()
            result.success(true)
        } catch (e: Exception) {
            releaseVoiceRecorder(deleteFile = true)
            result.error("RECORD_ERROR", e.message, null)
        }
    }

    private fun stopVoiceRecording(result: MethodChannel.Result) {
        val recorder = mediaRecorder
        val file = activeVoiceFile
        if (recorder == null || file == null) {
            result.success(null)
            return
        }
        val elapsedMs = max(0L, System.currentTimeMillis() - voiceStartMs)
        try {
            recorder.stop()
        } catch (_: Exception) {
        }
        try {
            recorder.release()
        } catch (_: Exception) {
        }
        mediaRecorder = null
        activeVoiceFile = null

        if (!file.exists() || file.length() == 0L) {
            file.delete()
            result.success(null)
            return
        }

        Thread {
            try {
                val bytes = file.readBytes()
                val audioData = if (bytes.size <= 700 * 1024) {
                    "data:audio/mp4;base64," + Base64.encodeToString(bytes, Base64.NO_WRAP)
                } else {
                    ""
                }
                val payload = hashMapOf<String, Any>(
                    "path" to file.absolutePath,
                    "durationMs" to elapsedMs,
                    "audioData" to audioData
                )
                runOnUiThread { result.success(payload) }
            } catch (e: Exception) {
                runOnUiThread { result.error("READ_AUDIO_ERROR", e.message, null) }
            }
        }.start()
    }

    private fun cancelVoiceRecording(result: MethodChannel.Result) {
        releaseVoiceRecorder(deleteFile = true)
        result.success(true)
    }

    private fun releaseVoiceRecorder(deleteFile: Boolean) {
        try {
            mediaRecorder?.stop()
        } catch (_: Exception) {
        }
        try {
            mediaRecorder?.release()
        } catch (_: Exception) {
        }
        mediaRecorder = null
        if (deleteFile) {
            try {
                activeVoiceFile?.delete()
            } catch (_: Exception) {
            }
        }
        activeVoiceFile = null
    }

    private fun playVoiceNote(data: String, messageId: String, result: MethodChannel.Result) {
        stopVoicePlayer()
        if (data.isBlank()) {
            result.success(false)
            return
        }
        Thread {
            try {
                val sourcePath: String = if (data.startsWith("data:audio/")) {
                    val commaIdx = data.indexOf(',')
                    val b64 = if (commaIdx >= 0) data.substring(commaIdx + 1) else data
                    val decoded = Base64.decode(b64, Base64.DEFAULT)
                    val tempFile = File(cacheDir, "qc_play_${data.hashCode()}.m4a")
                    FileOutputStream(tempFile).use { it.write(decoded) }
                    tempFile.absolutePath
                } else {
                    data
                }

                runOnUiThread {
                    try {
                        val player = MediaPlayer()
                        player.setDataSource(sourcePath)
                        player.setOnCompletionListener {
                            stopVoicePlayer()
                            mediaChannel?.invokeMethod("onVoicePlaybackCompleted", messageId)
                        }
                        player.setOnErrorListener { _, _, _ ->
                            stopVoicePlayer()
                            mediaChannel?.invokeMethod("onVoicePlaybackCompleted", messageId)
                            true
                        }
                        player.prepare()
                        player.start()
                        mediaPlayer = player
                        result.success(true)
                    } catch (e: Exception) {
                        stopVoicePlayer()
                        result.success(false)
                    }
                }
            } catch (_: Exception) {
                runOnUiThread { result.success(false) }
            }
        }.start()
    }

    private fun stopVoicePlayer() {
        try {
            mediaPlayer?.stop()
        } catch (_: Exception) {
        }
        try {
            mediaPlayer?.release()
        } catch (_: Exception) {
        }
        mediaPlayer = null
    }

    private fun launchPdfPicker(result: MethodChannel.Result) {
        pendingPickPdfResult?.success(null)
        pendingPickPdfResult = result
        try {
            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = "application/pdf"
                putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("application/pdf"))
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            @Suppress("DEPRECATION")
            startActivityForResult(intent, REQ_PICK_PDF)
        } catch (e: Exception) {
            pendingPickPdfResult = null
            result.error("PICK_PDF_ERROR", e.message, null)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQ_PICK_PDF) {
            val res = pendingPickPdfResult
            pendingPickPdfResult = null
            val uri: Uri? = if (resultCode == Activity.RESULT_OK) data?.data else null
            if (uri == null || res == null) {
                res?.success(null)
                return
            }

            Thread {
                try {
                    var displayName = "Dokumen.pdf"
                    contentResolver.query(uri, null, null, null, null)?.use { cursor ->
                        val nameIdx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                        if (cursor.moveToFirst() && nameIdx >= 0) {
                            val queriedName = cursor.getString(nameIdx)
                            if (!queriedName.isNullOrBlank()) {
                                displayName = queriedName
                            }
                        }
                    }
                    val safeName = displayName.replace(Regex("[^A-Za-z0-9._-]"), "_")
                    val outFile = File(cacheDir, "qc_doc_${System.currentTimeMillis()}_$safeName")
                    val bytes = contentResolver.openInputStream(uri)?.use { input ->
                        input.readBytes()
                    } ?: ByteArray(0)

                    if (bytes.isEmpty()) {
                        runOnUiThread { res.success(null) }
                        return@Thread
                    }

                    FileOutputStream(outFile).use { it.write(bytes) }
                    val fileData = if (bytes.size <= 650 * 1024) {
                        "data:application/pdf;base64," + Base64.encodeToString(bytes, Base64.NO_WRAP)
                    } else {
                        ""
                    }

                    val payload = hashMapOf<String, Any>(
                        "fileName" to displayName,
                        "filePath" to outFile.absolutePath,
                        "fileSize" to bytes.size,
                        "fileData" to fileData
                    )
                    runOnUiThread { res.success(payload) }
                } catch (e: Exception) {
                    runOnUiThread { res.error("READ_PDF_ERROR", e.message, null) }
                }
            }.start()
        }
    }

    private fun openDocument(
        filePath: String?,
        fileData: String?,
        fileName: String,
        result: MethodChannel.Result
    ) {
        Thread {
            try {
                var targetFile: File? = null
                if (!filePath.isNullOrBlank()) {
                    val f = File(filePath)
                    if (f.exists() && f.length() > 0) {
                        targetFile = f
                    }
                }
                if (targetFile == null && !fileData.isNullOrBlank() && fileData.startsWith("data:")) {
                    val commaIdx = fileData.indexOf(',')
                    val b64 = if (commaIdx >= 0) fileData.substring(commaIdx + 1) else fileData
                    val bytes = Base64.decode(b64, Base64.DEFAULT)
                    val safeName = fileName.replace(Regex("[^A-Za-z0-9._-]"), "_")
                    val cached = File(cacheDir, "qc_open_${fileData.hashCode()}_$safeName")
                    FileOutputStream(cached).use { it.write(bytes) }
                    targetFile = cached
                }

                if (targetFile == null || !targetFile.exists()) {
                    runOnUiThread { result.success(false) }
                    return@Thread
                }

                val uri = FileProvider.getUriForFile(
                    this,
                    "${packageName}.fileprovider",
                    targetFile
                )
                val viewIntent = Intent(Intent.ACTION_VIEW).apply {
                    setDataAndType(uri, "application/pdf")
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                runOnUiThread {
                    try {
                        startActivity(Intent.createChooser(viewIntent, "Buka $fileName"))
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }
            } catch (_: Exception) {
                runOnUiThread { result.success(false) }
            }
        }.start()
    }

    private fun compressImageForChat(path: String, result: MethodChannel.Result) {
        if (path.isBlank()) {
            result.success("")
            return
        }
        Thread {
            try {
                val file = File(path)
                if (!file.exists()) {
                    runOnUiThread { result.success("") }
                    return@Thread
                }
                val rawBytes = file.readBytes()
                if (rawBytes.size <= 550 * 1024) {
                    val mime = if (path.lowercase().endsWith(".png")) "image/png" else "image/jpeg"
                    val dataUri = "data:$mime;base64," + Base64.encodeToString(rawBytes, Base64.NO_WRAP)
                    runOnUiThread { result.success(dataUri) }
                    return@Thread
                }

                val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                BitmapFactory.decodeFile(path, bounds)
                val maxDim = max(bounds.outWidth, bounds.outHeight)
                var sampleSize = 1
                while (maxDim / sampleSize > 1280) {
                    sampleSize *= 2
                }
                val decodeOpts = BitmapFactory.Options().apply { inSampleSize = sampleSize }
                var bmp = BitmapFactory.decodeFile(path, decodeOpts)
                if (bmp == null) {
                    runOnUiThread { result.success("") }
                    return@Thread
                }

                val w = bmp.width
                val h = bmp.height
                if (max(w, h) > 1280) {
                    val scale = 1280.0 / max(w, h)
                    val scaled = Bitmap.createScaledBitmap(
                        bmp,
                        (w * scale).roundToInt(),
                        (h * scale).roundToInt(),
                        true
                    )
                    if (scaled != bmp) {
                        bmp.recycle()
                        bmp = scaled
                    }
                }

                var compressed = ByteArray(0)
                for (q in intArrayOf(82, 70, 58, 45)) {
                    val out = ByteArrayOutputStream()
                    bmp.compress(Bitmap.CompressFormat.JPEG, q, out)
                    compressed = out.toByteArray()
                    if (compressed.size <= 550 * 1024) break
                }
                bmp.recycle()

                val dataUri = "data:image/jpeg;base64," + Base64.encodeToString(compressed, Base64.NO_WRAP)
                runOnUiThread { result.success(dataUri) }
            } catch (_: Exception) {
                runOnUiThread { result.success("") }
            }
        }.start()
    }

    private fun loadGalleryImages(limit: Int, result: MethodChannel.Result) {
        Thread {
            val paths = ArrayList<String>()
            try {
                val projection = arrayOf(
                    MediaStore.Images.Media._ID,
                    MediaStore.Images.Media.DATA
                )
                val sortOrder = "${MediaStore.Images.Media.DATE_ADDED} DESC"
                contentResolver.query(
                    MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
                    projection,
                    null,
                    null,
                    sortOrder
                )?.use { cursor ->
                    val idCol = cursor.getColumnIndexOrThrow(MediaStore.Images.Media._ID)
                    val dataCol = cursor.getColumnIndex(MediaStore.Images.Media.DATA)

                    while (cursor.moveToNext() && paths.size < limit) {
                        val id = cursor.getLong(idCol)
                        val rawPath = if (dataCol >= 0) cursor.getString(dataCol) else null
                        if (!rawPath.isNullOrBlank()) {
                            val f = File(rawPath)
                            if (f.exists() && f.canRead()) {
                                paths.add(rawPath)
                                continue
                            }
                        }
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                            val thumbFile = File(cacheDir, "qc_gallery_$id.jpg")
                            if (thumbFile.exists() && thumbFile.length() > 0) {
                                paths.add(thumbFile.absolutePath)
                                continue
                            }
                            try {
                                val uri = ContentUris.withAppendedId(
                                    MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
                                    id
                                )
                                val bmp = contentResolver.loadThumbnail(uri, Size(480, 480), null)
                                FileOutputStream(thumbFile).use { out ->
                                    bmp.compress(Bitmap.CompressFormat.JPEG, 85, out)
                                }
                                bmp.recycle()
                                paths.add(thumbFile.absolutePath)
                            } catch (_: Exception) {
                            }
                        }
                    }
                }
            } catch (_: Exception) {
            }
            runOnUiThread {
                result.success(paths)
            }
        }.start()
    }
}

private class QcumberLiveCameraViewFactory :
    PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
        return QcumberLiveCameraView(context)
    }
}

private class QcumberLiveCameraView(
    private val context: Context
) : PlatformView, TextureView.SurfaceTextureListener {

    private val textureView = TextureView(context)
    private var cameraThread: HandlerThread? = null
    private var cameraHandler: Handler? = null
    private var cameraDevice: CameraDevice? = null
    private var captureSession: CameraCaptureSession? = null
    private var previewSize: Size = Size(1280, 720)
    private var isDisposed = false

    init {
        textureView.surfaceTextureListener = this
    }

    override fun getView(): View = textureView

    override fun dispose() {
        isDisposed = true
        closeCamera()
        stopBackgroundThread()
    }

    override fun onSurfaceTextureAvailable(surface: SurfaceTexture, width: Int, height: Int) {
        if (isDisposed) return
        startBackgroundThread()
        openFrontCamera(surface, width, height)
    }

    override fun onSurfaceTextureSizeChanged(surface: SurfaceTexture, width: Int, height: Int) {
        configureTransform(width, height)
    }

    override fun onSurfaceTextureDestroyed(surface: SurfaceTexture): Boolean {
        closeCamera()
        stopBackgroundThread()
        return true
    }

    override fun onSurfaceTextureUpdated(surface: SurfaceTexture) {}

    private fun startBackgroundThread() {
        if (cameraThread != null) return
        val thread = HandlerThread("QcumberCameraThread")
        thread.start()
        cameraThread = thread
        cameraHandler = Handler(thread.looper)
    }

    private fun stopBackgroundThread() {
        try {
            cameraThread?.quitSafely()
            cameraThread?.join(300)
        } catch (_: Exception) {
        }
        cameraThread = null
        cameraHandler = null
    }

    private fun configureTransform(viewWidth: Int, viewHeight: Int) {
        if (viewWidth <= 0 || viewHeight <= 0) return
        val isPortraitView = viewHeight >= viewWidth
        val bufW = if (isPortraitView) {
            min(previewSize.width, previewSize.height).toFloat()
        } else {
            max(previewSize.width, previewSize.height).toFloat()
        }
        val bufH = if (isPortraitView) {
            max(previewSize.width, previewSize.height).toFloat()
        } else {
            min(previewSize.width, previewSize.height).toFloat()
        }
        if (bufW <= 0f || bufH <= 0f) return

        val viewRatio = viewWidth.toFloat() / viewHeight.toFloat()
        val bufRatio = bufW / bufH
        var scaleX = 1f
        var scaleY = 1f
        if (bufRatio > viewRatio) {
            scaleX = bufRatio / viewRatio
        } else {
            scaleY = viewRatio / bufRatio
        }
        val matrix = Matrix()
        matrix.setScale(scaleX, scaleY, viewWidth / 2f, viewHeight / 2f)
        textureView.post { textureView.setTransform(matrix) }
    }

    @SuppressLint("MissingPermission")
    private fun openFrontCamera(surfaceTexture: SurfaceTexture, width: Int, height: Int) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M &&
            context.checkSelfPermission(Manifest.permission.CAMERA) !=
                PackageManager.PERMISSION_GRANTED
        ) {
            return
        }

        val manager = context.getSystemService(Context.CAMERA_SERVICE) as? CameraManager ?: return
        try {
            var chosenId: String? = null
            for (id in manager.cameraIdList) {
                val chars = manager.getCameraCharacteristics(id)
                val facing = chars.get(CameraCharacteristics.LENS_FACING)
                if (facing == CameraCharacteristics.LENS_FACING_FRONT) {
                    chosenId = id
                    break
                }
            }
            if (chosenId == null && manager.cameraIdList.isNotEmpty()) {
                chosenId = manager.cameraIdList[0]
            }
            val camId = chosenId ?: return

            val chars = manager.getCameraCharacteristics(camId)
            val map = chars.get(CameraCharacteristics.SCALER_STREAM_CONFIGURATION_MAP)
            val choices = map?.getOutputSizes(SurfaceTexture::class.java)
            if (!choices.isNullOrEmpty()) {
                val targetRatio = max(width, height).toFloat() / max(1, min(width, height)).toFloat()
                previewSize = choices
                    .filter { it.width <= 1920 && it.height <= 1920 }
                    .minByOrNull { size ->
                        val ratio = max(size.width, size.height).toFloat() /
                            max(1, min(size.width, size.height)).toFloat()
                        abs(ratio - targetRatio)
                    } ?: choices[0]
            }

            surfaceTexture.setDefaultBufferSize(previewSize.width, previewSize.height)
            configureTransform(width, height)

            manager.openCamera(
                camId,
                object : CameraDevice.StateCallback() {
                    override fun onOpened(camera: CameraDevice) {
                        if (isDisposed) {
                            camera.close()
                            return
                        }
                        cameraDevice = camera
                        createPreviewSession(camera, surfaceTexture)
                    }

                    override fun onDisconnected(camera: CameraDevice) {
                        camera.close()
                        if (cameraDevice == camera) cameraDevice = null
                    }

                    override fun onError(camera: CameraDevice, error: Int) {
                        camera.close()
                        if (cameraDevice == camera) cameraDevice = null
                    }
                },
                cameraHandler
            )
        } catch (_: Exception) {
        }
    }

    private fun createPreviewSession(camera: CameraDevice, surfaceTexture: SurfaceTexture) {
        try {
            val previewSurface = Surface(surfaceTexture)
            val requestBuilder = camera.createCaptureRequest(CameraDevice.TEMPLATE_PREVIEW).apply {
                addTarget(previewSurface)
            }
            @Suppress("DEPRECATION")
            camera.createCaptureSession(
                listOf(previewSurface),
                object : CameraCaptureSession.StateCallback() {
                    override fun onConfigured(session: CameraCaptureSession) {
                        if (isDisposed || cameraDevice == null) {
                            session.close()
                            return
                        }
                        captureSession = session
                        try {
                            session.setRepeatingRequest(requestBuilder.build(), null, cameraHandler)
                        } catch (_: Exception) {
                        }
                    }

                    override fun onConfigureFailed(session: CameraCaptureSession) {}
                },
                cameraHandler
            )
        } catch (_: Exception) {
        }
    }

    private fun closeCamera() {
        try {
            captureSession?.close()
        } catch (_: Exception) {
        }
        captureSession = null
        try {
            cameraDevice?.close()
        } catch (_: Exception) {
        }
        cameraDevice = null
    }
}
