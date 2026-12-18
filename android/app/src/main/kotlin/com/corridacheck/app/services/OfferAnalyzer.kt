package com.corridacheck.app.services

import com.corridacheck.app.ocr.OfferData
import kotlin.math.max

/**
 * Calcula rentabilidade. não inventa valores: marca parcial quando falta dado.
 */
object OfferAnalyzer {

    fun analyze(offer: OfferData, s: SettingsState): HashMap<String, Any?> {
        val totalKm = when {
            offer.distanceToPassengerKm != null && offer.tripDistanceKm != null ->
                offer.distanceToPassengerKm + offer.tripDistanceKm
            offer.tripDistanceKm != null -> offer.tripDistanceKm
            offer.distanceToPassengerKm != null -> offer.distanceToPassengerKm
            else -> null
        }

        val hasMin = offer.fareValue != null && totalKm != null && totalKm > 0 && s.kmPerLiter > 0
        val now = System.currentTimeMillis()

        if (!hasMin) {
            return hashMapOf(
                "fareValue" to offer.fareValue,
                "distanceToPassengerKm" to offer.distanceToPassengerKm,
                "tripDistanceKm" to offer.tripDistanceKm,
                "totalDistanceKm" to totalKm,
                "estimatedMinutes" to offer.estimatedMinutes,
                "fuelCost" to null,
                "profitAfterFuel" to null,
                "grossPerKm" to null,
                "profitPerKm" to null,
                "profitPerHour" to null,
                "rating" to "unknown",
                "isPartial" to true,
                "note" to "não foi possível analisar a oferta (dados insuficientes).",
                "timestampMs" to now
            )
        }

        val fare = offer.fareValue!!
        val km = totalKm!!
        val fuelCost = (km / s.kmPerLiter) * s.gasPricePerLiter
        val profit = fare - fuelCost
        val grossPerKm = fare / km
        val profitPerKm = profit / km
        val profitPerHour = if (offer.estimatedMinutes != null && offer.estimatedMinutes > 0) {
            profit / (offer.estimatedMinutes / 60.0)
        } else null

        val rating = rate(profitPerKm, profitPerHour, s)
        val partial = offer.isPartial() || profitPerHour == null

        val notes = mutableListOf<String>()
        if (offer.distanceToPassengerKm == null || offer.tripDistanceKm == null) {
            notes.add("cálculo parcial: distância até passageiro/viagem não informada.")
        }
        if (profitPerHour == null) {
            notes.add("cálculo parcial: tempo estimado não informado.")
        }

        return hashMapOf(
            "fareValue" to fare,
            "distanceToPassengerKm" to offer.distanceToPassengerKm,
            "tripDistanceKm" to offer.tripDistanceKm,
            "totalDistanceKm" to km,
            "estimatedMinutes" to offer.estimatedMinutes,
            "fuelCost" to fuelCost,
            "profitAfterFuel" to profit,
            "grossPerKm" to grossPerKm,
            "profitPerKm" to profitPerKm,
            "profitPerHour" to profitPerHour,
            "rating" to rating,
            "isPartial" to partial,
            "note" to notes.joinToString(" "),
            "timestampMs" to now
        )
    }

    private fun OfferData.isPartial(): Boolean {
        return fareValue == null || estimatedMinutes == null ||
            distanceToPassengerKm == null || tripDistanceKm == null
    }

    private fun rate(profitPerKm: Double, profitPerHour: Double?, s: SettingsState): String {
        val kmRatio = if (s.minProfitPerKm > 0) profitPerKm / s.minProfitPerKm else 1.0
        val hourRatio = if (profitPerHour != null && s.minProfitPerHour > 0) {
            profitPerHour / s.minProfitPerHour
        } else null

        val kmGood = kmRatio >= 1.0
        val kmOk = kmRatio >= 0.8
        val hourGood = hourRatio == null || hourRatio >= 1.0
        val hourOk = hourRatio == null || hourRatio >= 0.8

        return when {
            kmGood && hourGood -> "green"
            kmOk && hourOk -> "yellow"
            else -> "red"
        }
    }
}
