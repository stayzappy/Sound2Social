package com.example.realtime_whatsapp_voicenote_maker

import android.app.*
import android.content.Context
import android.content.Intent
import android.media.*
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Binder
import android.os.Build
import android.os.IBinder
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

class InternalAudioCaptureService : Service() {

    companion object {
        const val CHANNEL_ID = "InternalAudioCaptureChannel"
        const val NOTIFICATION_ID = 101
        const val MEDIA_PROJECTION_DATA = "media_projection_data"
        const val MEDIA_PROJECTION_RESULT_CODE = "media_projection_result_code"
        const val AUDIO_FILE_PATH = "audio_file_path"

        @Volatile var stopRecordingFlag: Boolean = false
        @Volatile var isServiceRunning = false
        @Volatile var encoderStarted = false

        external fun nativeStartEncoder(path: String, sampleRate: Int, channels: Int): Int
        external fun nativeEncode(buffer: ByteArray, length: Int): Int
        external fun nativeStopEncoder(): Int
    }

    private lateinit var executor: ExecutorService
    private var audioRecord: AudioRecord? = null
    private var mediaProjection: MediaProjection? = null
    private var audioFilePath: String = ""
    private val binder = LocalBinder()

    inner class LocalBinder : Binder() {
        fun getService(): InternalAudioCaptureService = this@InternalAudioCaptureService
    }

    override fun onBind(intent: Intent): IBinder {
        return binder
    }

    override fun onCreate() {
        super.onCreate()
        System.out.println("InternalAudioCaptureService created.")
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        // Check if this is a restart after the system killed the service
        if (intent == null) {
            System.out.println("Service restarted with null intent, stopping.")
            stopSelf()
            return START_NOT_STICKY
        }

        // Prevent multiple instances of the service running simultaneously
        if (isServiceRunning) {
            System.out.println("Service already running, ignoring start request")
            return START_STICKY
        }

        // Extract the file path
        audioFilePath = intent.getStringExtra(AUDIO_FILE_PATH) ?: ""
        if (audioFilePath.isEmpty()) {
            System.out.println("Audio file path is empty, cannot proceed")
            stopSelf()
            return START_NOT_STICKY
        }

        // Start foreground service to ensure it keeps running
        startForegroundWithNotification()
        isServiceRunning = true
        stopRecordingFlag = false

        // Create MediaProjection from Intent data
        val resultCode = intent.getIntExtra(MEDIA_PROJECTION_RESULT_CODE, 0)
        val projectionData = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(MEDIA_PROJECTION_DATA, Intent::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableExtra(MEDIA_PROJECTION_DATA)
        }

        if (resultCode == 0 || projectionData == null) {
            System.out.println("Invalid MediaProjection data")
            stopSelf()
            return START_NOT_STICKY
        }

        // Create MediaProjection here in the service
        val projectionManager = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
        mediaProjection = projectionManager.getMediaProjection(resultCode, projectionData)

        if (mediaProjection == null) {
            System.out.println("Failed to create MediaProjection in service")
            stopSelf()
            return START_NOT_STICKY
        }

        System.out.println("MediaProjection successfully created in service")

        // Add callback to detect if MediaProjection is stopped by system/user
        mediaProjection?.registerCallback(object : MediaProjection.Callback() {
            override fun onStop() {
                System.out.println("MediaProjection stopped by system")
                stopRecordingFlag = true
                isServiceRunning = false
                stopSelf()
            }
        }, null)

        // Start recording in a separate thread
        executor = Executors.newSingleThreadExecutor()
        executor.execute {
            try {
                captureAudio()
            } catch (e: Exception) {
                System.out.println("Audio capture failed: ${e.message}")
                e.printStackTrace()
            } finally {
                cleanupResources()
                stopSelf()
            }
        }

        // Tell Android to restart the service if killed in background
        return START_STICKY
    }

