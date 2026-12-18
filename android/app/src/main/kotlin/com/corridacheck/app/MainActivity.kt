package com.corridacheck.app

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.projection.MediaProjectionManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import com.corridacheck.app.services.MonitoringService
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val methodChannel = "corridacheck/methods"
    private val eventChannel = "corridacheck/events"
    private val reqMediaProjection = 1001
    private val reqNotifications = 1002

    private var pendingSettings: HashMap<String, Any?>? = null
    private var pendingResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, eventChannel)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    ServiceBridge.eventSink = events
                    // envia estado atual
                    ServiceBridge.emit(mapOf("type" to "monitoring", "value" to MonitoringService.running))
                }

                override fun onCancel(arguments: Any?) {
                    ServiceBridge.eventSink = null
                }
            })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, methodChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasOverlayPermission" -> {
                        result.success(Settings.canDrawOverlays(this))
                    }
                    "requestOverlayPermission" -> {
                        val intent = Intent(
                            Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                            Uri.parse("package:$packageName")
                        )
                        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(intent)
                        result.success(null)
                    }
                    "hasNotificationPermission" -> {
                        val ok = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            ContextCompat.checkSelfPermission(
                                this, Manifest.permission.POST_NOTIFICATIONS
                            ) == PackageManager.PERMISSION_GRANTED
                        } else true
                        result.success(ok)
                    }
                    "requestNotificationPermission" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                reqNotifications
                            )
                        }
                        result.success(null)
                    }
                    "startMonitoring" -> {
                        if (!Settings.canDrawOverlays(this)) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        val args = call.arguments as? Map<*, *>
                        pendingSettings = hashMapOf<String, Any?>().apply {
                            putAll(args?.mapKeys { it.key.toString() } ?: emptyMap())
                        }
                        pendingResult = result
                        val mpm = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
                        @Suppress("DEPRECATION")
                        startActivityForResult(mpm.createScreenCaptureIntent(), reqMediaProjection)
                    }
                    "stopMonitoring" -> {
                        val intent = Intent(this, MonitoringService::class.java).apply {
                            action = MonitoringService.ACTION_STOP
                        }
                        startService(intent)
                        result.success(null)
                    }
                    "isMonitoring" -> {
                        result.success(MonitoringService.running)
                    }
                    "updateSettings" -> {
                        val args = call.arguments as? Map<*, *>
                        val intent = Intent(this, MonitoringService::class.java).apply {
                            action = MonitoringService.ACTION_UPDATE_SETTINGS
                            putExtra("settings", HashMap(args?.mapKeys { it.key.toString() } ?: emptyMap()))
                        }
                        startService(intent)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        // resultado de POST_NOTIFICATIONS: não bloqueia; usuário pode seguir
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == reqMediaProjection) {
            val res = pendingResult
            pendingResult = null
            if (resultCode == Activity.RESULT_OK && data != null) {
                val intent = Intent(this, MonitoringService::class.java).apply {
                    action = MonitoringService.ACTION_START
                    putExtra(MonitoringService.EXTRA_RESULT_CODE, resultCode)
                    putExtra(MonitoringService.EXTRA_DATA, data)
                    putExtra("settings", pendingSettings ?: hashMapOf<String, Any?>())
                }
                ContextCompat.startForegroundService(this, intent)
                res?.success(true)
            } else {
                res?.success(false)
            }
            pendingSettings = null
        }
    }
}

/** ponte simples para enviar eventos do serviço para o Flutter (mesmo processo). */
object ServiceBridge {
    @Volatile
    var eventSink: EventChannel.EventSink? = null

    fun emit(event: Map<String, Any?>) {
        val sink = eventSink ?: return
        // EventSink deve ser chamado na main thread
        android.os.Handler(android.os.Looper.getMainLooper()).post {
            try {
                sink.success(event)
            } catch (_: Exception) {
            }
        }
    }
}
