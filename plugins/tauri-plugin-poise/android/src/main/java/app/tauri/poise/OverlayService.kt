package app.tauri.poise

import android.app.Notification
import android.app.AppOpsManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.res.ColorStateList
import android.content.pm.ServiceInfo
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.Outline
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.IBinder
import android.provider.Settings
import android.view.Gravity
import android.view.MotionEvent
import android.view.ScaleGestureDetector
import android.view.View
import android.view.ViewOutlineProvider
import android.view.WindowManager
import android.widget.Button
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.SeekBar
import android.widget.TextView
import androidx.core.app.NotificationCompat
import app.tauri.plugin.JSObject
import kotlin.math.abs
import kotlin.math.roundToInt

/**
 * Gate 0 diagnostics, readable from the plugin at any time via
 * `getLastDiagnostics()`. Single source of truth for what was actually
 * put on screen (window type/flags/dimensions/alpha are recorded from the
 * live `WindowManager.LayoutParams`, not from planned values).
 */
object OverlayDiagnostics {
    @Volatile var serviceRunning: Boolean = false
    @Volatile var overlayAttached: Boolean = false
    @Volatile var windowType: Int = 0
    @Volatile var windowFlags: Int = 0
    @Volatile var windowWidthPx: Int = 0
    @Volatile var windowHeightPx: Int = 0
    @Volatile var windowXpx: Int = 0
    @Volatile var windowYpx: Int = 0
    /** WindowManager.LayoutParams.alpha — system window alpha. Always 1.0 in Gate 0. */
    @Volatile var windowAlpha: Float = 1.0f
    /** ImageView.alpha — the user-facing opacity slider value (0..1). */
    @Volatile var imageAlpha: Float = 0.5f
    @Volatile var locked: Boolean = false
    @Volatile var hidden: Boolean = false
    @Volatile var imagePath: String? = null
    @Volatile var poseLabel: String? = null
    @Volatile var imageWidthPx: Int = 0
    @Volatile var imageHeightPx: Int = 0
    @Volatile var resolvedCameraComponent: String? = null
    @Volatile var lastError: String? = null
    @Volatile var lastEvent: String? = null

    fun toJSObject(extra: JSObject? = null): JSObject {
        val o = JSObject()
        o.put("serviceRunning", serviceRunning)
        o.put("overlayAttached", overlayAttached)
        o.put("windowType", windowType)
        o.put("windowTypeName", when (windowType) {
            2038 -> "TYPE_APPLICATION_OVERLAY"
            else -> windowType.toString()
        })
        o.put("windowFlags", windowFlags)
        o.put("windowFlagsHex", "0x" + windowFlags.toString(16))
        o.put(
            "windowFlagNames",
            listOf(
                "FLAG_NOT_FOCUSABLE" to (windowFlags and WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE != 0),
                "FLAG_NOT_TOUCH_MODAL" to (windowFlags and WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL != 0),
                "FLAG_NOT_TOUCHABLE" to (windowFlags and WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE != 0),
                "FLAG_LAYOUT_IN_SCREEN" to (windowFlags and WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN != 0),
            ).filter { it.second }.joinToString(",") { it.first }
        )
        o.put("windowWidthPx", windowWidthPx)
        o.put("windowHeightPx", windowHeightPx)
        o.put("windowXpx", windowXpx)
        o.put("windowYpx", windowYpx)
        o.put("windowAlpha", windowAlpha.toDouble())
        o.put("imageAlpha", imageAlpha.toDouble())
        o.put("locked", locked)
        o.put("hidden", hidden)
        o.put("imagePath", imagePath ?: "")
        o.put("poseLabel", poseLabel ?: "")
        o.put("imageWidthPx", imageWidthPx)
        o.put("imageHeightPx", imageHeightPx)
        o.put("resolvedCameraComponent", resolvedCameraComponent ?: "")
        o.put("lastError", lastError ?: "")
        o.put("lastEvent", lastEvent ?: "")
        extra?.let { e ->
            val keys = e.keys()
            while (keys.hasNext()) {
                val k = keys.next()
                o.put(k, e.get(k))
            }
        }
        return o
    }

    fun markDetached(error: String? = null) {
        overlayAttached = false
        serviceRunning = false
        if (error != null) lastError = error
    }
}