    private fun captureAudio() {
        val sampleRate = 48000
        val channelCount = 1
        val bufferSize = AudioRecord.getMinBufferSize(
            sampleRate,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT
        )

        try {
            val config = AudioPlaybackCaptureConfiguration.Builder(mediaProjection!!)
                .addMatchingUsage(AudioAttributes.USAGE_MEDIA)
                .addMatchingUsage(AudioAttributes.USAGE_GAME)
                .addMatchingUsage(AudioAttributes.USAGE_VOICE_COMMUNICATION)
                .addMatchingUsage(AudioAttributes.USAGE_VOICE_COMMUNICATION_SIGNALLING)
                .addMatchingUsage(AudioAttributes.USAGE_UNKNOWN)
                .addMatchingUsage(AudioAttributes.USAGE_NOTIFICATION)
                .addMatchingUsage(AudioAttributes.USAGE_NOTIFICATION_RINGTONE)
                .addMatchingUsage(AudioAttributes.USAGE_ALARM)
                .build()

            audioRecord = AudioRecord.Builder()
                .setAudioFormat(
                    AudioFormat.Builder()
                        .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                        .setSampleRate(sampleRate)
                        .setChannelMask(AudioFormat.CHANNEL_IN_MONO)
                        .build()
                )
                .setBufferSizeInBytes(bufferSize)
                .setAudioPlaybackCaptureConfig(config)
                .build()

            // Check if AudioRecord was initialized properly
            if (audioRecord?.state != AudioRecord.STATE_INITIALIZED) {
                System.out.println("AudioRecord failed to initialize, state: ${audioRecord?.state}")
                throw IllegalStateException("AudioRecord initialization failed")
            }

            audioRecord?.startRecording()
            System.out.println("AudioRecord started successfully")

            encoderStarted = nativeStartEncoder(audioFilePath, sampleRate, channelCount) == 0
            System.out.println("Encoder started: $encoderStarted")

            val buffer = ByteArray(bufferSize)
            while (!stopRecordingFlag && audioRecord?.recordingState == AudioRecord.RECORDSTATE_RECORDING) {
                val read = audioRecord?.read(buffer, 0, buffer.size) ?: -1
                if (read > 0 && encoderStarted) {
                    nativeEncode(buffer, read)
                }
            }

            System.out.println("Recording loop ended")
        } catch (e: Exception) {
            System.out.println("Exception during audio capture: ${e.message}")
            e.printStackTrace()
        }
    }

    private fun cleanupResources() {
        System.out.println("Cleaning up resources...")
        
        try {
            audioRecord?.let {
                if (it.recordingState == AudioRecord.RECORDSTATE_RECORDING) {
                    it.stop()
                }
                it.release()
            }
            audioRecord = null
        } catch (e: Exception) {
            System.out.println("Error releasing AudioRecord: ${e.message}")
        }

        if (encoderStarted) {
            try {
                nativeStopEncoder()
                encoderStarted = false
                System.out.println("Encoder stopped.")
            } catch (e: Exception) {
                System.out.println("Error stopping encoder: ${e.message}")
            }
        }
        
        try {
            mediaProjection?.stop()
            mediaProjection = null
            System.out.println("MediaProjection stopped and nullified.")
        } catch (e: Exception) {
            System.out.println("Error stopping MediaProjection: ${e.message}")
        }
        
        isServiceRunning = false
    }

    private fun startForegroundWithNotification() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Internal Audio Recording",
                NotificationManager.IMPORTANCE_LOW
            )
            val manager = getSystemService(NotificationManager::class.java)
            manager.createNotificationChannel(channel)

            val notification = Notification.Builder(this, CHANNEL_ID)
                .setContentTitle("Recording Internal Audio")
                .setContentText("Recording in progress...")
                .setSmallIcon(android.R.drawable.ic_btn_speak_now)
                .setOngoing(true) // Important to keep notification ongoing
                .build()

            startForeground(NOTIFICATION_ID, notification)
            System.out.println("Foreground notification started.")
        }
    }

    override fun onDestroy() {
        System.out.println("Service onDestroy called. Setting stop flag.")
        stopRecordingFlag = true
        if (::executor.isInitialized) {
            executor.shutdownNow()
        }
        cleanupResources()
        super.onDestroy()
    }
}