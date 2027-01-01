package com.example.sosial_media

import android.Manifest
import android.content.ContentUris
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.os.Build
import android.provider.MediaStore
import android.util.Size
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "qcumber/media_permissions"
        private const val REQ_GALLERY = 4101
        private const val REQ_CAMERA = 4102
    }

    private var pendingGalleryResult: MethodChannel.Result? = null
    private var pendingCameraResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestGalleryPermission" -> handleGalleryPermission(result)
                    "requestCameraPermission" -> handleCameraPermission(result)
                    "loadGalleryImages" -> {
                        val limit = call.argument<Int>("limit") ?: 60
                        loadGalleryImages(limit, result)
                    }
                    else -> result.notImplemented()
                }
            }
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
        }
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
