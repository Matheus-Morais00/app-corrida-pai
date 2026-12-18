import '../models/ride_analysis.dart';
import '../models/ride_offer.dart';
import '../models/vehicle_settings.dart';

class CalculatorService {
  const CalculatorService();

  RideAnalysis analyze(RideOffer offer, VehicleSettings settings) {
    final now = DateTime.now().millisecondsSinceEpoch;

    if (!offer.hasMinimumForCalculation || settings.kmPerLiter <= 0) {
      return RideAnalysis(
        fareValue: offer.fareValue,
        distanceToPassengerKm: offer.distanceToPassengerKm,
        tripDistanceKm: offer.tripDistanceKm,
        totalDistanceKm: offer.totalDistanceKm,
        estimatedMinutes: offer.estimatedMinutes,
        rating: ProfitRating.unknown,
        isPartial: true,
        note: 'não foi possível analisar a oferta (dados insuficientes).',
        timestampMs: now,
      );
    }

    final totalKm = offer.totalDistanceKm!;
    final fare = offer.fareValue!;
    final fuelCost = (totalKm / settings.kmPerLiter) * settings.gasPricePerLiter;
    final profit = fare - fuelCost;
    final grossPerKm = fare / totalKm;
    final profitPerKm = profit / totalKm;

    double? profitPerHour;
    if (offer.estimatedMinutes != null && offer.estimatedMinutes! > 0) {
      profitPerHour = profit / (offer.estimatedMinutes! / 60.0);
    }

    final isPartial = offer.isPartial || profitPerHour == null;
    final rating = _rate(
      profitPerKm: profitPerKm,
      profitPerHour: profitPerHour,
      settings: settings,
    );

    final notes = <String>[];
    if (offer.distanceToPassengerKm == null || offer.tripDistanceKm == null) {
      notes.add('cálculo parcial: distância até passageiro/viagem não informada.');
    }
    if (profitPerHour == null) {
      notes.add('cálculo parcial: tempo estimado não informado.');
    }

    return RideAnalysis(
      fareValue: fare,
      distanceToPassengerKm: offer.distanceToPassengerKm,
      tripDistanceKm: offer.tripDistanceKm,
      totalDistanceKm: totalKm,
      estimatedMinutes: offer.estimatedMinutes,
      fuelCost: fuelCost,
      profitAfterFuel: profit,
      grossPerKm: grossPerKm,
      profitPerKm: profitPerKm,
      profitPerHour: profitPerHour,
      rating: rating,
      isPartial: isPartial,
      note: notes.join(' '),
      timestampMs: now,
    );
  }

  /// classifica por km e por hora (quando disponível). limites vêm do usuário.
  /// verde: >= limite em km e (hora >= limite ou hora indisponível).
  /// amarelo: próximo do limite (>= 80%) ou misto.
  /// vermelho: abaixo do aceitável.
  ProfitRating _rate({
    required double profitPerKm,
    required double? profitPerHour,
    required VehicleSettings settings,
  }) {
    final kmLimit = settings.minProfitPerKm;
    final hourLimit = settings.minProfitPerHour;

    final kmRatio = kmLimit > 0 ? profitPerKm / kmLimit : 1.0;
    final hourRatio = (profitPerHour != null && hourLimit > 0)
        ? profitPerHour / hourLimit
        : null;

    final kmGood = kmRatio >= 1.0;
    final kmOk = kmRatio >= 0.8;
    final hourGood = hourRatio == null ? true : hourRatio >= 1.0;
    final hourOk = hourRatio == null ? true : hourRatio >= 0.8;

    if (kmGood && hourGood) return ProfitRating.green;
    if (kmOk && hourOk) return ProfitRating.yellow;
    return ProfitRating.red;
  }
}
