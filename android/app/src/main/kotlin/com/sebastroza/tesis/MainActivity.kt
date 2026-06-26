package com.sebastroza.tesis

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioDeviceInfo
import android.media.AudioFocusRequest
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.media.ToneGenerator
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.speech.tts.TextToSpeech
import android.telephony.SmsManager
import android.util.Log
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.util.Locale
import kotlin.math.PI
import kotlin.math.sin

class MainActivity: FlutterActivity() {
    private val wearableChannelName = "acv_test_app/wearable_motion"
    private val localSmsChannelName = "acv_test_app/local_sms"
    private val emergencyAlarmChannelName = "acv_test_app/emergency_alarm"
    private val emergencyAlarmTag = "ACV_EmergencyAlarm"
    private val mainHandler = Handler(Looper.getMainLooper())
    private var audioFocusRequest: AudioFocusRequest? = null
    private var emergencyAudioTrack: AudioTrack? = null
    private var emergencyTts: TextToSpeech? = null
    private var fallbackToneGenerator: ToneGenerator? = null
    private var emergencyActive = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        FaceLandmarkerChannel(this, flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, emergencyAlarmChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "startEmergencyMode" -> { startEmergencyMode(); result.success(null) }
                    "keepEmergencyModeAlive" -> { keepEmergencyRoutingAlive(); result.success(null) }
                    "stopEmergencyMode" -> { stopEmergencyMode(); result.success(null) }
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

    private fun startEmergencyMode() {
        Log.d(emergencyAlarmTag, "startEmergencyMode")
        emergencyActive = true
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON)
        }
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)

        val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        audioManager.setStreamVolume(AudioManager.STREAM_ALARM, audioManager.getStreamMaxVolume(AudioManager.STREAM_ALARM), 0)
        requestAlarmAudioFocus(audioManager)
        forceBuiltInSpeaker(audioManager)
        startStrongVibration()
        startNativeAlarmTone(audioManager)
        startNativeSpokenInstructions()
    }

    private fun keepEmergencyRoutingAlive() {
        Log.d(emergencyAlarmTag, "keepEmergencyRoutingAlive active=$emergencyActive")
        if (!emergencyActive) return
        val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        audioManager.setStreamVolume(AudioManager.STREAM_ALARM, audioManager.getStreamMaxVolume(AudioManager.STREAM_ALARM), 0)
        forceBuiltInSpeaker(audioManager)
        emergencyAudioTrack?.preferredDevice = builtInSpeaker(audioManager)
    }

    private fun stopEmergencyMode() {
        Log.d(emergencyAlarmTag, "stopEmergencyMode")
        emergencyActive = false
        mainHandler.removeCallbacksAndMessages(null)
        emergencyAudioTrack?.pause()
        emergencyAudioTrack?.flush()
        emergencyAudioTrack?.release()
        emergencyAudioTrack = null
        emergencyTts?.stop()
        emergencyTts?.shutdown()
        emergencyTts = null
        fallbackToneGenerator?.release()
        fallbackToneGenerator = null

        val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            audioManager.clearCommunicationDevice()
        }
        @Suppress("DEPRECATION")
        audioManager.isSpeakerphoneOn = false
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            audioFocusRequest?.let { audioManager.abandonAudioFocusRequest(it) }
        }
        audioFocusRequest = null
        (getSystemService(Context.VIBRATOR_SERVICE) as Vibrator).cancel()
        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
    }

    private fun requestAlarmAudioFocus(audioManager: AudioManager) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val attributes = emergencyAudioAttributes()
            audioFocusRequest = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                .setAudioAttributes(attributes)
                .setOnAudioFocusChangeListener { }
                .setWillPauseWhenDucked(false)
                .build()
            audioManager.requestAudioFocus(audioFocusRequest!!)
        } else {
            @Suppress("DEPRECATION")
            audioManager.requestAudioFocus(null, AudioManager.STREAM_ALARM, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
        }
    }

    private fun forceBuiltInSpeaker(audioManager: AudioManager) {
        // Android can strongly prefer the built-in speaker, but OEM/car/Bluetooth policies may still override
        // routing in edge cases. The app therefore keeps max alarm volume, visible emergency instructions,
        // strong vibration, and repeated speaker re-selection active instead of depending only on audio.
        val speaker = builtInSpeaker(audioManager)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && speaker != null) {
            audioManager.setCommunicationDevice(speaker)
        }
        @Suppress("DEPRECATION")
        audioManager.isBluetoothScoOn = false
        @Suppress("DEPRECATION")
        audioManager.stopBluetoothSco()
        @Suppress("DEPRECATION")
        audioManager.isSpeakerphoneOn = true
    }

    private fun builtInSpeaker(audioManager: AudioManager): AudioDeviceInfo? {
        return audioManager.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
            .firstOrNull { it.type == AudioDeviceInfo.TYPE_BUILTIN_SPEAKER }
    }

    private fun startNativeAlarmTone(audioManager: AudioManager) {
        Log.d(emergencyAlarmTag, "startNativeAlarmTone")
        try {
            emergencyAudioTrack?.release()

            val sampleRate = 44100
            val seconds = 4
            val sampleCount = sampleRate * seconds
            val pcm = ShortArray(sampleCount)

            for (i in pcm.indices) {
                val t = i.toDouble() / sampleRate.toDouble()
                val frequency = if ((i / (sampleRate / 2)) % 2 == 0) 660.0 else 880.0
                val startupRamp = (i.toDouble() / (sampleRate * 2.0)).coerceIn(0.35, 1.0)
                val pulse = if ((i / (sampleRate / 4)) % 2 == 0) 1.0 else 0.55
                pcm[i] = (sin(2.0 * PI * frequency * t) * startupRamp * pulse * Short.MAX_VALUE * 0.65).toInt().toShort()
            }

            val track = AudioTrack.Builder()
                .setAudioAttributes(emergencyAudioAttributes())
                .setAudioFormat(
                    AudioFormat.Builder()
                        .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                        .setSampleRate(sampleRate)
                        .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                        .build()
                )
                .setTransferMode(AudioTrack.MODE_STATIC)
                .setBufferSizeInBytes(pcm.size * 2)
                .build()

            if (track.state != AudioTrack.STATE_INITIALIZED) {
                Log.d(emergencyAlarmTag, "AudioTrack not initialized: state=${track.state}")
                track.release()
                startFallbackToneGenerator()
                return
            }

            track.preferredDevice = builtInSpeaker(audioManager)
            track.write(pcm, 0, pcm.size)
            track.setLoopPoints(0, pcm.size, -1)
            track.setVolume(0.35f)
            track.play()

            emergencyAudioTrack = track
            mainHandler.postDelayed({ if (emergencyActive) emergencyAudioTrack?.setVolume(0.7f) }, 1000)
            mainHandler.postDelayed({ if (emergencyActive) emergencyAudioTrack?.setVolume(1.0f) }, 2200)
        } catch (exception: Exception) {
            Log.d(emergencyAlarmTag, "AudioTrack failed", exception)
            startFallbackToneGenerator()
        }
    }

    private fun startFallbackToneGenerator() {
        Log.d(emergencyAlarmTag, "startFallbackToneGenerator")
        fallbackToneGenerator?.release()
        fallbackToneGenerator = ToneGenerator(AudioManager.STREAM_ALARM, 100)
        val toneLoop = object : Runnable {
            override fun run() {
                if (!emergencyActive) return
                fallbackToneGenerator?.startTone(ToneGenerator.TONE_CDMA_ALERT_CALL_GUARD, 900)
                mainHandler.postDelayed(this, 1200)
            }
        }
        mainHandler.post(toneLoop)
    }

    private fun startNativeSpokenInstructions() {
        Log.d(emergencyAlarmTag, "startNativeSpokenInstructions")
        emergencyTts?.shutdown()
        emergencyTts = TextToSpeech(this) { status ->
            Log.d(emergencyAlarmTag, "TextToSpeech init status=$status")
            if (status == TextToSpeech.SUCCESS && emergencyActive) {
                val tts = emergencyTts ?: return@TextToSpeech
                val chileResult = tts.setLanguage(Locale("es", "CL"))
                if (chileResult == TextToSpeech.LANG_MISSING_DATA || chileResult == TextToSpeech.LANG_NOT_SUPPORTED) {
                    val spainResult = tts.setLanguage(Locale("es", "ES"))
                    if (spainResult == TextToSpeech.LANG_MISSING_DATA || spainResult == TextToSpeech.LANG_NOT_SUPPORTED) {
                        tts.language = Locale.getDefault()
                    }
                }
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                    tts.setAudioAttributes(emergencyAudioAttributes())
                }
                speakEmergencyInstructions()
            }
        }
    }

    private fun speakEmergencyInstructions() {
        if (!emergencyActive) return
        val text = "Atención. Se ha detectado una posible emergencia de salud. Mantenga la calma. Verifique rostro, brazos y habla. Si los síntomas continúan, llame a emergencias. Esta alerta se repetirá."
        val result = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
            emergencyTts?.speak(text, TextToSpeech.QUEUE_FLUSH, null, "emergency-instructions")
        } else {
            @Suppress("DEPRECATION")
            emergencyTts?.speak(text, TextToSpeech.QUEUE_FLUSH, null)
        }
        Log.d(emergencyAlarmTag, "speakEmergencyInstructions result=$result")
        mainHandler.postDelayed({ speakEmergencyInstructions() }, 14000)
    }

    private fun emergencyAudioAttributes(): AudioAttributes {
        return AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
    }

    private fun startStrongVibration() {
        val vibrator = getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val pattern = longArrayOf(0, 600, 250, 600, 700)
            val amplitudes = intArrayOf(0, 255, 0, 255, 0)
            vibrator.vibrate(VibrationEffect.createWaveform(pattern, amplitudes, 0))
        } else {
            @Suppress("DEPRECATION")
            vibrator.vibrate(longArrayOf(0, 600, 250, 600, 700), 0)
        }
    }
}
