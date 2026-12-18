import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../main.dart';
import '../models/vehicle_settings.dart';
import '../services/settings_service.dart';

class SettingsScreen extends StatefulWidget {
  final VehicleSettings initial;
  const SettingsScreen({super.key, required this.initial});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _service = SettingsService();

  late final TextEditingController _gas;
  late final TextEditingController _kmL;
  late final TextEditingController _minKm;
  late final TextEditingController _minHour;
  late final TextEditingController _overlay;

  @override
  void initState() {
    super.initState();
    final s = widget.initial;
    _gas = TextEditingController(text: s.gasPricePerLiter.toStringAsFixed(2));
    _kmL = TextEditingController(text: s.kmPerLiter.toStringAsFixed(2));
    _minKm = TextEditingController(text: s.minProfitPerKm.toStringAsFixed(2));
    _minHour = TextEditingController(text: s.minProfitPerHour.toStringAsFixed(2));
    _overlay = TextEditingController(text: s.overlayDurationSeconds.toString());
  }

  @override
  void dispose() {
    _gas.dispose();
    _kmL.dispose();
    _minKm.dispose();
    _minHour.dispose();
    _overlay.dispose();
    super.dispose();
  }

  double? _parseDouble(String v) => double.tryParse(v.replaceAll(',', '.').trim());
  int? _parseInt(String v) => int.tryParse(v.trim());

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final s = VehicleSettings(
      gasPricePerLiter: _parseDouble(_gas.text)!,
      kmPerLiter: _parseDouble(_kmL.text)!,
      minProfitPerKm: _parseDouble(_minKm.text)!,
      minProfitPerHour: _parseDouble(_minHour.text)!,
      overlayDurationSeconds: _parseInt(_overlay.text)!,
    );
    await _service.save(s);
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('configurações')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('veículo e combustível',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(height: 12),
            _numField(
              controller: _gas,
              label: 'preço da gasolina (R\$/L)',
              hint: 'ex: 6.29',
              validator: (v) {
                final n = _parseDouble(v ?? '');
                if (n == null || n <= 0) return 'informe um valor válido';
                return null;
              },
            ),
            const SizedBox(height: 12),
            _numField(
              controller: _kmL,
              label: 'consumo médio (km/L)',
              hint: 'ex: 10.5',
              validator: (v) {
                final n = _parseDouble(v ?? '');
                if (n == null || n <= 0) return 'informe um consumo válido';
                return null;
              },
            ),
            const SizedBox(height: 24),
            const Text('limites de decisão',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(height: 6),
            const Text(
              'a classificação usa estes limites (configuráveis). verde: acima do mínimo; '
              'amarelo: próximo (>= 80%); vermelho: abaixo.',
              style: TextStyle(color: CorridaCheckApp.textSecondary, height: 1.35),
            ),
            const SizedBox(height: 12),
            _numField(
              controller: _minKm,
              label: 'lucro mínimo por km (R\$)',
              hint: 'ex: 1.50',
              validator: (v) {
                final n = _parseDouble(v ?? '');
                if (n == null || n < 0) return 'valor inválido';
                return null;
              },
            ),
            const SizedBox(height: 12),
            _numField(
              controller: _minHour,
              label: 'lucro mínimo por hora (R\$)',
              hint: 'ex: 25.00',
              validator: (v) {
                final n = _parseDouble(v ?? '');
                if (n == null || n < 0) return 'valor inválido';
                return null;
              },
            ),
            const SizedBox(height: 24),
            const Text('janela flutuante',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(height: 12),
            _numField(
              controller: _overlay,
              label: 'tempo de exibição (segundos)',
              hint: 'entre 5 e 10',
              integer: true,
              validator: (v) {
                final n = _parseInt(v ?? '');
                if (n == null || n < 5 || n > 10) return 'use entre 5 e 10 segundos';
                return null;
              },
            ),
            const SizedBox(height: 28),
            ElevatedButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.save),
              label: const Text('salvar configurações'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _numField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required String? Function(String?) validator,
    bool integer = false,
  }) {
    return TextFormField(
      controller: controller,
      validator: validator,
      keyboardType: TextInputType.numberWithOptions(decimal: !integer),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(integer ? r'[0-9]' : r'[0-9.,]')),
      ],
      decoration: InputDecoration(labelText: label, hintText: hint),
      style: const TextStyle(color: CorridaCheckApp.textPrimary),
    );
  }
}
