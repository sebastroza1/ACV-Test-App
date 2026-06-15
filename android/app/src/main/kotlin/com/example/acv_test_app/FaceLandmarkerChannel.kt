package com.example.acv_test_app

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.ImageFormat
import android.graphics.Matrix
import android.graphics.Rect
import android.graphics.YuvImage
import com.google.mediapipe.framework.image.BitmapImageBuilder
import com.google.mediapipe.tasks.core.BaseOptions
import com.google.mediapipe.tasks.vision.core.RunningMode
import com.google.mediapipe.tasks.vision.facelandmarker.FaceLandmarker
import com.google.mediapipe.tasks.vision.facelandmarker.FaceLandmarkerResult
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

class FaceLandmarkerChannel(
    private val context: Context,
    flutterEngine: FlutterEngine,
) : MethodChannel.MethodCallHandler {
    companion object {
        private const val CHANNEL = "acv_test_app/face_landmarker"
    }

    private val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
    private var landmarker: FaceLandmarker? = null
    private var lastTimestampMs = 0L

    init {
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "initialize" -> initialize(result)
            "detect" -> detect(call, result)
            "dispose" -> {
                landmarker?.close()
                landmarker = null
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun initialize(result: MethodChannel.Result) {
        try {
            if (landmarker == null) {
                val baseOptions = BaseOptions.builder()
                    .setModelAssetPath(
                        FlutterInjector.instance()
                            .flutterLoader()
                            .getLookupKeyForAsset("models_mobile/face_landmarker.task")
                    )
                    .build()
                val options = FaceLandmarker.FaceLandmarkerOptions.builder()
                    .setBaseOptions(baseOptions)
                    .setRunningMode(RunningMode.VIDEO)
                    .setNumFaces(1)
                    .setMinFaceDetectionConfidence(0.60f)
                    .setMinFacePresenceConfidence(0.60f)
                    .setMinTrackingConfidence(0.60f)
                    .setOutputFaceBlendshapes(false)
                    .setOutputFacialTransformationMatrixes(false)
                    .build()
                landmarker = FaceLandmarker.createFromOptions(context, options)
            }
            result.success(null)
        } catch (exception: Exception) {
            result.error("FACE_LANDMARKER_INIT", exception.message, null)
        }
    }

    private fun detect(call: MethodCall, result: MethodChannel.Result) {
        val detector = landmarker
        if (detector == null) {
            result.error("FACE_LANDMARKER_NOT_READY", "Face Landmarker is not initialized.", null)
            return
        }

        try {
            val bytes = call.argument<ByteArray>("bytes")
                ?: error("Missing NV21 bytes")
            val width = call.argument<Int>("width") ?: error("Missing width")
            val height = call.argument<Int>("height") ?: error("Missing height")
            val rotation = call.argument<Int>("rotation") ?: 0
            val mirrored = call.argument<Boolean>("mirrored") ?: false
            val timestamp = (call.argument<Number>("timestampMs")?.toLong() ?: 0L)
                .coerceAtLeast(lastTimestampMs + 1L)
            lastTimestampMs = timestamp

            val bitmap = nv21ToBitmap(bytes, width, height, rotation, mirrored)
            val mpImage = BitmapImageBuilder(bitmap).build()
            val detection = detector.detectForVideo(mpImage, timestamp)
            bitmap.recycle()
            result.success(serialize(detection))
        } catch (exception: Exception) {
            result.error("FACE_LANDMARKER_DETECT", exception.message, null)
        }
    }

    private fun nv21ToBitmap(
        bytes: ByteArray,
        width: Int,
        height: Int,
        rotation: Int,
        mirrored: Boolean,
    ): Bitmap {
        val expectedSize = width * height * 3 / 2
        require(bytes.size >= expectedSize) {
            "Invalid NV21 frame size: ${bytes.size}, expected at least $expectedSize"
        }
        val yuv = YuvImage(bytes, ImageFormat.NV21, width, height, null)
        val jpeg = ByteArrayOutputStream()
        check(yuv.compressToJpeg(Rect(0, 0, width, height), 92, jpeg)) {
            "Could not convert camera frame"
        }
        val decoded = BitmapFactory.decodeByteArray(jpeg.toByteArray(), 0, jpeg.size())
            ?: error("Could not decode camera frame")
        val matrix = Matrix().apply {
            postRotate(rotation.toFloat())
            if (mirrored) {
                postScale(-1f, 1f)
            }
        }
        val transformed = Bitmap.createBitmap(decoded, 0, 0, decoded.width, decoded.height, matrix, true)
        if (transformed !== decoded) decoded.recycle()
        return transformed
    }

    private fun serialize(detection: FaceLandmarkerResult): Map<String, Any> {
        val face = detection.faceLandmarks().firstOrNull()
            ?: return mapOf("detected" to false, "landmarks" to emptyList<List<Double>>())
        return mapOf(
            "detected" to true,
            "landmarks" to face.map { landmark ->
                listOf(landmark.x().toDouble(), landmark.y().toDouble(), landmark.z().toDouble())
            },
        )
    }
}
