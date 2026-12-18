package com.corridacheck.app.ocr

import kotlin.math.max

data class OfferData(
    val fareValue: Double? = null,
    val distanceToPassengerKm: Double? = null,
    val tripDistanceKm: Double? = null,
    val estimatedMinutes: Int? = null,
    val rawText: String = ""
)

/**
 * Extrai campos de uma oferta a partir do texto do OCR.
 * não inventa valores: retorna null quando não encontra.
 */
object OfferParser {

    fun parse(raw: String): OfferData {
        val text = raw.replace('\n', ' ').replace('\r', ' ')
        val lower = text.lowercase()

        val fare = extractFare(lower)
        val minutes = extractMinutes(lower)
        val distances = extractDistances(lower, text)

        // heurística: quando há 2 distâncias, a menor costuma ser "até passageiro"
        // e a maior a "viagem". quando há 1, assume como distância da viagem.
        var toPassenger: Double? = null
        var trip: Double? = null
        when (distances.size) {
            0 -> {}
            1 -> trip = distances[0]
            else -> {
                val sorted = distances.sorted()
                toPassenger = sorted[0]
                trip = sorted[sorted.size - 1]
            }
        }

        return OfferData(
            fareValue = fare,
            distanceToPassengerKm = toPassenger,
            tripDistanceKm = trip,
            estimatedMinutes = minutes,
            rawText = raw.take(1000)
        )
    }

    private fun extractFare(lower: String): Double? {
        // pega valores como R$ 18,50 / R$18.50
        val regex = Regex("""r\$\s*([0-9]+(?:[\.,][0-9]{1,2})?)""")
        val values = regex.findAll(lower).mapNotNull {
            it.groupValues[1].replace(',', '.').toDoubleOrNull()
        }.filter { it in 2.0..2000.0 }.toList() // faixa plausível
        // normalmente o primeiro/maior é o valor da corrida
        return values.maxOrNull()
    }

    private fun extractMinutes(lower: String): Int? {
        val regex = Regex("""([0-9]{1,3})\s*(?:min|minutos?)""")
        val values = regex.findAll(lower).mapNotNull {
            it.groupValues[1].toIntOrNull()
        }.filter { it in 1..300 }.toList()
        if (values.isEmpty()) return null
        // se houver mais de um (ex: "5 min até passageiro, 18 min viagem"), soma não é segura;
        // pega o maior como tempo estimado da viagem/total.
        return values.maxOrNull()
    }

    private fun extractDistances(lower: String, original: String): List<Double> {
        val regex = Regex("""([0-9]+(?:[\.,][0-9]{1,2})?)\s*km""")
        val found = mutableListOf<Double>()
        for (m in regex.findAll(lower)) {
            val v = m.groupValues[1].replace(',', '.').toDoubleOrNull() ?: continue
            if (v in 0.1..500.0) found.add(v)
        }
        return found
    }
}
