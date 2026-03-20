package com.example.acv_test_app

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import kotlin.math.abs

class MainActivity: FlutterActivity() {
    private val wearableChannelName = "acv_test_app/wearable_motion"
    private val onnxChannelName = "acv_test_app/onnx"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, wearableChannelName)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    events?.success(
                        listOf(
                            mapOf("timestampMs" to 0, "magnitude" to 8.1),
                            mapOf("timestampMs" to 1000, "magnitude" to 8.2),
                            mapOf("timestampMs" to 2000, "magnitude" to 8.0)
                        )
                    )
                }

                override fun onCancel(arguments: Any?) = Unit
            })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, onnxChannelName)
            .setMethodCallHandler { call, result ->
                if (call.method != "runInference") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }

                val input = call.argument<List<Double>>("input")
                if (input.isNullOrEmpty()) {
                    result.success(listOf(1.0, 0.0))
                    return@setMethodCallHandler
                }

                var leftEnergy = 0.0
                var rightEnergy = 0.0
                var index = 0
                while (index < input.size) {
                    leftEnergy += abs(input[index])
                    if (index + 3 < input.size) {
                        rightEnergy += abs(input[index + 3])
                    }
                    index += 6
                }

                val asymmetry = (abs(leftEnergy - rightEnergy) / (leftEnergy + rightEnergy + 1.0))
                    .coerceIn(0.0, 1.0)
                result.success(listOf(1.0 - asymmetry, asymmetry))
            }
    }
}
