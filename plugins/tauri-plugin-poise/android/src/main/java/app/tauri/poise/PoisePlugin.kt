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

@InvokeArg
class StartOverlayArgs {
    var imagePath: String = ""
    var opacity: Double = 0.5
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
