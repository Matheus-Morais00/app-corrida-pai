import 'package:flutter/services.dart';
import '../models/ride_analysis.dart';
import '../models/vehicle_settings.dart';

/// ponte Flutter <-> Kotlin.
/// métodos nativos são implementados em MainActivity/serviços.
class PlatformService {
  static const MethodChannel _ch = MethodChannel('corridacheck/methods');
  static const EventChannel _events = EventChannel('corridacheck/events');

  Stream<Map<dynamic, dynamic>> get events =>
      _events.receiveBroadcastStream().map((e) => Map<dynamic, dynamic>.from(e as Map));

  Future<bool> hasOverlayPermission() async {
    final r = await _ch.invokeMethod<bool>('hasOverlayPermission');
    return r ?? false;
  }

  Future<void> requestOverlayPermission() async {
    await _ch.invokeMethod('requestOverlayPermission');
  }

  Future<bool> hasNotificationPermission() async {
    final r = await _ch.invokeMethod<bool>('hasNotificationPermission');
    return r ?? true; // < Android 13 não precisa
  }

  Future<void> requestNotificationPermission() async {
    await _ch.invokeMethod('requestNotificationPermission');
  }

  Future<bool> startMonitoring(VehicleSettings settings) async {
    final r = await _ch.invokeMethod<bool>('startMonitoring', settings.toMap());
    return r ?? false;
  }

  Future<void> stopMonitoring() async {
    await _ch.invokeMethod('stopMonitoring');
  }

  Future<bool> isMonitoring() async {
    final r = await _ch.invokeMethod<bool>('isMonitoring');
    return r ?? false;
  }

  Future<void> updateSettings(VehicleSettings settings) async {
    await _ch.invokeMethod('updateSettings', settings.toMap());
  }

  /// permite que o nativo peça para salvar uma análise no histórico.
  static RideAnalysis? analysisFromEvent(Map<dynamic, dynamic> event) {
    if (event['type'] != 'analysis') return null;
    final data = event['data'];
    if (data is! Map) return null;
    return RideAnalysis(
      fareValue: _d(data['fareValue']),
      distanceToPassengerKm: _d(data['distanceToPassengerKm']),
      tripDistanceKm: _d(data['tripDistanceKm']),
      totalDistanceKm: _d(data['totalDistanceKm']),
      estimatedMinutes: _i(data['estimatedMinutes']),
      fuelCost: _d(data['fuelCost']),
      profitAfterFuel: _d(data['profitAfterFuel']),
      grossPerKm: _d(data['grossPerKm']),
      profitPerKm: _d(data['profitPerKm']),
      profitPerHour: _d(data['profitPerHour']),
      rating: _rating(data['rating']?.toString()),
      isPartial: data['isPartial'] == true,
      note: (data['note'] ?? '').toString(),
      timestampMs: _i(data['timestampMs']) ?? DateTime.now().millisecondsSinceEpoch,
    );
  }

  static double? _d(dynamic v) {
    if (v is num) return v.toDouble();
    return null;
  }

  static int? _i(dynamic v) {
    if (v is num) return v.toInt();
    return null;
  }

  static ProfitRating _rating(String? n) {
    for (final r in ProfitRating.values) {
      if (r.name == n) return r;
    }
    return ProfitRating.unknown;
  }
}
