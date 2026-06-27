package com.sebastroza.tesis

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.os.Build
import android.telephony.SmsManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterActivity() {
    private val wearableChannelName = "acv_test_app/wearable_motion"
    private val localSmsChannelName = "acv_test_app/local_sms"
    private val alertAudioChannelName = "acv_test_app/alert_audio"
    private var alarmFocusRequest: Any? = null
    private val alarmFocusChangeListener = AudioManager.OnAudioFocusChangeListener { }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        FaceLandmarkerChannel(this, flutterEngine)


        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, alertAudioChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "prepareAlarmAudio" -> {
                        prepareAlarmAudio()
                        result.success(null)
                    }
                    "abandonAlarmAudio" -> {
                        abandonAlarmAudio()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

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


    private fun prepareAlarmAudio() {
        val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        @Suppress("DEPRECATION")
        audioManager.isSpeakerphoneOn = true
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val attributes = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_ALARM)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
                .setAudioAttributes(attributes)
                .setOnAudioFocusChangeListener(alarmFocusChangeListener)
                .build()
            alarmFocusRequest = request
            audioManager.requestAudioFocus(request)
        } else {
            @Suppress("DEPRECATION")
            audioManager.requestAudioFocus(alarmFocusChangeListener, AudioManager.STREAM_ALARM, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
        }
    }

    private fun abandonAlarmAudio() {
        val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            (alarmFocusRequest as? AudioFocusRequest)?.let { audioManager.abandonAudioFocusRequest(it) }
            alarmFocusRequest = null
        } else {
            @Suppress("DEPRECATION")
            audioManager.abandonAudioFocus(alarmFocusChangeListener)
        }
    }

}