/**
 * Lifecycle-safe foreground service owning the bounded overlay window.
 *
 * Window contract (Gate 0, PRD §16.2):
 * - Type: `TYPE_APPLICATION_OVERLAY`
 * - Flags: `FLAG_NOT_FOCUSABLE | FLAG_NOT_TOUCH_MODAL | FLAG_LAYOUT_IN_SCREEN`
 *   (touchable inside its bounds; touches outside pass to the camera below.
 *   Never `FLAG_NOT_TOUCHABLE`, never full-screen `MATCH_PARENT`.)
 * - Size: reference image (aspect preserved) + compact control pill only,
 *   initially ~82% screen width, centred horizontally in the upper-middle
 *   preview-safe zone.
 * - `LayoutParams.alpha = 1.0` always; the opacity slider changes only
 *   `ImageView.alpha`.
 * - `foregroundServiceType="specialUse"` (manifest) + subtype property;
 *   started via `startForegroundService` while Poise is foregrounded, and
 *   `startForeground(id, notification, FOREGROUND_SERVICE_TYPE_SPECIAL_USE)`
 *   on API 34+.
 */
class OverlayService : Service() {
    companion object {
        const val ACTION_START = "app.tauri.poise.overlay.START"
        const val ACTION_STOP = "app.tauri.poise.overlay.STOP"
        const val EXTRA_IMAGE_PATH = "imagePath"
        const val EXTRA_OPACITY = "opacity"
        const val EXTRA_POSE_LABEL = "poseLabel"
        private const val CHANNEL_ID = "poise_overlay"
        private const val NOTIFICATION_ID = 4101
        const val DEFAULT_OPACITY = 0.5f
    }

    private var windowManager: WindowManager? = null
    private var rootView: LinearLayout? = null
    private var imageView: ImageView? = null
    private var imageFrame: FrameLayout? = null
    private var poseLabel: String = ""
    private var seekBar: SeekBar? = null
    private var opacityLabel: TextView? = null
    private var lockButton: Button? = null
    private var hideButton: Button? = null
    private var params: WindowManager.LayoutParams? = null
    private var bitmap: Bitmap? = null

    private var imgW = 0
    private var imgH = 0
    private var aspect = 1.0
    private var locked = false
    private var hidden = false
    private var opacity = DEFAULT_OPACITY
    private var cleanedUp = false
    private var appOpsWatcher: AppOpsManager.OnOpChangedListener? = null

    private fun dp(value: Int): Int = (value * resources.displayMetrics.density).roundToInt()
    private val rootPaddingPx: Int get() = dp(6) * 2
    private val controlsFullPx: Int get() = dp(98)   // gap (6) + pad (16) + seek row (36) + button row (40)
    private val controlsHiddenPx: Int get() = dp(56) // pad (16) + button row only

    private fun frameBorderFor(alpha: Float): GradientDrawable {
        val strokeAlpha = if (alpha <= 0.01f) 0 else (alpha.coerceIn(0.2f, 1f) * 0x55).roundToInt()
        val strokeColor = (strokeAlpha shl 24) or 0x00FFFFFF
        return roundedBg(0x00000000, 16, strokeColor)
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
        windowManager = getSystemService(WINDOW_SERVICE) as WindowManager
        startPermissionWatcher()
    }

    /**
     * The system does NOT remove an existing overlay window when the user
     * revokes SYSTEM_ALERT_WINDOW mid-session (verified on emulator:
     * window + service survived `appops set ignore`). Watch the op and
     * tear the session down immediately on revocation instead of waiting
     * for the next Poise resume (plugin onResume also checks).
     */
    private fun startPermissionWatcher() {
        try {
            val ops = getSystemService(AppOpsManager::class.java) ?: return
            val listener = object : AppOpsManager.OnOpChangedListener {
                override fun onOpChanged(op: String?, packageName: String?) {
                    if (op == AppOpsManager.OPSTR_SYSTEM_ALERT_WINDOW &&
                        !Settings.canDrawOverlays(this@OverlayService)
                    ) {
                        OverlayDiagnostics.markDetached(
                            "SYSTEM_ALERT_WINDOW revoked (AppOps watcher)"
                        )
                        cleanup()
                        stopSelf()
                    }
                }
            }
            ops.startWatchingMode(
                AppOpsManager.OPSTR_SYSTEM_ALERT_WINDOW,
                packageName,
                listener,
            )
            appOpsWatcher = listener
        } catch (_: Exception) {
            // Watcher is best-effort; onResume/onStartCommand checks remain.
        }
    }

