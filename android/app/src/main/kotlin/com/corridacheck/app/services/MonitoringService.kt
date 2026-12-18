package com.corridacheck.app.services

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.PixelFormat
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.ImageReader
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.util.DisplayMetrics
import android.view.WindowManager
import androidx.core.app.NotificationCompat
import com.corridacheck.app.MainActivity
import com.corridacheck.app.ServiceBridge
import com.corridacheck.app.ocr.OfferParser
import com.corridacheck.app.ocr.TextRecognizer
import com.corridacheck.app.overlay.OverlayController
import kotlin.math.max
import kotlin.math.min

class MonitoringService : Service() {

    companion object {
        const val ACTION_START = "corridacheck.START"
        const val ACTION_STOP = "corridacheck.STOP"
        const val ACTION_UPDATE_SETTINGS = "corridacheck.UPDATE_SETTINGS"
        const val EXTRA_RESULT_CODE = "resultCode"
        const val EXTRA_DATA = "data"

        private const val CHANNEL_ID = "corridacheck_monitor"
        private const val NOTIF_ID = 100

        // economia: intervalo entre capturas e resolução reduzida
        private const val CAPTURE_INTERVAL_MS = 2500L
        private const val MAX_WIDTH = 720

        @Volatile
        var running: Boolean = false
    }

    private val handler = Handler(Looper.getMainLooper())
    private var mediaProjection: MediaProjection? = null
    private var virtualDisplay: VirtualDisplay? = null
    private var imageReader: ImageReader? = null

    private var recognizer: TextRecognizer? = null
    private var overlay: OverlayController? = null

    private var settings: SettingsState = SettingsState()
    private var lastSignature: String? = null
    private var lastAnalysisAt: Long = 0
    private var processing: Boolean = false
    private var capturePending: Boolean = false

    private val captureRunnable = object : Runnable {
        override fun run() {
            if (!running) return
            requestCapture()
            handler.postDelayed(this, CAPTURE_INTERVAL_MS)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        recognizer = TextRecognizer()
        overlay = OverlayController(this)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_START -> startMonitoring(intent)
            ACTION_STOP -> stopMonitoring()
            ACTION_UPDATE_SETTINGS -> {
                val map = intent.getSerializableExtra("settings") as? HashMap<*, *>
                if (map != null) settings = SettingsState.fromMap(map)
            }
        }
        return START_STICKY
    }

