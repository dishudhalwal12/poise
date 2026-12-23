package app.tauri.poise

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import android.provider.Settings
import androidx.activity.result.ActivityResult
import androidx.appcompat.app.AppCompatActivity
import androidx.core.content.ContextCompat
import app.tauri.annotation.ActivityCallback
import app.tauri.annotation.Command
import app.tauri.annotation.InvokeArg
import app.tauri.annotation.TauriPlugin
import app.tauri.plugin.Invoke
import app.tauri.plugin.JSObject
import app.tauri.plugin.Plugin
import org.json.JSONArray
import org.json.JSONObject

@InvokeArg
class GetPreviewsArgs {
    var paths: List<String> = emptyList()
}

@InvokeArg
class UpsertItemArgs {
    var id: String = ""
    var sourceType: String = "local"
    var sourceId: String = ""
    var imagePath: String = ""
    var thumbnailPath: String = ""
    var aspectRatio: Double = 1.0
    var status: String = "pending"
    var importedAt: Long = 0
    var lastActionAt: Long = 0
    var shuffleBatchId: String = ""
    var queuePosition: Int = 0
}

@InvokeArg
class DeleteItemArgs {
    var id: String = ""
}

@InvokeArg
class SetOpacityArgs {
    var opacity: Double = 0.5
}

@InvokeArg
class StartOverlayArgs {
    var imagePath: String = ""
    var opacity: Double = 0.5
    var poseLabel: String = ""
}

/**
 * Gate 0 Kotlin bridge. Method names here are the mobile-plugin targets
 * invoked from Rust (`run_mobile_plugin("pickLocalImage", ...)` etc.).
 */
@TauriPlugin
class PoisePlugin(private val activity: Activity) : Plugin(activity) {

    // ---------- image picker ----------