    private fun stopPermissionWatcher() {
        val watcher = appOpsWatcher ?: return
        try {
            getSystemService(AppOpsManager::class.java)?.stopWatchingMode(watcher)
        } catch (_: Exception) {
        }
        appOpsWatcher = null
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        OverlayDiagnostics.lastEvent = "onStartCommand action=${intent?.action}"
        if (intent == null || intent.action == ACTION_STOP) {
            cleanup()
            stopSelf()
            return START_NOT_STICKY
        }
        val imagePath = intent.getStringExtra(EXTRA_IMAGE_PATH)
        opacity = intent.getFloatExtra(EXTRA_OPACITY, DEFAULT_OPACITY).coerceIn(0f, 1f)
        poseLabel = intent.getStringExtra(EXTRA_POSE_LABEL) ?: ""
        OverlayDiagnostics.poseLabel = poseLabel.takeIf { it.isNotBlank() }
        locked = false
        hidden = false
        cleanedUp = false

        // Must call startForeground promptly after startForegroundService (API 31+).
        try {
            startForegroundCompat()
        } catch (e: Exception) {
            OverlayDiagnostics.markDetached("startForeground failed: ${e.message}")
            stopSelf()
            return START_NOT_STICKY
        }
        OverlayDiagnostics.serviceRunning = true

        if (!Settings.canDrawOverlays(this)) {
            OverlayDiagnostics.markDetached("SYSTEM_ALERT_WINDOW revoked/not granted")
            cleanup()
            stopSelf()
            return START_NOT_STICKY
        }
        if (imagePath.isNullOrBlank()) {
            OverlayDiagnostics.markDetached("Missing imagePath extra")
            cleanup()
            stopSelf()
            return START_NOT_STICKY
        }

        // Replace any previous session's view/bitmap.
        removeViewQuietly()
        bitmap?.recycle(); bitmap = null

        val decoded = ImageUtils.decodeSampledFile(imagePath)
        if (decoded == null) {
            OverlayDiagnostics.markDetached("Could not decode image at $imagePath")
            cleanup()
            stopSelf()
            return START_NOT_STICKY
        }
        bitmap = decoded
        aspect = decoded.width.toDouble() / decoded.height.toDouble().coerceAtLeast(1.0)
        OverlayDiagnostics.imagePath = imagePath
        OverlayDiagnostics.imageWidthPx = decoded.width
        OverlayDiagnostics.imageHeightPx = decoded.height
        OverlayDiagnostics.lastError = null

        try {
            buildAndShow(decoded)
        } catch (e: Exception) {
            OverlayDiagnostics.markDetached("addView failed: ${e.javaClass.simpleName}: ${e.message}")
            cleanup()
            stopSelf()
            return START_NOT_STICKY
        }
        OverlayDiagnostics.lastEvent = "overlay shown"
        // START_NOT_STICKY: never resurrect an orphaned overlay after process death.
        return START_NOT_STICKY
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        val p = params ?: return
        val root = rootView ?: return
        val wm = windowManager ?: return
        if (!Settings.canDrawOverlays(this)) {
            OverlayDiagnostics.markDetached("Overlay permission revoked (configuration change)")
            cleanup()
            stopSelf()
            return
        }
        // Re-centre/clamp into the new bounds; shrink if the window no longer fits.
        val metrics = resources.displayMetrics
        val maxW = (metrics.widthPixels * 0.92).toInt()
        val windowW = p.width
        if (windowW > maxW && windowW > 0) {
            val scaledW = maxW
            val scaledH = (scaledW - rootPaddingPx) / aspect.coerceAtLeast(0.05)
            applyImageSize(scaledW - rootPaddingPx, scaledH.toInt(), updateWindowNow = false)
        }
        p.x = ((metrics.widthPixels - p.width) / 2).coerceIn(0, maxOf(0, metrics.widthPixels - p.width))
        p.y = (metrics.heightPixels * 0.20).toInt().coerceIn(0, maxOf(0, metrics.heightPixels - p.height))
        try {
            wm.updateViewLayout(root, p)
        } catch (_: Exception) {
        }
        syncDiagnostics()
        OverlayDiagnostics.lastEvent = "configurationChanged re-centred"
    }

