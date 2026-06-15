package com.example.acv_test_app

import android.telephony.SmsManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterActivity() {
    private val wearableChannelName = "acv_test_app/wearable_motion"
    private val localSmsChannelName = "acv_test_app/local_sms"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        FaceLandmarkerChannel(this, flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, localSmsChannelName)
            .setMethodCallHandler { call, result ->
                if (call.method != "sendSms") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }

                val phoneNumber = call.argument<String>("phoneNumber")
                val message = call.argument<String>("message")
                if (phoneNumber.isNullOrBlank() || message.isNullOrBlank()) {
                    result.error("INVALID_ARGUMENTS", "Phone number and message are required.", null)
                    return@setMethodCallHandler
                }

                try {
                    val smsManager = SmsManager.getDefault()
                    val parts = smsManager.divideMessage(message)
                    smsManager.sendMultipartTextMessage(phoneNumber, null, parts, null, null)
                    result.success(null)
                } catch (exception: Exception) {
                    result.error("SMS_SEND_FAILED", exception.message, null)
                }
            }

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
    }
}
