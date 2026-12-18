enum ProfitRating { green, yellow, red, unknown }

class RideAnalysis {
  final double? fareValue;
  final double? distanceToPassengerKm;
  final double? tripDistanceKm;
  final double? totalDistanceKm;
  final int? estimatedMinutes;
  final double? fuelCost;
  final double? profitAfterFuel;
  final double? grossPerKm;
  final double? profitPerKm;
  final double? profitPerHour;
  final ProfitRating rating;
  final bool isPartial;
  final String note;
  final int timestampMs;

  const RideAnalysis({
    this.fareValue,
    this.distanceToPassengerKm,
    this.tripDistanceKm,
    this.totalDistanceKm,
    this.estimatedMinutes,
    this.fuelCost,
    this.profitAfterFuel,
    this.grossPerKm,
    this.profitPerKm,
    this.profitPerHour,
    this.rating = ProfitRating.unknown,
    this.isPartial = true,
    this.note = '',
    this.timestampMs = 0,
  });

  Map<String, dynamic> toMap() => {
        'fareValue': fareValue,
        'distanceToPassengerKm': distanceToPassengerKm,
        'tripDistanceKm': tripDistanceKm,
        'totalDistanceKm': totalDistanceKm,
        'estimatedMinutes': estimatedMinutes,
        'fuelCost': fuelCost,
        'profitAfterFuel': profitAfterFuel,
        'grossPerKm': grossPerKm,
        'profitPerKm': profitPerKm,
        'profitPerHour': profitPerHour,
        'rating': rating.name,
        'isPartial': isPartial ? 1 : 0,
        'note': note,
        'timestampMs': timestampMs,
      };

  factory RideAnalysis.fromDb(Map<String, dynamic> m) {
    double? d(String k) {
      final v = m[k];
      if (v is num) return v.toDouble();
      return null;
    }

    int? i(String k) {
      final v = m[k];
      if (v is num) return v.toInt();
      return null;
    }

    final r = m['rating']?.toString() ?? 'unknown';
    return RideAnalysis(
      fareValue: d('fareValue'),
      distanceToPassengerKm: d('distanceToPassengerKm'),
      tripDistanceKm: d('tripDistanceKm'),
      totalDistanceKm: d('totalDistanceKm'),
      estimatedMinutes: i('estimatedMinutes'),
      fuelCost: d('fuelCost'),
      profitAfterFuel: d('profitAfterFuel'),
      grossPerKm: d('grossPerKm'),
      profitPerKm: d('profitPerKm'),
      profitPerHour: d('profitPerHour'),
      rating: ProfitRating.values.firstWhere(
        (e) => e.name == r,
        orElse: () => ProfitRating.unknown,
      ),
      isPartial: (m['isPartial'] ?? 1) == 1,
      note: (m['note'] ?? '').toString(),
      timestampMs: i('timestampMs') ?? 0,
    );
  }
}