    override fun onDestroy() {
        cleanup()
        super.onDestroy()
    }

    // ---------- foreground service ----------

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Poise overlay",
                NotificationManager.IMPORTANCE_LOW,
            ).apply { description = "Keeps the pose reference overlay visible over the native camera" }
            (getSystemService(NOTIFICATION_SERVICE) as NotificationManager).createNotificationChannel(channel)
        }
    }

    private fun startForegroundCompat() {
        val notification: Notification = NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("Poise reference overlay")
            .setContentText("Reference image shown over the native camera")
            .setSmallIcon(android.R.drawable.ic_menu_camera)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .build()
        if (Build.VERSION.SDK_INT >= 34) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE,
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    // ---------- view construction ----------

    private fun roundedBg(argb: Int, radiusDp: Int, strokeArgb: Int? = null): GradientDrawable =
        GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            cornerRadius = dp(radiusDp).toFloat()
            setColor(argb)
            if (strokeArgb != null) setStroke(dp(1), strokeArgb)
        }

    /** Poise pill surface: #28282D fill, 12% white hairline, full-round. */
    private fun pillBg(): GradientDrawable = roundedBg(0xFF28282D.toInt(), 999, 0x1FFFFFFF)

    private fun makeButton(label: String): Button = Button(this).apply {
        text = label
        textSize = 11f
        typeface = Typeface.DEFAULT_BOLD
        isAllCaps = false
        setTextColor(0xFFFFFFFF.toInt())
        background = pillBg()
        minHeight = dp(38)
        minWidth = 0
        setPadding(dp(4), 0, dp(4), 0)
        contentDescription = label
        isFocusable = false
    }

    private fun initialImageSize(): Pair<Int, Int> {
        val metrics = resources.displayMetrics
        var w = (metrics.widthPixels * 0.82).toInt().coerceAtLeast(dp(200))
        var h = (w / aspect.coerceAtLeast(0.05)).toInt()
        // Phase 3 height fix: cap the TOTAL initial window (image + pill)
        // to ~52% of screen height (45–55% band) centred in the upper-middle
        // preview-safe zone, so on the S23 the camera's bottom controls
        // (zoom pills, mode strip, shutter) start completely outside the
        // overlay bounds. Pinch can still grow it afterwards by user choice.
        val maxWindowH = (metrics.heightPixels * 0.52).toInt()
        val maxH = (maxWindowH - controlsFullPx - rootPaddingPx).coerceAtLeast(dp(160))
        if (h > maxH) {
            h = maxH
            w = (h * aspect).toInt()
        }
        return w to h
    }

    private fun buildAndShow(decoded: Bitmap) {
        val initial = initialImageSize()
        imgW = initial.first
        imgH = initial.second

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            // Fully transparent root so lowering opacity reveals the live
            // camera feed with NO gray/black backdrop behind the pose photo.
            setBackgroundColor(0x00000000)
            val pad = dp(6)
            setPadding(pad, pad, pad, pad)
        }

        val image = ImageView(this).apply {
            setImageBitmap(decoded)
            scaleType = ImageView.ScaleType.FIT_CENTER
            adjustViewBounds = false
            alpha = opacity
            contentDescription = "Pose reference image. Drag to move, pinch to resize."
            layoutParams = FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.MATCH_PARENT
            )
            if (Build.VERSION.SDK_INT >= 30) {
                clipToOutline = true
                outlineProvider = object : ViewOutlineProvider() {
                    override fun getOutline(v: View, outline: Outline) {
                        outline.setRoundRect(0, 0, v.width, v.height, dp(16).toFloat())
                    }
                }
            }
        }
        val imageFrame = FrameLayout(this).apply {
            layoutParams = LinearLayout.LayoutParams(imgW, imgH)
            // Transparent frame interior — only a subtle hairline border marks
            // the drag/pinch bounds so the subject behind is 100% clear.
            background = frameBorderFor(opacity)
        }
        imageFrame.addView(image)
        var badgeView: TextView? = null
        if (poseLabel.isNotBlank()) {
            val badge = TextView(this).apply {
                text = poseLabel
                textSize = 11f
                typeface = Typeface.DEFAULT_BOLD
                setTextColor(0xFFFFFFFF.toInt())
                background = roundedBg(0x8C08080A.toInt(), 999)
                setPadding(dp(12), dp(6), dp(12), dp(6))
                isClickable = false
                isFocusable = false
                importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
                layoutParams = FrameLayout.LayoutParams(
                    FrameLayout.LayoutParams.WRAP_CONTENT, FrameLayout.LayoutParams.WRAP_CONTENT,
                    Gravity.TOP or Gravity.START,
                ).apply { setMargins(dp(10), dp(10), 0, 0) }
            }
            imageFrame.addView(badge)
            badgeView = badge
        }
        root.addView(imageFrame)
        imageView = image
        this.imageFrame = imageFrame

        // --- floating dark control pill container (separate from photo) ---
        val controlsPanel = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            background = roundedBg(0xE0121214.toInt(), 20, 0x26FFFFFF)
            setPadding(dp(10), dp(8), dp(10), dp(8))
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply {
                topMargin = dp(6)
            }
        }

        // --- opacity row ---
        val seekRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, dp(36)
            )
        }
        val label = TextView(this).apply {
            text = "Opacity"
            textSize = 12f
            setTextColor(0xFFFFFFFF.toInt())
            contentDescription = "Opacity"
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { marginEnd = dp(8) }
        }
        val pct = TextView(this).apply {
            text = "${(opacity * 100).roundToInt()}%"
            textSize = 11f
            typeface = Typeface.DEFAULT_BOLD
            setTextColor(0xFFFFFFFF.toInt())
            gravity = Gravity.CENTER
            background = pillBg()
            setPadding(dp(10), dp(4), dp(10), dp(4))
            minWidth = dp(44)
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { marginStart = dp(8) }
        }
        val seek = SeekBar(this).apply {
            max = 100
            progress = (opacity * 100).roundToInt()
            // Poise slider: purple fill/thumb on dark track (matches app slider)
            progressTintList = ColorStateList.valueOf(0xFF8B3DDE.toInt())
            thumbTintList = ColorStateList.valueOf(0xFF8B3DDE.toInt())
            progressBackgroundTintList = ColorStateList.valueOf(0xFF3A3A3E.toInt())
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            contentDescription = "Reference image opacity"
            setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
                override fun onProgressChanged(s: SeekBar?, progress: Int, fromUser: Boolean) {
                    opacity = progress / 100f
                    imageView?.alpha = opacity
                    imageFrame.background = frameBorderFor(opacity)
                    pct.text = "$progress%"
                    syncDiagnostics()
                }
                override fun onStartTrackingTouch(s: SeekBar?) {}
                override fun onStopTrackingTouch(s: SeekBar?) {}
            })
        }
        seekRow.addView(label)
        seekRow.addView(seek)
        seekRow.addView(pct)
        controlsPanel.addView(seekRow)
        seekBar = seek
        opacityLabel = pct

        // --- control pill row ---
        val btnRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, dp(40)
            )
        }
        val lockBtn = makeButton("Lock")
        val hideBtn = makeButton("Hide")
        val resetBtn = makeButton("Reset")
        val closeBtn = makeButton("Close")
        closeBtn.background = roundedBg(0xFFE63E0B.toInt(), 999)
        listOf(lockBtn, hideBtn, resetBtn, closeBtn).forEachIndexed { index, b ->
            b.layoutParams = LinearLayout.LayoutParams(
                0, LinearLayout.LayoutParams.MATCH_PARENT, 1f
            ).apply {
                if (index > 0) marginStart = dp(3)
                if (index < 3) marginEnd = dp(3)
            }
            btnRow.addView(b)
        }
        lockButton = lockBtn
        hideButton = hideBtn
        controlsPanel.addView(btnRow)
        root.addView(controlsPanel)

        lockBtn.setOnClickListener {
            locked = !locked
            lockBtn.text = if (locked) "Unlock" else "Lock"
            lockBtn.background = if (locked) roundedBg(0xFF7B32C8.toInt(), 999) else pillBg()
            lockBtn.contentDescription = lockBtn.text
            syncDiagnostics()
            OverlayDiagnostics.lastEvent = if (locked) "locked" else "unlocked"
        }
        hideBtn.setOnClickListener {
            hidden = !hidden
            (controlsPanel.layoutParams as? LinearLayout.LayoutParams)?.let { lp ->
                lp.topMargin = if (hidden) 0 else dp(6)
                controlsPanel.layoutParams = lp
            }
            applyHiddenState(seekRow)
            hideBtn.text = if (hidden) "Show" else "Hide"
            hideBtn.contentDescription = hideBtn.text
            syncDiagnostics()
            OverlayDiagnostics.lastEvent = if (hidden) "hidden" else "shown"
        }
        resetBtn.setOnClickListener { resetSession(seekRow) }
        closeBtn.setOnClickListener {
            OverlayDiagnostics.lastEvent = "closed from overlay pill"
            cleanup()
            stopSelf()
        }

        attachGestures(*listOfNotNull<View>(imageFrame, image, badgeView).toTypedArray())

        val metrics = resources.displayMetrics
        val windowW = imgW + rootPaddingPx
        val windowH = imgH + rootPaddingPx + controlsFullPx
        val lp = WindowManager.LayoutParams(
            windowW,
            windowH,
            if (Build.VERSION.SDK_INT >= 26)
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            else
                @Suppress("DEPRECATION") WindowManager.LayoutParams.TYPE_PHONE,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = ((metrics.widthPixels - windowW) / 2).coerceAtLeast(0)
            y = (metrics.heightPixels * 0.20).toInt()
            alpha = 1.0f // Window alpha: stays 1.0; slider drives ImageView.alpha only.
        }
        params = lp
        rootView = root
        val wm = windowManager ?: throw IllegalStateException("WindowManager unavailable")
        wm.addView(root, lp)
        OverlayDiagnostics.overlayAttached = true
        syncDiagnostics()
    }

    private fun applyHiddenState(seekRow: View) {
        imageView?.visibility = if (hidden) View.GONE else View.VISIBLE
        imageFrame?.visibility = if (hidden) View.GONE else View.VISIBLE
        seekRow.visibility = if (hidden) View.GONE else View.VISIBLE
        val p = params ?: return
        p.height = (if (hidden) 0 else imgH) + rootPaddingPx + (if (hidden) controlsHiddenPx else controlsFullPx)
        clampPosition(p)
        try {
            windowManager?.updateViewLayout(rootView, p)
        } catch (_: Exception) {
        }
    }

    private fun resetSession(seekRow: View) {
        locked = false
        lockButton?.text = "Lock"
        lockButton?.background = pillBg()
        opacity = DEFAULT_OPACITY
        imageView?.alpha = opacity
        imageFrame?.background = frameBorderFor(opacity)
        seekBar?.progress = (opacity * 100).roundToInt()
        val initial = initialImageSize()
        if (hidden) {
            hidden = false
            hideButton?.text = "Hide"
            (seekBar?.parent?.parent as? LinearLayout)?.let { panel ->
                (panel.layoutParams as? LinearLayout.LayoutParams)?.let { lp ->
                    lp.topMargin = dp(6)
                    panel.layoutParams = lp
                }
            }
            imageView?.visibility = View.VISIBLE
            imageFrame?.visibility = View.VISIBLE
            seekRow.visibility = View.VISIBLE
        }
        applyImageSize(initial.first, initial.second, updateWindowNow = false)
        val p = params ?: return
        val metrics = resources.displayMetrics
        p.width = imgW + rootPaddingPx
        p.height = imgH + rootPaddingPx + controlsFullPx
        p.x = ((metrics.widthPixels - p.width) / 2).coerceAtLeast(0)
        p.y = (metrics.heightPixels * 0.20).toInt()
        clampPosition(p)
        try {
            windowManager?.updateViewLayout(rootView, p)
        } catch (_: Exception) {
        }
        syncDiagnostics()
        OverlayDiagnostics.lastEvent = "reset"
    }

    private fun applyImageSize(newW: Int, newH: Int, updateWindowNow: Boolean = true) {
        imgW = newW.coerceAtLeast(dp(80))
        imgH = newH.coerceAtLeast(dp(80))
        imageFrame?.layoutParams = LinearLayout.LayoutParams(imgW, imgH)
        val p = params ?: return
        p.width = imgW + rootPaddingPx
        p.height = (if (hidden) 0 else imgH) + rootPaddingPx + (if (hidden) controlsHiddenPx else controlsFullPx)
        clampPosition(p)
        if (updateWindowNow) {
            try {
                windowManager?.updateViewLayout(rootView, p)
            } catch (_: Exception) {
            }
        }
        syncDiagnostics()
    }

    private fun clampPosition(p: WindowManager.LayoutParams) {
        val metrics = resources.displayMetrics
        val keepVisible = dp(48)
        p.x = p.x.coerceIn(-p.width + keepVisible, maxOf(0, metrics.widthPixels - keepVisible))
        p.y = p.y.coerceIn(0, maxOf(0, metrics.heightPixels - dp(48)))
    }

    private fun attachGestures(vararg targets: View) {
        val scaleDetector = ScaleGestureDetector(this, object : ScaleGestureDetector.SimpleOnScaleGestureListener() {
            override fun onScale(detector: ScaleGestureDetector): Boolean {
                if (locked || hidden) return true
                val factor = detector.scaleFactor
                if (factor.isNaN() || abs(factor - 1f) < 0.001f) return true
                val metrics = resources.displayMetrics
                val minW = dp(120)
                val maxW = (metrics.widthPixels * 0.92).toInt()
                val newW = (imgW * factor).roundToInt().coerceIn(minW, maxW)
                var newH = (newW / aspect.coerceAtLeast(0.05)).toInt()
                val maxH = (metrics.heightPixels * 0.75).toInt()
                if (newH > maxH) {
                    newH = maxH
                    val adjustedW = (newH * aspect).toInt().coerceIn(minW, maxW)
                    applyImageSize(adjustedW, newH)
                } else {
                    applyImageSize(newW, newH)
                }
                return true
            }
        })

        var downRawX = 0f
        var downRawY = 0f
        var startX = 0
        var startY = 0

        val touchListener = View.OnTouchListener { view, event ->
            view.parent?.requestDisallowInterceptTouchEvent(true)
            scaleDetector.onTouchEvent(event)
            val p = params
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    if (!locked && p != null) {
                        downRawX = event.rawX; downRawY = event.rawY
                        startX = p.x; startY = p.y
                    }
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    if (!locked && !hidden && p != null && event.pointerCount == 1) {
                        p.x = startX + (event.rawX - downRawX).toInt()
                        p.y = startY + (event.rawY - downRawY).toInt()
                        clampPosition(p)
                        try {
                            windowManager?.updateViewLayout(rootView, p)
                        } catch (_: Exception) {
                        }
                        syncDiagnostics()
                    }
                    true
                }
                MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> true
                else -> true
            }
        }
        targets.forEach { it.setOnTouchListener(touchListener) }
    }

    private fun syncDiagnostics() {
        val p = params
        if (p != null) {
            OverlayDiagnostics.windowType = p.type
            OverlayDiagnostics.windowFlags = p.flags
            OverlayDiagnostics.windowWidthPx = p.width
            OverlayDiagnostics.windowHeightPx = p.height
            OverlayDiagnostics.windowXpx = p.x
            OverlayDiagnostics.windowYpx = p.y
            OverlayDiagnostics.windowAlpha = p.alpha
        }
        OverlayDiagnostics.imageAlpha = imageView?.alpha ?: opacity
        OverlayDiagnostics.locked = locked
        OverlayDiagnostics.hidden = hidden
        OverlayDiagnostics.overlayAttached = rootView != null
    }

    private fun removeViewQuietly() {
        val root = rootView ?: return
        try {
            windowManager?.removeView(root)
        } catch (_: Exception) {
        } finally {
            rootView = null
            params = null
            OverlayDiagnostics.overlayAttached = false
        }
    }

    private fun cleanup() {
        if (cleanedUp && rootView == null && bitmap == null) {
            OverlayDiagnostics.markDetached()
            return
        }
        cleanedUp = true
        stopPermissionWatcher()
        removeViewQuietly()
        bitmap?.recycle()
        bitmap = null
        if (Build.VERSION.SDK_INT >= 24) {
            try {
                stopForeground(STOP_FOREGROUND_REMOVE)
            } catch (_: Exception) {
            }
        }
        OverlayDiagnostics.markDetached()
    }
}
