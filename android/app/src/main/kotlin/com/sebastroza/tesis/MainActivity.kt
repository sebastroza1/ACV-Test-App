package com.sebastroza.tesis

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioDeviceInfo
import android.media.AudioFocusRequest
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.os.Build
import android.telephony.SmsManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import kotlin.math.PI
import kotlin.math.min
import kotlin.math.sin

class MainActivity: FlutterActivity() {
    private val wearableChannelName = "acv_test_app/wearable_motion"
    private val localSmsChannelName = "acv_test_app/local_sms"
    private val alertAudioChannelName = "acv_test_app/alert_audio"
    private var alarmFocusRequest: Any? = null
    private val alarmFocusChangeListener = AudioManager.OnAudioFocusChangeListener { }
    private var nativeAlarmTrack: AudioTrack? = null
    private var previousAlarmVolume: Int? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        FaceLandmarkerChannel(this, flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, alertAudioChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "startNativeAlarm" -> {
                        val volume = (call.argument<Double>("volume") ?: 0.12).toFloat().coerceIn(0f, 1f)
                        try {
                            startNativeAlarm(volume)
                            result.success(null)
                        } catch (exception: Exception) {
                            stopNativeAlarm()
                            result.error("NATIVE_ALARM_START_FAILED", exception.message, null)
                        }
                    }
                    "setNativeAlarmVolume" -> {
                        val volume = (call.argument<Double>("volume") ?: 1.0).toFloat().coerceIn(0f, 1f)
                        setNativeAlarmVolume(volume)
                        result.success(null)
                    }
                    "stopNativeAlarm" -> {
                        stopNativeAlarm()
                        result.success(null)
                    }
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

    private fun startNativeAlarm(volume: Float) {
        stopNativeAlarm(restoreVolume = false)
        prepareAlarmAudio()
        nativeAlarmTrack = buildAlarmTrack().also { track ->
            // Android normally routes audio to one selected output. We prefer the
            // built-in speaker as a best effort, but simultaneous speaker + wired
            // headset/Bluetooth output is device/OS dependent and may be blocked.
            preferSpeakerIfAvailable(track)
            track.setVolume(volume)
            track.play()
        }
    }

    private fun setNativeAlarmVolume(volume: Float) {
        nativeAlarmTrack?.setVolume(volume)
    }

    private fun stopNativeAlarm(restoreVolume: Boolean = true) {
        nativeAlarmTrack?.let { track ->
            try {
                track.stop()
            } catch (_: IllegalStateException) {
                // Already stopped or not fully initialized.
            }
            track.release()
        }
        nativeAlarmTrack = null
        if (restoreVolume) abandonAlarmAudio()
    }

    private fun buildAlarmTrack(): AudioTrack {
        val sampleRate = 44100
        val samples = buildAlarmPcm(sampleRate)
        val minBufferSize = AudioTrack.getMinBufferSize(
            sampleRate,
            AudioFormat.CHANNEL_OUT_MONO,
            AudioFormat.ENCODING_PCM_16BIT
        )
        val bufferSize = maxOf(samples.size * 2, minBufferSize)
        val attributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        val format = AudioFormat.Builder()
            .setSampleRate(sampleRate)
            .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
            .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
            .build()
        val track = AudioTrack.Builder()
            .setAudioAttributes(attributes)
            .setAudioFormat(format)
            .setBufferSizeInBytes(bufferSize)
            .setTransferMode(AudioTrack.MODE_STATIC)
            .build()
        track.write(samples, 0, samples.size)
        track.setLoopPoints(0, samples.size, -1)
        return track
    }

    private fun buildAlarmPcm(sampleRate: Int): ShortArray {
        val durationMs = 700
        val totalSamples = (sampleRate * (durationMs / 1000.0)).toInt()
        return ShortArray(totalSamples) { index ->
            val t = index / sampleRate.toDouble()
            val frequency = if (index < totalSamples / 2) 660.0 else 880.0
            val attack = (index / (sampleRate * 0.06)).coerceIn(0.0, 1.0)
            val release = ((totalSamples - index) / (sampleRate * 0.08)).coerceIn(0.0, 1.0)
            val envelope = min(attack, release)
            val sample = sin(2 * PI * frequency * t) * envelope * 0.45
            (sample * Short.MAX_VALUE).toInt().toShort()
        }
    }

    private fun preferSpeakerIfAvailable(track: AudioTrack) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return
        val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        val outputs = audioManager.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
        val speaker = outputs.firstOrNull { it.type == AudioDeviceInfo.TYPE_BUILTIN_SPEAKER }
        speaker?.let { track.setPreferredDevice(it) }
    }

    private fun prepareAlarmAudio() {
        val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        if (previousAlarmVolume == null) {
            previousAlarmVolume = audioManager.getStreamVolume(AudioManager.STREAM_ALARM)
        }
        val maxAlarmVolume = audioManager.getStreamMaxVolume(AudioManager.STREAM_ALARM)
        audioManager.setStreamVolume(AudioManager.STREAM_ALARM, maxAlarmVolume, 0)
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
        previousAlarmVolume?.let { previous ->
            audioManager.setStreamVolume(AudioManager.STREAM_ALARM, previous, 0)
        }
        previousAlarmVolume = null
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            (alarmFocusRequest as? AudioFocusRequest)?.let { audioManager.abandonAudioFocusRequest(it) }
            alarmFocusRequest = null
        } else {
            @Suppress("DEPRECATION")
            audioManager.abandonAudioFocus(alarmFocusChangeListener)
        }
    }

    override fun onDestroy() {
        stopNativeAlarm()
        super.onDestroy()
    }
}
