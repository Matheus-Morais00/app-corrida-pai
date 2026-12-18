class RideOffer {
  final double? fareValue; // valor da corrida (R$)
  final double? distanceToPassengerKm; // até o passageiro
  final double? tripDistanceKm; // distância da viagem
  final int? estimatedMinutes; // tempo estimado
  final String rawText;

  const RideOffer({
    this.fareValue,
    this.distanceToPassengerKm,
    this.tripDistanceKm,
    this.estimatedMinutes,
    this.rawText = '',
  });

  /// distância total considerada no custo (passageiro + viagem) quando ambas existem.
  /// se só uma existir, usa a disponível e marca cálculo como parcial.
  double? get totalDistanceKm {
    if (distanceToPassengerKm != null && tripDistanceKm != null) {
      return distanceToPassengerKm! + tripDistanceKm!;
    }
    if (tripDistanceKm != null) return tripDistanceKm;
    if (distanceToPassengerKm != null) return distanceToPassengerKm;
    return null;
  }

  bool get isPartial =>
      fareValue == null ||
      estimatedMinutes == null ||
      (distanceToPassengerKm == null || tripDistanceKm == null) ||
      totalDistanceKm == null;

  bool get hasMinimumForCalculation =>
      fareValue != null && totalDistanceKm != null && totalDistanceKm! > 0;

  factory RideOffer.fromMap(Map<dynamic, dynamic> map) {
    double? d(String k) {
      final v = map[k];
      if (v is num) return v.toDouble();
      if (v is String) return double.tryParse(v.replaceAll(',', '.'));
      return null;
    }

    int? i(String k) {
      final v = map[k];
      if (v is num) return v.toInt();
      if (v is String) return int.tryParse(v);
      return null;
    }

    return RideOffer(
      fareValue: d('fareValue'),
      distanceToPassengerKm: d('distanceToPassengerKm'),
      tripDistanceKm: d('tripDistanceKm'),
      estimatedMinutes: i('estimatedMinutes'),
      rawText: (map['rawText'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toMap() => {
        'fareValue': fareValue,
        'distanceToPassengerKm': distanceToPassengerKm,
        'tripDistanceKm': tripDistanceKm,
        'estimatedMinutes': estimatedMinutes,
        'rawText': rawText,
      };
}
