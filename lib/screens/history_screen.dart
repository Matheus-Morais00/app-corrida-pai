import 'package:flutter/material.dart';
import '../main.dart';
import '../models/ride_analysis.dart';
import '../services/history_service.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _service = HistoryService();
  late Future<List<RideAnalysis>> _future;

  @override
  void initState() {
    super.initState();
    _future = _service.list();
  }

  void _reload() => setState(() => _future = _service.list());

  Color _color(ProfitRating r) {
    switch (r) {
      case ProfitRating.green:
        return CorridaCheckApp.green;
      case ProfitRating.yellow:
        return CorridaCheckApp.yellow;
      case ProfitRating.red:
        return CorridaCheckApp.red;
      case ProfitRating.unknown:
        return CorridaCheckApp.textSecondary;
    }
  }

  String _label(ProfitRating r) {
    switch (r) {
      case ProfitRating.green:
        return 'boa';
      case ProfitRating.yellow:
        return 'razoável';
      case ProfitRating.red:
        return 'fraca';
      case ProfitRating.unknown:
        return 'indefinida';
    }
  }

  String _money(double? v) => v == null ? '—' : 'R\$ ${v.toStringAsFixed(2)}';
  String _km(double? v) => v == null ? '—' : '${v.toStringAsFixed(1)} km';

  String _fmtTime(int ms) {
    if (ms <= 0) return '';
    final dt = DateTime.fromMillisecondsSinceEpoch(ms);
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(dt.day)}/${two(dt.month)} ${two(dt.hour)}:${two(dt.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('histórico'),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: 'limpar',
            onPressed: () async {
              await _service.clear();
              _reload();
            },
          ),
        ],
      ),
      body: FutureBuilder<List<RideAnalysis>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final items = snap.data ?? const [];
          if (items.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'nenhuma oferta analisada ainda.\nquando o monitoramento identificar uma oferta, ela aparecerá aqui.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: CorridaCheckApp.textSecondary, height: 1.4),
                ),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final a = items[i];
              final c = _color(a.rating);
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(color: c, shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 8),
                          Text(_label(a.rating),
                              style: TextStyle(color: c, fontWeight: FontWeight.w700)),
                          const Spacer(),
                          Text(_fmtTime(a.timestampMs),
                              style: const TextStyle(
                                  color: CorridaCheckApp.textSecondary, fontSize: 12)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 16,
                        runSpacing: 8,
                        children: [
                          _kv('valor', _money(a.fareValue)),
                          _kv('distância', _km(a.totalDistanceKm)),
                          _kv('combustível', _money(a.fuelCost)),
                          _kv('lucro', _money(a.profitAfterFuel)),
                          _kv('R\$/km', a.profitPerKm == null ? '—' : _money(a.profitPerKm)),
                        ],
                      ),
                      if (a.isPartial)
                        const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: Text('cálculo parcial',
                              style: TextStyle(
                                  color: CorridaCheckApp.textSecondary, fontSize: 12)),
                        ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _kv(String k, String v) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(k, style: const TextStyle(color: CorridaCheckApp.textSecondary, fontSize: 12)),
        const SizedBox(height: 2),
        Text(v, style: const TextStyle(fontWeight: FontWeight.w600)),
      ],
    );
  }
}
