class VehicleSettings {
  final double gasPricePerLiter;
  final double kmPerLiter;
  final double minProfitPerKm;
  final double minProfitPerHour;
  final int overlayDurationSeconds;

  const VehicleSettings({
    this.gasPricePerLiter = 6.00,
    this.kmPerLiter = 10.0,
    this.minProfitPerKm = 1.50,
    this.minProfitPerHour = 25.0,
    this.overlayDurationSeconds = 7,
  });

  VehicleSettings copyWith({
    double? gasPricePerLiter,
    double? kmPerLiter,
    double? minProfitPerKm,
    double? minProfitPerHour,
    int? overlayDurationSeconds,
  }) {
    return VehicleSettings(
      gasPricePerLiter: gasPricePerLiter ?? this.gasPricePerLiter,
      kmPerLiter: kmPerLiter ?? this.kmPerLiter,
      minProfitPerKm: minProfitPerKm ?? this.minProfitPerKm,
      minProfitPerHour: minProfitPerHour ?? this.minProfitPerHour,
      overlayDurationSeconds:
          overlayDurationSeconds ?? this.overlayDurationSeconds,
    );
  }

  Map<String, dynamic> toMap() => {
        'gasPricePerLiter': gasPricePerLiter,
        'kmPerLiter': kmPerLiter,
        'minProfitPerKm': minProfitPerKm,
        'minProfitPerHour': minProfitPerHour,
        'overlayDurationSeconds': overlayDurationSeconds,
      };

  factory VehicleSettings.fromMap(Map<String, dynamic> map) {
    double d(String k, double fb) {
      final v = map[k];
      if (v is num) return v.toDouble();
      return fb;
    }

    int i(String k, int fb) {
      final v = map[k];
      if (v is num) return v.toInt();
      return fb;
    }

    const def = VehicleSettings();
    return VehicleSettings(
      gasPricePerLiter: d('gasPricePerLiter', def.gasPricePerLiter),
      kmPerLiter: d('kmPerLiter', def.kmPerLiter),
      minProfitPerKm: d('minProfitPerKm', def.minProfitPerKm),
      minProfitPerHour: d('minProfitPerHour', def.minProfitPerHour),
      overlayDurationSeconds: i('overlayDurationSeconds', def.overlayDurationSeconds),
    );
  }
}
