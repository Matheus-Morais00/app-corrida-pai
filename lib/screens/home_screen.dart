import 'dart:async';
import 'package:flutter/material.dart';
import '../main.dart';
import '../models/vehicle_settings.dart';
import '../services/history_service.dart';
import '../services/platform_service.dart';
import '../services/settings_service.dart';
import '../widgets/status_card.dart';
import 'history_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final _settingsService = SettingsService();
  final _platform = PlatformService();
  final _history = HistoryService();

  VehicleSettings _settings = const VehicleSettings();
  bool _monitoring = false;
  bool _overlayOk = false;
  bool _notifOk = true;
  bool _busy = false;
  StreamSubscription? _sub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _listenEvents();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sub?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshStatus();
  }

  Future<void> _load() async {
    final s = await _settingsService.load();
    if (!mounted) return;
    setState(() => _settings = s);
    await _refreshStatus();
  }

  Future<void> _refreshStatus() async {
    final overlay = await _platform.hasOverlayPermission();
    final notif = await _platform.hasNotificationPermission();
    final mon = await _platform.isMonitoring();
    if (!mounted) return;
    setState(() {
      _overlayOk = overlay;
      _notifOk = notif;
      _monitoring = mon;
    });
  }

  void _listenEvents() {
    _sub = _platform.events.listen((event) async {
      final type = event['type']?.toString();
      if (type == 'monitoring') {
        if (!mounted) return;
        setState(() => _monitoring = event['value'] == true);
      } else if (type == 'analysis') {
        final a = PlatformService.analysisFromEvent(event);
        if (a != null) {
          await _history.insert(a);
        }
      } else if (type == 'error') {
        if (!mounted) return;
        _snack('erro: ${event['message'] ?? 'desconhecido'}', isError: true);
      }
    });
  }

  Future<void> _toggleMonitoring() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (_monitoring) {
        await _platform.stopMonitoring();
        await _refreshStatus();
        return;
      }
      // pedir permissões somente quando necessário
      final notifOk = await _platform.hasNotificationPermission();
      if (!notifOk) {
        await _platform.requestNotificationPermission();
        await Future<void>.delayed(const Duration(milliseconds: 400));
      }
      final overlayOk = await _platform.hasOverlayPermission();
      if (!overlayOk) {
        if (mounted) {
          _snack('conceda a permissão de sobreposição para mostrar a janela flutuante.');
        }
        await _platform.requestOverlayPermission();
        return; // usuário volta e clica iniciar de novo
      }
      // startMonitoring dispara o fluxo oficial de captura de tela (MediaProjection)
      final started = await _platform.startMonitoring(_settings);
      if (!started && mounted) {
        _snack('não foi possível iniciar. verifique as permissões.', isError: true);
      }
      await _refreshStatus();
    } catch (e) {
      if (mounted) _snack('falha ao iniciar: $e', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: isError ? CorridaCheckApp.red : CorridaCheckApp.secondary,
      behavior: SnackBarBehavior.floating,
    ));
  }

  Future<void> _openSettings() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => SettingsScreen(initial: _settings)),
    );
    if (changed == true) {
      final s = await _settingsService.load();
      if (!mounted) return;
      setState(() => _settings = s);
      if (_monitoring) {
        await _platform.updateSettings(s);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final monColor = _monitoring ? CorridaCheckApp.green : CorridaCheckApp.red;
    return Scaffold(
      appBar: AppBar(
        title: const Text('CorridaCheck', style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            icon: const Icon(Icons.history),
            tooltip: 'histórico',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const HistoryScreen()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: 'configurações',
            onPressed: _openSettings,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshStatus,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('assistente de corridas',
                        style: TextStyle(
                            color: CorridaCheckApp.textSecondary, fontSize: 13)),
                    const SizedBox(height: 6),
                    Text(
                      _monitoring ? 'monitoramento ativo' : 'monitoramento parado',
                      style: TextStyle(
                        color: monColor,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'o CorridaCheck analisa ofertas visíveis no Uber Driver e mostra uma recomendação. '
                      'ele não aceita nem recusa corridas.',
                      style: TextStyle(color: CorridaCheckApp.textSecondary, height: 1.35),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _busy ? null : _toggleMonitoring,
                        icon: Icon(_monitoring ? Icons.stop : Icons.play_arrow),
                        label: Text(_monitoring ? 'interromper monitoramento' : 'iniciar monitoramento'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _monitoring ? CorridaCheckApp.red : CorridaCheckApp.green,
                          foregroundColor: Colors.black,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            StatusCard(
              title: 'permissão de sobreposição',
              value: _overlayOk ? 'concedida' : 'necessária para a janela flutuante',
              icon: Icons.layers,
              valueColor: _overlayOk ? CorridaCheckApp.green : CorridaCheckApp.yellow,
            ),
            const SizedBox(height: 8),
            StatusCard(
              title: 'notificações',
              value: _notifOk ? 'concedida' : 'necessária (Android 13+)',
              icon: Icons.notifications,
              valueColor: _notifOk ? CorridaCheckApp.green : CorridaCheckApp.yellow,
            ),
            const SizedBox(height: 8),
            StatusCard(
              title: 'captura de tela',
              value: _monitoring ? 'autorizada na sessão atual' : 'será solicitada ao iniciar',
              icon: Icons.screenshot_monitor,
              valueColor: _monitoring ? CorridaCheckApp.green : CorridaCheckApp.textSecondary,
            ),
            const SizedBox(height: 18),
            const Text('resumo do veículo',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _row('gasolina', 'R\$ ${_settings.gasPricePerLiter.toStringAsFixed(2)} / L'),
                    _row('consumo', '${_settings.kmPerLiter.toStringAsFixed(1)} km/L'),
                    _row('mín. por km', 'R\$ ${_settings.minProfitPerKm.toStringAsFixed(2)}'),
                    _row('mín. por hora', 'R\$ ${_settings.minProfitPerHour.toStringAsFixed(2)}'),
                    _row('janela flutuante', '${_settings.overlayDurationSeconds} s'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: _openSettings,
              icon: const Icon(Icons.tune, color: CorridaCheckApp.textSecondary),
              label: const Text('ajustar configurações',
                  style: TextStyle(color: CorridaCheckApp.textSecondary)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: CorridaCheckApp.textSecondary)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
