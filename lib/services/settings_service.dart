import 'package:shared_preferences/shared_preferences.dart';
import '../models/vehicle_settings.dart';

class SettingsService {
  static const _kGas = 'gasPricePerLiter';
  static const _kKmPerL = 'kmPerLiter';
  static const _kMinKm = 'minProfitPerKm';
  static const _kMinHour = 'minProfitPerHour';
  static const _kOverlay = 'overlayDurationSeconds';

  Future<VehicleSettings> load() async {
    final p = await SharedPreferences.getInstance();
    const def = VehicleSettings();
    return VehicleSettings(
      gasPricePerLiter: p.getDouble(_kGas) ?? def.gasPricePerLiter,
      kmPerLiter: p.getDouble(_kKmPerL) ?? def.kmPerLiter,
      minProfitPerKm: p.getDouble(_kMinKm) ?? def.minProfitPerKm,
      minProfitPerHour: p.getDouble(_kMinHour) ?? def.minProfitPerHour,
      overlayDurationSeconds: p.getInt(_kOverlay) ?? def.overlayDurationSeconds,
    );
  }

  Future<void> save(VehicleSettings s) async {
    final p = await SharedPreferences.getInstance();
    await p.setDouble(_kGas, s.gasPricePerLiter);
    await p.setDouble(_kKmPerL, s.kmPerLiter);
    await p.setDouble(_kMinKm, s.minProfitPerKm);
    await p.setDouble(_kMinHour, s.minProfitPerHour);
    await p.setInt(_kOverlay, s.overlayDurationSeconds);
  }
}
