package app.tauri.poise

import android.content.Context
import android.net.Uri
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.pose.Pose
import com.google.mlkit.vision.pose.PoseDetection
import com.google.mlkit.vision.pose.PoseLandmark
import com.google.mlkit.vision.pose.accurate.AccuratePoseDetectorOptions
import org.json.JSONObject
import kotlin.math.acos
import kotlin.math.hypot
import kotlin.math.PI

/**
 * On-device ML Kit Pose Detection helper (Accurate single-image mode).
 *
 * Extracts the 8 tracked joint angles (left/right shoulder, elbow, hip, knee),
 * ignoring any landmark triplet with likelihood < 0.6 and returning null if no
 * person or confident joints are detected.
 */
object PoseAngleExtractor {
    const val MIN_LIKELIHOOD = 0.6f

    fun extractAnglesFromFile(
        context: Context,
        filePath: String,
        onResult: (anglesJson: String?, error: String?) -> Unit,
    ) {
        val options = AccuratePoseDetectorOptions.Builder()
            .setDetectorMode(AccuratePoseDetectorOptions.SINGLE_IMAGE_MODE)
            .build()
        val detector = PoseDetection.getClient(options)

        try {
            val image = InputImage.fromFilePath(context, Uri.parse("file://$filePath"))
            detector.process(image)
                .addOnSuccessListener { pose ->
                    val json = extractEightAnglesJson(pose)
                    detector.close()
                    if (json == null) {
                        onResult(null, "No person detected in this reference photo.")
                    } else {
                        onResult(json, null)
                    }
                }
                .addOnFailureListener { e ->
                    detector.close()
                    onResult(null, e.message ?: "Pose detection failed.")
                }
        } catch (e: Exception) {
            detector.close()
            onResult(null, e.message ?: "Failed to load reference image.")
        }
    }

    internal fun extractEightAnglesJson(pose: Pose): String? {
        val obj = JSONObject()

        fun measure(key: String, aType: Int, bType: Int, cType: Int) {
            val a = pose.getPoseLandmark(aType) ?: return
            val b = pose.getPoseLandmark(bType) ?: return
            val c = pose.getPoseLandmark(cType) ?: return
            if (a.inFrameLikelihood < MIN_LIKELIHOOD ||
                b.inFrameLikelihood < MIN_LIKELIHOOD ||
                c.inFrameLikelihood < MIN_LIKELIHOOD
            ) {
                return
            }
            val angle = angleDegrees(
                a.position.x, a.position.y,
                b.position.x, b.position.y,
                c.position.x, c.position.y,
            )
            if (angle.isFinite() && angle in 0.0..180.0) {
                obj.put(key, Math.round(angle * 10.0) / 10.0)
            }
        }

        measure("leftShoulder", PoseLandmark.LEFT_ELBOW, PoseLandmark.LEFT_SHOULDER, PoseLandmark.LEFT_HIP)
        measure("rightShoulder", PoseLandmark.RIGHT_ELBOW, PoseLandmark.RIGHT_SHOULDER, PoseLandmark.RIGHT_HIP)
        measure("leftElbow", PoseLandmark.LEFT_SHOULDER, PoseLandmark.LEFT_ELBOW, PoseLandmark.LEFT_WRIST)
        measure("rightElbow", PoseLandmark.RIGHT_SHOULDER, PoseLandmark.RIGHT_ELBOW, PoseLandmark.RIGHT_WRIST)
        measure("leftHip", PoseLandmark.LEFT_SHOULDER, PoseLandmark.LEFT_HIP, PoseLandmark.LEFT_KNEE)
        measure("rightHip", PoseLandmark.RIGHT_SHOULDER, PoseLandmark.RIGHT_HIP, PoseLandmark.RIGHT_KNEE)
        measure("leftKnee", PoseLandmark.LEFT_HIP, PoseLandmark.LEFT_KNEE, PoseLandmark.LEFT_ANKLE)
        measure("rightKnee", PoseLandmark.RIGHT_HIP, PoseLandmark.RIGHT_KNEE, PoseLandmark.RIGHT_ANKLE)

        return if (obj.length() == 0) null else obj.toString()
    }

    internal fun angleDegrees(
        ax: Float,
        ay: Float,
        bx: Float,
        by: Float,
        cx: Float,
        cy: Float,
    ): Double {
        if (!ax.isFinite() || !ay.isFinite() ||
            !bx.isFinite() || !by.isFinite() ||
            !cx.isFinite() || !cy.isFinite()
        ) {
            return 0.0
        }
        val v1x = (ax - bx).toDouble()
        val v1y = (ay - by).toDouble()
        val v2x = (cx - bx).toDouble()
        val v2y = (cy - by).toDouble()
        val mag1 = hypot(v1x, v1y)
        val mag2 = hypot(v2x, v2y)
        if (!mag1.isFinite() || !mag2.isFinite() || mag1 < 1e-6 || mag2 < 1e-6) {
            return 0.0
        }
        val cosTheta = ((v1x * v2x + v1y * v2y) / (mag1 * mag2)).coerceIn(-1.0, 1.0)
        val deg = acos(cosTheta) * (180.0 / PI)
        return if (deg.isFinite()) deg else 0.0
    }
}
