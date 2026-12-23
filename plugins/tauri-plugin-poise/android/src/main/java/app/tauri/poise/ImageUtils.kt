package app.tauri.poise

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.ExifInterface
import android.net.Uri
import android.util.Base64
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.io.InputStream
import java.security.MessageDigest

/**
 * Gate 0 image intake helpers.
 *
 * The picked `content://` URI grant is only valid for the current task/session,
 * so the image is copied *immediately* into app-private storage
 * (`filesDir/poise/reference.jpg`), downsampled so a 50 MP photo cannot OOM the
 * overlay service, EXIF-rotation applied, and aspect ratio preserved.
 */
object ImageUtils {
    /** Longest edge of the bitmap kept for the overlay. */
    const val MAX_DIMENSION = 2048
    /** Longest edge of the small preview returned to the WebView. */
    const val PREVIEW_MAX_DIMENSION = 640

    data class CopiedImage(
        val file: File,
        val width: Int,
        val height: Int,
        val aspectRatio: Double,
        val previewDataUrl: String,
        val sourceUri: String,
    )

    fun calculateSampleSize(srcW: Int, srcH: Int, maxDim: Int): Int {
        // Halve until the longest edge fits maxDim (power-of-two sample size
        // is what BitmapFactory honours; result may be up to ~2x smaller).
        var sample = 1
        var w = srcW
        var h = srcH
        while (maxOf(w, h) > maxDim && sample < 64) {
            w /= 2
            h /= 2
            sample *= 2
        }
        return sample
    }

    fun exifRotationDegrees(input: InputStream): Float {
        return try {
            val exif = ExifInterface(input)
            when (exif.getAttributeInt(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL)) {
                ExifInterface.ORIENTATION_ROTATE_90 -> 90f
                ExifInterface.ORIENTATION_ROTATE_180 -> 180f
                ExifInterface.ORIENTATION_ROTATE_270 -> 270f
                else -> 0f
            }
        } catch (_: Exception) {
            0f
        }
    }