    @Command
    fun pickLocalImage(invoke: Invoke) {
        try {
            val intent = buildPickerIntent()
            startActivityForResult(invoke, intent, "onPickImageResult")
        } catch (e: ActivityNotFoundException) {
            // Photo picker unavailable on this device: fall back to SAF document picker.
            try {
                val fallback = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                    type = "image/*"
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                }
                startActivityForResult(invoke, fallback, "onPickImageResult")
            } catch (e2: Exception) {
                invoke.reject("No image picker available: ${e2.message}", null, e2)
            }
        } catch (e: Exception) {
            invoke.reject(e.message, null, e)
        }
    }

    private fun buildPickerIntent(): Intent {
        // PickVisualMedia intent on API 33+ (Android 13+ photo picker, no
        // storage permissions); ACTION_OPEN_DOCUMENT (SAF) below that.
        return if (Build.VERSION.SDK_INT >= 33) {
            Intent(MediaStore.ACTION_PICK_IMAGES).apply {
                type = "image/*"
            }
        } else {
            Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                type = "image/*"
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
        }
    }

    @ActivityCallback
    fun onPickImageResult(invoke: Invoke, result: ActivityResult) {
        val uri: Uri? = result.data?.data
            ?: result.data?.clipData?.let { if (it.itemCount > 0) it.getItemAt(0).uri else null }
        if (result.resultCode != Activity.RESULT_OK || uri == null) {
            val cancelled = JSObject()
            cancelled.put("cancelled", true)
            invoke.resolve(cancelled)
            return
        }
        // Copy + downsample immediately, off the main thread, while the
        // temporary picker URI grant is valid.
        Thread {
            try {
                val copied = ImageUtils.copyAndDownsample(activity, uri)
                val out = JSObject()
                out.put("cancelled", false)
                out.put("sourceUri", copied.sourceUri)
                out.put("imagePath", copied.file.absolutePath)
                out.put("width", copied.width)
                out.put("height", copied.height)
                out.put("aspectRatio", copied.aspectRatio)
                out.put("previewDataUrl", copied.previewDataUrl)
                out.put("copiedBytes", copied.file.length())
                activity.runOnUiThread { invoke.resolve(out) }
            } catch (e: Exception) {
                activity.runOnUiThread { invoke.reject(e.message, null, e) }
            }
        }.start()
    }

    // ---------- overlay permission ----------

    @Command
    fun checkOverlayPermission(invoke: Invoke) {
        val granted = Settings.canDrawOverlays(activity)
        val out = JSObject()
        out.put("granted", granted)
        out.put("canDrawOverlays", granted)
        invoke.resolve(out)
    }

    @Command
    fun requestOverlayPermission(invoke: Invoke) {
        try {
            val intent = Intent(
                Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                Uri.parse("package:" + activity.packageName),
            )
            startActivityForResult(invoke, intent, "onOverlayPermissionResult")
        } catch (e: Exception) {
            invoke.reject(e.message, null, e)
        }
    }

    @ActivityCallback
    fun onOverlayPermissionResult(invoke: Invoke, result: ActivityResult) {
        // Re-check on return (Settings activity result code is not reliable);
        // JS also re-checks on window focus. This is the clean resume point.
        val granted = Settings.canDrawOverlays(activity)
        val out = JSObject()
        out.put("granted", granted)
        out.put("canDrawOverlays", granted)
        out.put("resultCode", result.resultCode)
        invoke.resolve(out)
    }

    // ---------- overlay session ----------

    @Command
    fun startOverlaySession(invoke: Invoke) {
        try {
            val args = invoke.parseArgs(StartOverlayArgs::class.java)
            if (!Settings.canDrawOverlays(activity)) {
                invoke.reject(
                    "Overlay permission not granted (Settings.canDrawOverlays == false). " +
                        "Call requestOverlayPermission() first.",
                )
                return
            }
            if (args.imagePath.isBlank()) {
                invoke.reject("imagePath is required (call pickLocalImage() first)")
                return
            }
            val intent = Intent(activity, OverlayService::class.java).apply {
                action = OverlayService.ACTION_START
                putExtra(OverlayService.EXTRA_IMAGE_PATH, args.imagePath)
                putExtra(
                    OverlayService.EXTRA_OPACITY,
                    args.opacity.toFloat().coerceIn(0f, 1f),
                )
                putExtra(OverlayService.EXTRA_POSE_LABEL, args.poseLabel)
            }
            // Started while Poise is foregrounded; the service calls
            // startForeground(specialUse) immediately and attaches the
            // bounded window. JS polls getLastDiagnostics().overlayAttached
            // and only then launches the camera.
            ContextCompat.startForegroundService(activity, intent)
            val out = JSObject()
            out.put("started", true)
            out.put("imagePath", args.imagePath)
            out.put("opacity", args.opacity)
            out.put("poseLabel", args.poseLabel)
            out.put("serviceClass", OverlayService::class.java.name)
            invoke.resolve(out)
        } catch (e: Exception) {
            invoke.reject(e.message, null, e)
        }
    }

    @Command
    fun stopOverlaySession(invoke: Invoke) {
        try {
            val intent = Intent(activity, OverlayService::class.java).apply {
                action = OverlayService.ACTION_STOP
            }
            activity.stopService(intent)
            val out = JSObject()
            out.put("stopped", true)
            invoke.resolve(out)
        } catch (e: Exception) {
            invoke.reject(e.message, null, e)
        }
    }

    // ---------- native camera handoff ----------

    @Command
    fun launchStillImageCamera(invoke: Invoke) {
        try {
            val origin = presentingActivity(invoke) ?: activity
            val intent = Intent(MediaStore.INTENT_ACTION_STILL_IMAGE_CAMERA).apply {
                // Camera has its own taskAffinity; NEW_TASK mirrors how
                // system launchers start it and avoids task-affinity quirks.
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            val resolveInfo = origin.packageManager.resolveActivity(
                intent,
                PackageManager.MATCH_DEFAULT_ONLY,
            )
            val component = resolveInfo?.activityInfo?.let {
                "${it.packageName}/${it.name}"
            }
            if (component == null) {
                OverlayDiagnostics.resolvedCameraComponent = null
                OverlayDiagnostics.lastError =
                    "No handler resolved for android.media.action.STILL_IMAGE_CAMERA"
                invoke.reject(OverlayDiagnostics.lastError)
                return
            }
            OverlayDiagnostics.resolvedCameraComponent = component
            origin.startActivity(intent)
            val out = JSObject()
            out.put("launched", true)
            out.put("action", MediaStore.INTENT_ACTION_STILL_IMAGE_CAMERA)
            out.put("resolvedComponent", component)
            invoke.resolve(out)
        } catch (e: ActivityNotFoundException) {
            OverlayDiagnostics.lastError = "Still-image camera activity not found: ${e.message}"
            invoke.reject(OverlayDiagnostics.lastError, null, e)
        } catch (e: Exception) {
            invoke.reject(e.message, null, e)
        }
    }

    // ---------- diagnostics ----------

    @Command
    fun getLastDiagnostics(invoke: Invoke) {
        val granted = Settings.canDrawOverlays(activity)
        val extra = JSObject()
        extra.put("overlayPermissionGranted", granted)
        extra.put("packageName", activity.packageName)
        extra.put("targetSdk", activity.applicationInfo.targetSdkVersion)
        extra.put("deviceSdk", Build.VERSION.SDK_INT)
        invoke.resolve(OverlayDiagnostics.toJSObject(extra))
    }

    // ---------- Phase 3: library picker / previews / DB / shares ----------

    private val db: PoiseDatabase by lazy { PoiseDatabase(activity.applicationContext) }
    private val pendingShares = mutableListOf<JSONObject>()

    @Command
    fun pickMultipleImages(invoke: Invoke) {
        try {
            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                type = "image/*"
                putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivityForResult(invoke, intent, "onPickMultipleResult")
        } catch (e: Exception) {
            invoke.reject(e.message, null, e)
        }
    }

    @ActivityCallback
    fun onPickMultipleResult(invoke: Invoke, result: ActivityResult) {
        val uris = mutableListOf<Uri>()
        result.data?.let { data ->
            data.clipData?.let { clip ->
                for (i in 0 until clip.itemCount) clip.getItemAt(i).uri?.let { uris.add(it) }
            }
            if (uris.isEmpty()) data.data?.let { uris.add(it) }
        }
        if (result.resultCode != Activity.RESULT_OK || uris.isEmpty()) {
            val out = JSObject()
            out.put("cancelled", true)
            out.put("items", JSONArray())
            out.put("importedCount", 0)
            out.put("duplicateCount", 0)
            invoke.resolve(out)
            return
        }
        Thread {
            try {
                val items = JSONArray()
                var duplicates = 0
                var firstError: String? = null
                for (uri in uris) {
                    try {
                        val stored = ImageUtils.storeImageFromUri(activity, uri)
                        if (stored.duplicate) duplicates++
                        items.put(storedToJson(stored, "local"))
                    } catch (e: Exception) {
                        if (firstError == null) firstError = e.message
                    }
                }
                val out = JSObject()
                out.put("cancelled", false)
                out.put("items", items)
                out.put("importedCount", items.length())
                out.put("duplicateCount", duplicates)
                if (firstError != null) out.put("firstError", firstError)
                activity.runOnUiThread { invoke.resolve(out) }
            } catch (e: Exception) {
                activity.runOnUiThread { invoke.reject(e.message, null, e) }
            }
        }.start()
    }

    private fun storedToJson(stored: ImageUtils.StoredImage, sourceType: String): JSONObject {
        val o = JSONObject()
        o.put("id", stored.id)
        o.put("sourceType", sourceType)
        o.put("sourceId", stored.id)
        o.put("imagePath", stored.imageFile.absolutePath)
        o.put("thumbnailPath", stored.thumbnailFile.absolutePath)
        o.put("width", stored.width)
        o.put("height", stored.height)
        o.put("aspectRatio", stored.aspectRatio)
        o.put("duplicate", stored.duplicate)
        return o
    }

    @Command
    fun getPreviews(invoke: Invoke) {
        try {
            val args = invoke.parseArgs(GetPreviewsArgs::class.java)
            Thread {
                try {
                    val previews = JSONArray()
                    for (path in args.paths) {
                        val url = ImageUtils.previewDataUrlForFile(path)
                        if (url != null) {
                            val o = JSONObject()
                            o.put("path", path)
                            o.put("dataUrl", url)
                            previews.put(o)
                        }
                    }
                    val out = JSObject()
                    out.put("previews", previews)
                    activity.runOnUiThread { invoke.resolve(out) }
                } catch (e: Exception) {
                    activity.runOnUiThread { invoke.reject(e.message, null, e) }
                }
            }.start()
        } catch (e: Exception) {
            invoke.reject(e.message, null, e)
        }
    }

    @Command
    fun dbLoadState(invoke: Invoke) {
        try { invoke.resolve(db.loadState()) } catch (e: Exception) { invoke.reject(e.message, null, e) }
    }

    @Command
    fun dbUpsertItem(invoke: Invoke) {
        try {
            val a = invoke.parseArgs(UpsertItemArgs::class.java)
            val o = JSONObject()
            o.put("id", a.id); o.put("sourceType", a.sourceType); o.put("sourceId", a.sourceId)
            o.put("imagePath", a.imagePath); o.put("thumbnailPath", a.thumbnailPath)
            o.put("aspectRatio", a.aspectRatio); o.put("status", a.status)
            o.put("importedAt", a.importedAt); o.put("lastActionAt", a.lastActionAt)
            o.put("shuffleBatchId", a.shuffleBatchId); o.put("queuePosition", a.queuePosition)
            db.upsertItem(o)
            val out = JSObject(); out.put("saved", true); out.put("id", a.id)
            invoke.resolve(out)
        } catch (e: Exception) { invoke.reject(e.message, null, e) }
    }

    @Command
    fun dbDeleteItem(invoke: Invoke) {
        try {
            val a = invoke.parseArgs(DeleteItemArgs::class.java)
            db.deleteItem(a.id)
            val out = JSObject(); out.put("deleted", true); out.put("id", a.id)
            invoke.resolve(out)
        } catch (e: Exception) { invoke.reject(e.message, null, e) }
    }

    @Command
    fun dbClearAll(invoke: Invoke) {
        try {
            db.clearAll()
            // Clear local content = metadata + stored image files (PRD DATA-05).
            try { java.io.File(activity.filesDir, "library").deleteRecursively() } catch (_: Exception) {}
            val out = JSObject(); out.put("cleared", true)
            invoke.resolve(out)
        } catch (e: Exception) { invoke.reject(e.message, null, e) }
    }

    @Command
    fun dbSetOverlayOpacity(invoke: Invoke) {
        try {
            val a = invoke.parseArgs(SetOpacityArgs::class.java)
            db.setOverlayOpacity(a.opacity)
            val out = JSObject(); out.put("saved", true); out.put("opacity", a.opacity)
            invoke.resolve(out)
        } catch (e: Exception) { invoke.reject(e.message, null, e) }
    }

    @Command
    fun getPendingShares(invoke: Invoke) {
        val shares = JSONArray()
        synchronized(pendingShares) {
            for (s in pendingShares) shares.put(s)
            pendingShares.clear()
        }
        val out = JSObject()
        out.put("shares", shares)
        invoke.resolve(out)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handleShareIntent(intent)
    }

    @Suppress("DEPRECATION")
    private fun streamUrisFrom(intent: Intent): List<Uri> {
        // Senders variously put streams in EXTRA_STREAM, intent.data, or
        // ClipData (the latter two also carry the URI grant). Collect all.
        val collected = linkedSetOf<Uri>()
        intent.clipData?.let { clip ->
            for (i in 0 until clip.itemCount) clip.getItemAt(i).uri?.let { collected.add(it) }
        }
        if (intent.action == Intent.ACTION_SEND || intent.action == Intent.ACTION_SEND_MULTIPLE) {
            intent.data?.let { collected.add(it) }
        }
        val fromExtra = when (intent.action) {
            Intent.ACTION_SEND -> {
                val uri = if (Build.VERSION.SDK_INT >= 33) {
                    intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
                } else {
                    intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM)
                }
                listOfNotNull(uri)
            }
            Intent.ACTION_SEND_MULTIPLE -> {
                val list = if (Build.VERSION.SDK_INT >= 33) {
                    intent.getParcelableArrayListExtra(Intent.EXTRA_STREAM, Uri::class.java)
                } else {
                    intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM)
                }
                list ?: emptyList()
            }
            else -> emptyList()
        }
        collected.addAll(fromExtra)
        return collected.toList()
    }

    private fun handleShareIntent(intent: Intent) {
        if (intent.action != Intent.ACTION_SEND && intent.action != Intent.ACTION_SEND_MULTIPLE) return
        val uris = streamUrisFrom(intent)
        val text = intent.getStringExtra(Intent.EXTRA_TEXT)
        // Copy immediately on a background thread while the sender's
        // temporary URI grants are valid (IMP-10).
        Thread {
            try {
                for (uri in uris) {
                    try {
                        val stored = ImageUtils.storeImageFromUri(activity, uri)
                        val o = storedToJson(stored, "share")
                        o.put("kind", "image")
                        synchronized(pendingShares) { pendingShares.add(o) }
                    } catch (e: Exception) {
                        android.util.Log.e("PoiseShare", "copy failed for $uri", e)
                        val err = JSONObject()
                        err.put("kind", "error")
                        err.put("message", e.message ?: e.javaClass.simpleName)
                        synchronized(pendingShares) { pendingShares.add(err) }
                    }
                }
                if (!text.isNullOrBlank()) {
                    val o = JSONObject()
                    o.put("kind", "text")
                    o.put("text", text)
                    synchronized(pendingShares) { pendingShares.add(o) }
                }
            } catch (_: Exception) {
            }
        }.start()
    }

    // ---------- lifecycle: revoked-permission cleanup ----------

    override fun onResume(activity: AppCompatActivity) {
        super.onResume(activity)
        if (OverlayDiagnostics.overlayAttached && !Settings.canDrawOverlays(activity)) {
            OverlayDiagnostics.lastError =
                "Overlay permission revoked while session active (onResume check)"
            try {
                activity.stopService(Intent(activity, OverlayService::class.java))
            } catch (_: Exception) {
            }
        }
    }
}