    private fun startMonitoring(intent: Intent) {
        if (running) return
        val resultCode = intent.getIntExtra(EXTRA_RESULT_CODE, 0)
        val data = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(EXTRA_DATA, Intent::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableExtra(EXTRA_DATA)
        }
        val map = intent.getSerializableExtra("settings") as? HashMap<*, *>
        if (map != null) settings = SettingsState.fromMap(map)

        if (resultCode == 0 || data == null) {
            ServiceBridge.emit(mapOf("type" to "error", "message" to "autorização de captura negada"))
            stopSelf()
            return
        }

        createNotificationChannel()
        val notification = buildNotification()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                NOTIF_ID,
                notification,
                android.content.pm.ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION
            )
        } else {
            startForeground(NOTIF_ID, notification)
        }

        val mpm = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
        mediaProjection = mpm.getMediaProjection(resultCode, data)
        if (mediaProjection == null) {
            ServiceBridge.emit(mapOf("type" to "error", "message" to "não foi possível iniciar a captura"))
            stopSelf()
            return
        }

        // Android 14+ requer callback registrado
        mediaProjection?.registerCallback(object : MediaProjection.Callback() {
            override fun onStop() {
                handler.post { stopMonitoring() }
            }
        }, handler)

        setupVirtualDisplay()
        running = true
        ServiceBridge.emit(mapOf("type" to "monitoring", "value" to true))
        handler.postDelayed(captureRunnable, 1200L)
    }

    private fun setupVirtualDisplay() {
        val metrics = resources.displayMetrics
        val density = metrics.densityDpi
        val srcW = metrics.widthPixels
        val srcH = metrics.heightPixels
        // reduz resolução para economizar memória/CPU
        val scale = if (srcW > MAX_WIDTH) MAX_WIDTH.toFloat() / srcW.toFloat() else 1f
        val width = max(320, (srcW * scale).toInt())
        val height = max(480, (srcH * scale).toInt())

        imageReader = ImageReader.newInstance(width, height, PixelFormat.RGBA_8888, 2)
        imageReader?.setOnImageAvailableListener({ reader ->
            if (!capturePending) {
                // descarta frame não solicitado para economizar
                reader.acquireLatestImage()?.close()
                return@setOnImageAvailableListener
            }
            capturePending = false
            val image = reader.acquireLatestImage() ?: return@setOnImageAvailableListener
            try {
                val plane = image.planes[0]
                val buffer = plane.buffer
                val pixelStride = plane.pixelStride
                val rowStride = plane.rowStride
                val rowPadding = rowStride - pixelStride * width
                val bitmap = Bitmap.createBitmap(
                    width + rowPadding / pixelStride, height, Bitmap.Config.ARGB_8888
                )
                bitmap.copyPixelsFromBuffer(buffer)
                // recorta padding e pega só a região superior (onde oferta costuma aparecer)
                val cropW = width
                val cropH = min(height, (height * 0.65f).toInt())
                val cropped = Bitmap.createBitmap(bitmap, 0, 0, cropW, cropH)
                if (cropped != bitmap) bitmap.recycle()
                processBitmap(cropped)
            } catch (e: Exception) {
                // ignora frame ruim
            } finally {
                try { image.close() } catch (_: Exception) {}
            }
        }, handler)

        virtualDisplay = mediaProjection?.createVirtualDisplay(
            "CorridaCheckCapture",
            width, height, density,
            DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR,
            imageReader?.surface, null, handler
        )
    }

    private fun requestCapture() {
        if (!running || processing) return
        // sinaliza que o próximo frame deve ser processado
        capturePending = true
    }

    private fun processBitmap(bitmap: Bitmap) {
        if (processing) {
            bitmap.recycle()
            return
        }
        processing = true
        val rec = recognizer
        if (rec == null) {
            bitmap.recycle()
            processing = false
            return
        }
        rec.recognize(bitmap) { text ->
            // bitmap já foi reciclado pelo recognizer
            try {
                handleRecognizedText(text)
            } finally {
                processing = false
            }
        }
    }

    private fun handleRecognizedText(text: String) {
        val normalized = normalizeForSignature(text)
        if (normalized.isBlank()) return

        // evita OCR/análise repetida da mesma tela
        if (normalized == lastSignature) return

        // heurística: só analisa se parecer oferta (tem R$ e km/min)
        if (!looksLikeOffer(normalized)) return

        val now = System.currentTimeMillis()
        if (now - lastAnalysisAt < 4000L) return // debounce extra

        val offer = OfferParser.parse(text)
        val analysis = OfferAnalyzer.analyze(offer, settings)

        // se não conseguiu nada útil, não mostra janela enganosa
        if (analysis["rating"] == "unknown" && analysis["fareValue"] == null) {
            return
        }

        lastSignature = normalized
        lastAnalysisAt = now

        handler.post {
            overlay?.show(analysis, settings.overlayDurationSeconds)
        }
        ServiceBridge.emit(mapOf("type" to "analysis", "data" to analysis))
    }

    private fun looksLikeOffer(t: String): Boolean {
        val hasMoney = t.contains("r$") || t.contains("rs")
        val hasKm = t.contains("km")
        val hasMin = t.contains("min")
        return hasMoney && (hasKm || hasMin)
    }

    private fun normalizeForSignature(text: String): String {
        return text.lowercase()
            .replace("\\s+".toRegex(), " ")
            .replace("[^a-z0-9$.,: ]".toRegex(), "")
            .trim()
            .take(500)
    }

    private fun stopMonitoring() {
        if (!running && mediaProjection == null) {
            stopSelf()
            return
        }
        running = false
        handler.removeCallbacks(captureRunnable)
        capturePending = false
        try { overlay?.hide() } catch (_: Exception) {}
        try { virtualDisplay?.release() } catch (_: Exception) {}
        virtualDisplay = null
        try { imageReader?.close() } catch (_: Exception) {}
        imageReader = null
        try { mediaProjection?.stop() } catch (_: Exception) {}
        mediaProjection = null
        try { recognizer?.close() } catch (_: Exception) {}
        recognizer = null
        ServiceBridge.emit(mapOf("type" to "monitoring", "value" to false))
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    override fun onDestroy() {
        if (running) {
            running = false
            handler.removeCallbacks(captureRunnable)
            try { overlay?.hide() } catch (_: Exception) {}
            try { virtualDisplay?.release() } catch (_: Exception) {}
            try { imageReader?.close() } catch (_: Exception) {}
            try { mediaProjection?.stop() } catch (_: Exception) {}
            try { recognizer?.close() } catch (_: Exception) {}
        }
        super.onDestroy()
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Monitoramento CorridaCheck",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Mostra que o CorridaCheck está monitorando ofertas."
                setShowBadge(false)
            }
            val nm = getSystemService(NotificationManager::class.java)
            nm.createNotificationChannel(channel)
        }
    }

    private fun buildNotification(): Notification {
        val openIntent = Intent(this, MainActivity::class.java)
        val pi = PendingIntent.getActivity(
            this, 0, openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val stopIntent = Intent(this, MonitoringService::class.java).apply { action = ACTION_STOP }
        val stopPi = PendingIntent.getService(
            this, 1, stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("CorridaCheck ativo")
            .setContentText("Monitorando ofertas do Uber Driver.")
            .setSmallIcon(android.R.drawable.ic_menu_search)
            .setContentIntent(pi)
            .addAction(android.R.drawable.ic_menu_close_clear_cancel, "Parar", stopPi)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .build()
    }
}

data class SettingsState(
    val gasPricePerLiter: Double = 6.0,
    val kmPerLiter: Double = 10.0,
    val minProfitPerKm: Double = 1.5,
    val minProfitPerHour: Double = 25.0,
    val overlayDurationSeconds: Int = 7
) {
    companion object {
        fun fromMap(map: Map<*, *>): SettingsState {
            fun d(key: String, def: Double): Double {
                val v = map[key]
                return when (v) {
                    is Number -> v.toDouble()
                    is String -> v.replace(",", ".").toDoubleOrNull() ?: def
                    else -> def
                }
            }
            fun i(key: String, def: Int): Int {
                val v = map[key]
                return when (v) {
                    is Number -> v.toInt()
                    is String -> v.toIntOrNull() ?: def
                    else -> def
                }
            }
            return SettingsState(
                gasPricePerLiter = d("gasPricePerLiter", 6.0),
                kmPerLiter = d("kmPerLiter", 10.0),
                minProfitPerKm = d("minProfitPerKm", 1.5),
                minProfitPerHour = d("minProfitPerHour", 25.0),
                overlayDurationSeconds = i("overlayDurationSeconds", 7).coerceIn(5, 10)
            )
        }
    }
}