    fun rotateIfNeeded(bitmap: Bitmap, degrees: Float): Bitmap {
        if (degrees == 0f) return bitmap
        val matrix = Matrix().apply { postRotate(degrees) }
        val rotated = Bitmap.createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, matrix, true)
        if (rotated !== bitmap) bitmap.recycle()
        return rotated
    }

    /** Copy [uri] into app-private storage, downsampled, EXIF-rotated. Caller: background thread. */
    fun copyAndDownsample(context: Context, uri: Uri): CopiedImage {
        val resolver = context.contentResolver

        // 1. Bounds only — no pixel allocation yet. NOTE: with
        // inJustDecodeBounds=true decodeStream() returns a null bitmap by
        // design while filling `bounds`, so its return value must not be
        // treated as failure (that was an emulator-caught bug — see GATE0_REPORT.md).
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        val boundsStream = resolver.openInputStream(uri)
            ?: throw IllegalArgumentException("Could not open picked image")
        boundsStream.use { BitmapFactory.decodeStream(it, null, bounds) }
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) {
            throw IllegalArgumentException("Picked file is not a decodable image")
        }
        val rotation = resolver.openInputStream(uri)?.use { exifRotationDegrees(it) } ?: 0f
        val swapsAxes = rotation == 90f || rotation == 270f
        val effectiveW = if (swapsAxes) bounds.outHeight else bounds.outWidth
        val effectiveH = if (swapsAxes) bounds.outWidth else bounds.outHeight
        val sample = calculateSampleSize(effectiveW, effectiveH, MAX_DIMENSION)

        // 2. Sampled decode (power-of-two), then EXIF rotation.
        val opts = BitmapFactory.Options().apply { inSampleSize = sample }
        val sampled = resolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, opts) }
            ?: throw IllegalArgumentException("Could not decode picked image")
        val bitmap = rotateIfNeeded(sampled, rotation)

        // 3. Persist app-private copy so the overlay service never depends on the picker URI grant.
        val dir = File(context.filesDir, "poise").apply { mkdirs() }
        val outFile = File(dir, "reference.jpg")
        FileOutputStream(outFile).use { out ->
            bitmap.compress(Bitmap.CompressFormat.JPEG, 90, out)
        }

        // 4. Small preview data URL for the Poise WebView (asset protocol not required).
        val previewDataUrl = makePreviewDataUrl(bitmap)

        val result = CopiedImage(
            file = outFile,
            width = bitmap.width,
            height = bitmap.height,
            aspectRatio = bitmap.width.toDouble() / bitmap.height.toDouble(),
            previewDataUrl = previewDataUrl,
            sourceUri = uri.toString(),
        )
        bitmap.recycle()
        return result
    }

    fun makePreviewDataUrl(bitmap: Bitmap): String {
        val scale = PREVIEW_MAX_DIMENSION.toFloat() / maxOf(bitmap.width, bitmap.height)
        val previewBitmap =
            if (scale < 1f) {
                Bitmap.createScaledBitmap(
                    bitmap,
                    (bitmap.width * scale).toInt().coerceAtLeast(1),
                    (bitmap.height * scale).toInt().coerceAtLeast(1),
                    true,
                )
            } else {
                bitmap
            }
        val baos = ByteArrayOutputStream()
        previewBitmap.compress(Bitmap.CompressFormat.JPEG, 78, baos)
        if (previewBitmap !== bitmap) previewBitmap.recycle()
        val b64 = Base64.encodeToString(baos.toByteArray(), Base64.NO_WRAP)
        return "data:image/jpeg;base64,$b64"
    }

    // ---------- Phase 3 library storage ----------

    data class StoredImage(
        val id: String,
        val imageFile: File,
        val thumbnailFile: File,
        val width: Int,
        val height: Int,
        val aspectRatio: Double,
        val duplicate: Boolean,
    )

    /**
     * Copy a picked/shared [uri] into app-private library storage:
     * streams to a temp file while computing SHA-256 (stable library id +
     * duplicate detection), then writes a ≤2048px full copy and a ≤512px
     * thumbnail (both EXIF-rotated JPEGs) under `filesDir/library/`.
     * Caller: background thread (multi-image loops must not block UI).
     */
    fun storeImageFromUri(context: Context, uri: Uri): StoredImage {
        val resolver = context.contentResolver
        val tmpDir = File(context.cacheDir, "poise-import").apply { mkdirs() }
        val tmp = File.createTempFile("import-", ".bin", tmpDir)
        val digest = MessageDigest.getInstance("SHA-256")
        try {
            resolver.openInputStream(uri)?.use { input ->
                FileOutputStream(tmp).use { out ->
                    val buf = ByteArray(16 * 1024)
                    while (true) {
                        val n = input.read(buf)
                        if (n <= 0) break
                        digest.update(buf, 0, n)
                        out.write(buf, 0, n)
                    }
                }
            } ?: throw IllegalArgumentException("Could not open image uri")
            val id = digest.digest().joinToString("") { "%02x".format(it) }

            val libDir = File(context.filesDir, "library").apply { mkdirs() }
            val thumbDir = File(libDir, "thumbs").apply { mkdirs() }
            val fullFile = File(libDir, "$id.jpg")
            val thumbFile = File(thumbDir, "$id.jpg")
            val duplicate = fullFile.exists() && thumbFile.exists()

            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeFile(tmp.absolutePath, bounds)
            if (bounds.outWidth <= 0 || bounds.outHeight <= 0) {
                throw IllegalArgumentException("Not a decodable image")
            }
            if (!duplicate) {
                val rotation = FileInputStream(tmp).use { exifRotationDegrees(it) }
                val swaps = rotation == 90f || rotation == 270f
                val effW = if (swaps) bounds.outHeight else bounds.outWidth
                val effH = if (swaps) bounds.outWidth else bounds.outHeight
                val opts = BitmapFactory.Options().apply {
                    inSampleSize = calculateSampleSize(effW, effH, MAX_DIMENSION)
                }
                val sampled = BitmapFactory.decodeFile(tmp.absolutePath, opts)
                    ?: throw IllegalArgumentException("Could not decode image")
                val bitmap = rotateIfNeeded(sampled, rotation)
                FileOutputStream(fullFile).use { bitmap.compress(Bitmap.CompressFormat.JPEG, 90, it) }
                val thumb = scaleToMax(bitmap, 512)
                FileOutputStream(thumbFile).use { thumb.compress(Bitmap.CompressFormat.JPEG, 82, it) }
                if (thumb !== bitmap) thumb.recycle()
                bitmap.recycle()
            }
            val dims = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeFile(fullFile.absolutePath, dims)
            return StoredImage(
                id = id,
                imageFile = fullFile,
                thumbnailFile = thumbFile,
                width = dims.outWidth,
                height = dims.outHeight,
                aspectRatio = if (dims.outHeight > 0) dims.outWidth.toDouble() / dims.outHeight else 1.0,
                duplicate = duplicate,
            )
        } finally {
            tmp.delete()
        }
    }

    fun scaleToMax(bitmap: Bitmap, maxDim: Int): Bitmap {
        val scale = maxDim.toFloat() / maxOf(bitmap.width, bitmap.height)
        if (scale >= 1f) return bitmap
        return Bitmap.createScaledBitmap(
            bitmap,
            (bitmap.width * scale).toInt().coerceAtLeast(1),
            (bitmap.height * scale).toInt().coerceAtLeast(1),
            true,
        )
    }

    /** Batch preview data-URLs for library thumbnails (feed cards after restart). */
    fun previewDataUrlForFile(path: String, maxDim: Int = 480): String? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(path, bounds)
        if (bounds.outWidth <= 0) return null
        val opts = BitmapFactory.Options().apply {
            inSampleSize = calculateSampleSize(bounds.outWidth, bounds.outHeight, maxDim)
        }
        val bmp = BitmapFactory.decodeFile(path, opts) ?: return null
        val scaled = scaleToMax(bmp, maxDim)
        val baos = ByteArrayOutputStream()
        scaled.compress(Bitmap.CompressFormat.JPEG, 72, baos)
        if (scaled !== bmp) scaled.recycle()
        bmp.recycle()
        return "data:image/jpeg;base64," + Base64.encodeToString(baos.toByteArray(), Base64.NO_WRAP)
    }

    /** Decode an app-private file for the overlay, bounded to [MAX_DIMENSION]. */
    fun decodeSampledFile(path: String): Bitmap? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(path, bounds)
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
        val opts = BitmapFactory.Options().apply {
            inSampleSize = calculateSampleSize(bounds.outWidth, bounds.outHeight, MAX_DIMENSION)
        }
        return BitmapFactory.decodeFile(path, opts)
    }
}
