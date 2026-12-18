package com.corridacheck.app.overlay

import android.content.Context
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.view.LayoutInflater
import android.view.View
import android.view.WindowManager
import android.widget.LinearLayout
import android.widget.TextView
import com.corridacheck.app.R
import kotlin.math.roundToInt

/**
 * janela flutuante pequena e discreta. só aparece quando chamada (oferta identificada).
 * não bloqueia interação do Uber (fora da janela os toques passam).
 */
class OverlayController(private val context: Context) {
    private val wm = context.getSystemService(Context.WINDOW_SERVICE) as WindowManager
    private val handler = Handler(Looper.getMainLooper())
    private var view: View? = null
    private var minimized = false

    private val hideRunnable = Runnable { hide() }

    fun show(data: Map<String, Any?>, durationSeconds: Int) {
        handler.post {
            try {
                if (view == null) {
                    inflate()
                }
                bind(data)
                view?.visibility = View.VISIBLE
                minimized = false
                applyMinimizedState()
                handler.removeCallbacks(hideRunnable)
                handler.postDelayed(hideRunnable, (durationSeconds.coerceIn(5, 10) * 1000L))
            } catch (_: Exception) {
                // sem permissão de overlay ou erro de window: falha silenciosa
            }
        }
    }

    fun hide() {
        handler.post {
            handler.removeCallbacks(hideRunnable)
            try {
                if (view != null) {
                    wm.removeView(view)
                }
            } catch (_: Exception) {
            } finally {
                view = null
                minimized = false
            }
        }
    }

    private fun inflate() {
        val inflater = LayoutInflater.from(context)
        val v = inflater.inflate(R.layout.overlay_offer, null)

        val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }

        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            type,
            // NOT_FOCUSABLE: não rouba foco/teclas do Uber
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.CENTER_HORIZONTAL
            y = dp(24)
            x = 0
        }

        v.findViewById<TextView>(R.id.btnClose).setOnClickListener { hide() }
        v.findViewById<TextView>(R.id.btnMinimize).setOnClickListener {
            minimized = !minimized
            applyMinimizedState()
        }

        wm.addView(v, params)
        view = v
    }

    private fun bind(data: Map<String, Any?>) {
        val v = view ?: return
        val rating = data["rating"]?.toString() ?: "unknown"
        val color = when (rating) {
            "green" -> Color.parseColor("#22C55E")
            "yellow" -> Color.parseColor("#EAB308")
            "red" -> Color.parseColor("#EF4444")
            else -> Color.parseColor("#A0A0A0")
        }

        val root = v.findViewById<LinearLayout>(R.id.overlayRoot)
        val bg = GradientDrawable().apply {
            cornerRadius = dp(14).toFloat()
            setColor(Color.parseColor("#E61E1E1E"))
            setStroke(dp(2), color)
        }
        root.background = bg

        val dot = v.findViewById<View>(R.id.statusDot)
        val dotBg = GradientDrawable().apply {
            shape = GradientDrawable.OVAL
            setColor(color)
        }
        dot.background = dotBg

        val verdict = v.findViewById<TextView>(R.id.tvVerdict)
        verdict.text = when (rating) {
            "green" -> "corrida interessante"
            "yellow" -> "corrida razoável"
            "red" -> "pouco interessante"
            else -> "não foi possível analisar"
        }
        verdict.setTextColor(color)

        val fare = num(data["fareValue"])
        val totalKm = num(data["totalDistanceKm"])
        val toPass = num(data["distanceToPassengerKm"])
        val trip = num(data["tripDistanceKm"])
        val min = (data["estimatedMinutes"] as? Number)?.toInt()
        val grossPerKm = num(data["grossPerKm"])
        val fuel = num(data["fuelCost"])
        val profit = num(data["profitAfterFuel"])
        val profitKm = num(data["profitPerKm"])
        val profitH = num(data["profitPerHour"])
        val note = data["note"]?.toString().orEmpty()

        v.findViewById<TextView>(R.id.tvLine1).text =
            "valor: ${money(fare)}   lucro/h: ${money(profitH)}"

        val distTxt = buildString {
            append("dist: ${km(totalKm)}")
            if (toPass != null || trip != null) {
                append(" (até pax ${km(toPass)} + viagem ${km(trip)})")
            }
            append("   tempo: ${if (min != null) "$min min" else "—"}")
        }
        v.findViewById<TextView>(R.id.tvLine2).text = distTxt

        v.findViewById<TextView>(R.id.tvLine3).text =
            "R$/km: ${money(grossPerKm)}   liq/km: ${money(profitKm)}   comb.: ${money(fuel)}"

        v.findViewById<TextView>(R.id.tvLine4).text =
            "lucro após combustível: ${money(profit)}"

        val noteView = v.findViewById<TextView>(R.id.tvNote)
        if (note.isNotBlank()) {
            noteView.visibility = View.VISIBLE
            noteView.text = note
        } else {
            noteView.visibility = View.GONE
        }
    }

    private fun applyMinimizedState() {
        val v = view ?: return
        val content = v.findViewById<View>(R.id.contentBox)
        val btn = v.findViewById<TextView>(R.id.btnMinimize)
        content.visibility = if (minimized) View.GONE else View.VISIBLE
        btn.text = if (minimized) "+" else "—"
    }

    private fun money(v: Double?): String {
        if (v == null) return "—"
        return "R$ %.2f".format(v)
    }

    private fun km(v: Double?): String {
        if (v == null) return "—"
        return "%.1f km".format(v)
    }

    private fun num(v: Any?): Double? = (v as? Number)?.toDouble()

    private fun dp(v: Int): Int = (v * context.resources.displayMetrics.density).roundToInt()
}
