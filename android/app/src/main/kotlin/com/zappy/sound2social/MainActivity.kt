package com.zappy.sound2social

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.media.MediaRecorder
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Environment
import androidx.annotation.NonNull
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.text.SimpleDateFormat
import java.util.*

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.example.audio/recorder"
    private val REQUEST_CODE_CAPTURE_PERM = 1001

    private var audioFilePath: String = ""
    private var mediaRecorder: MediaRecorder? = null
    private var projectionManager: MediaProjectionManager? = null
    private var pendingResult: MethodChannel.Result? = null
    private var isInternalRecording = false
    private var serviceIntent: Intent? = null

    init {
        System.loadLibrary("opus_jni")
    }

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler {
                call: MethodCall,
                result: MethodChannel.Result ->
            when (call.method) {
                "startRecording" -> {
                    val source = call.argument<String>("source") ?: "mic"
                    val path = call.argument<String>("outputPath") ?: ""
                    startRecording(source, result, path)
                }
                "stopRecording" -> {
                    stopRecording(result)
                }
                else -> result.notImplemented()
            }
        }
    }

    private val permissionReceiver =
            object : android.content.BroadcastReceiver() {
                override fun onReceive(context: Context?, intent: Intent?) {
                    unregisterReceiver(this)
                    val resultCode =
                            intent?.getIntExtra("resultCode", Activity.RESULT_CANCELED)
                                    ?: Activity.RESULT_CANCELED
                    val data = intent?.getParcelableExtra<Intent>("data")
                    if (resultCode == Activity.RESULT_OK && data != null) {
                        startInternalAudioCapture(resultCode, data)
                        pendingResult?.success("Internal recording started with service")
                    } else {
                        pendingResult?.error("PERMISSION_DENIED", "User denied permission", null)
                    }
                    pendingResult = null
                }
            }

    private fun startRecording(source: String, result: MethodChannel.Result, outputPath: String) {
        try {
            // Always ensure previous recording is properly stopped
            ensurePreviousRecordingStopped()
            val timestamp = SimpleDateFormat("yyyyMMdd_HHmmss", Locale.US).format(Date())
            val outputFile = File(outputPath, "recording_$timestamp.opus")
            audioFilePath = outputFile.absolutePath

            if (source == "internal" && Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                isInternalRecording = true

                // Initialize projection manager if needed
                if (projectionManager == null) {
                    projectionManager =
                            getSystemService(Context.MEDIA_PROJECTION_SERVICE) as
                                    MediaProjectionManager
                }

                // Always request new permission to ensure a fresh MediaProjection
                pendingResult = result
                registerReceiver(
                        permissionReceiver,
                        android.content.IntentFilter("ProjectionPermissionResult")
                )
                val intent = Intent(applicationContext, ProjectionPermissionActivity::class.java)
                intent.addFlags(
                        Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_NO_USER_ACTION
                )
                startActivity(intent)
            } else {
                isInternalRecording = false
                mediaRecorder =
                        MediaRecorder().apply {
                            setAudioSource(MediaRecorder.AudioSource.MIC)
                            setOutputFormat(MediaRecorder.OutputFormat.THREE_GPP)
                            setAudioEncoder(MediaRecorder.AudioEncoder.AMR_NB)
                            setOutputFile(audioFilePath)
                            prepare()
                            start()
                        }
                result.success("Mic recording started at: $audioFilePath")
            }
        } catch (e: Exception) {
            System.out.println("Error starting recording: ${e.message}")
            e.printStackTrace()
            result.error("RECORDING_FAILED", e.message, null)
        }
    }

    private fun ensurePreviousRecordingStopped() {
        // Stop any ongoing internal recording
        if (isInternalRecording) {
            // Stop the service explicitly
            serviceIntent?.let { stopService(it) }
            serviceIntent = null
            isInternalRecording = false
        }

        // Stop any ongoing microphone recording
        try {
            mediaRecorder?.apply {
                stop()
                release()
            }
            mediaRecorder = null
        } catch (e: Exception) {
            System.out.println("Ignoring error when stopping previous recorder: ${e.message}")
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQUEST_CODE_CAPTURE_PERM) {
            if (resultCode == Activity.RESULT_OK && data != null) {
                // Start service with the MediaProjection data
                startInternalAudioCapture(resultCode, data)
                pendingResult?.success("Internal recording started with service")
            } else {
                pendingResult?.error(
                        "PERMISSION_DENIED",
                        "User denied screen capture permission",
                        null
                )
                isInternalRecording = false
            }
            pendingResult = null
        }
    }

    private fun startInternalAudioCapture(resultCode: Int, data: Intent) {
        // Create service intent with MediaProjection data
        serviceIntent =
                Intent(this, InternalAudioCaptureService::class.java).apply {
                    putExtra(InternalAudioCaptureService.MEDIA_PROJECTION_RESULT_CODE, resultCode)
                    putExtra(InternalAudioCaptureService.MEDIA_PROJECTION_DATA, data)
                    putExtra(InternalAudioCaptureService.AUDIO_FILE_PATH, audioFilePath)
                }

        // Start the service in foreground mode
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            startForegroundService(serviceIntent)
        } else {
            startService(serviceIntent)
        }

        System.out.println("Internal audio capture service started with MediaProjection data")
    }

    private fun stopRecording(result: MethodChannel.Result) {
        try {
            if (isInternalRecording) {
                System.out.println("Stop command received for internal recording")

                // Stop service explicitly
                serviceIntent?.let { stopService(it) }
                serviceIntent = null
                isInternalRecording = false

                result.success("Internal recording saved at: $audioFilePath")
            } else {
                mediaRecorder?.apply {
                    stop()
                    release()
                }
                mediaRecorder = null
                result.success("Mic recording saved at: $audioFilePath")
            }
        } catch (e: Exception) {
            result.error("STOP_FAILED", e.message, null)
        }
    }

    override fun onDestroy() {
        // Clean up resources when activity is destroyed
        ensurePreviousRecordingStopped()
        super.onDestroy()
    }
}
