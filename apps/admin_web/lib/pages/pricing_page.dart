import 'package:cargolink_core/cargolink_core.dart';
import 'package:cargolink_data/cargolink_data.dart';
import 'package:flutter/material.dart';

import '../admin_store.dart';

/// Lets the admin edit the price formula's rates (saved to `config/pricing` later).
class PricingPage extends StatefulWidget {
  const PricingPage({super.key, required this.store});

  final AdminStore store;

  @override
  State<PricingPage> createState() => _PricingPageState();
}

class _PricingPageState extends State<PricingPage> {
  late final _perKg = _ctl(widget.store.pricing.perKg);
  late final _helperFee = _ctl(widget.store.pricing.helperFee);
  late final _interCity = _ctl(widget.store.pricing.interCityMultiplier);
  late final _saverFloor = _ctl(widget.store.pricing.saverFloor);
  late final _minFare = _ctl(widget.store.pricing.minFare);
  late final Map<VehicleType, (TextEditingController, TextEditingController)> _rates = {
    for (final v in widget.store.pricing.vehicles) v.type: (_ctl(v.baseFare), _ctl(v.perKm)),
  };

  TextEditingController _ctl(double v) =>
      TextEditingController(text: v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString());

  double _val(TextEditingController c, double fallback) => double.tryParse(c.text.trim()) ?? fallback;

  @override
  void dispose() {
    for (final c in [_perKg, _helperFee, _interCity, _saverFloor, _minFare]) {
      c.dispose();
    }
    for (final r in _rates.values) {
      r.$1.dispose();
      r.$2.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final p = widget.store.pricing;
    final updated = p.copyWith(
      perKg: _val(_perKg, p.perKg),
      helperFee: _val(_helperFee, p.helperFee),
      interCityMultiplier: _val(_interCity, p.interCityMultiplier),
      saverFloor: _val(_saverFloor, p.saverFloor).clamp(0, 1).toDouble(),
      minFare: _val(_minFare, p.minFare),
      vehicles: [
        for (final v in p.vehicles)
          v.copyWith(baseFare: _val(_rates[v.type]!.$1, v.baseFare), perKm: _val(_rates[v.type]!.$2, v.perKm)),
      ],
    );
    String msg;
    try {
      await widget.store.savePricing(updated);
      msg = 'Pricing saved. New bookings use these rates.';
    } catch (e) {
      msg = AuthRepository.friendlyError(e);
    }
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Widget _field(String label, TextEditingController c) => SizedBox(
        width: 200,
        child: AppTextField(label: label, controller: c, keyboardType: TextInputType.number),
      );

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        SectionCard(
          title: 'General rates',
          padding: const EdgeInsets.all(18),
          child: Wrap(spacing: 16, runSpacing: 16, children: [
            _field('PKR per kg', _perKg),
            _field('Helper fee (PKR)', _helperFee),
            _field('Inter-city multiplier', _interCity),
            _field('Saver floor (0–1)', _saverFloor),
            _field('Minimum fare (PKR)', _minFare),
          ]),
        ),
        const SizedBox(height: 14),
        SectionCard(
          title: 'Vehicles',
          padding: const EdgeInsets.all(18),
          child: Column(children: [
            for (final v in widget.store.pricing.vehicles)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(children: [
                  SizedBox(
                    width: 220,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(v.type.label, style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text('up to ${v.maxKg.toStringAsFixed(0)} kg · ${v.maxVolumeM3} m³',
                          style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                    ]),
                  ),
                  _field('Base fare', _rates[v.type]!.$1),
                  const SizedBox(width: 16),
                  _field('Per km', _rates[v.type]!.$2),
                ]),
              ),
          ]),
        ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(width: 220, child: PrimaryButton(label: 'Save pricing', onPressed: _save)),
        ),
        const SizedBox(height: 10),
        const Text(
          'Formula: express = (base fare + km × per km + chargeable kg × per kg + helpers × helper fee) '
          '× inter-city multiplier;  saver = express × (floor + (1 − floor) × share of vehicle used). '
          'Chargeable kg = max(real kg, L×W×H cm ÷ 5000).',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
      ],
    );
  }
}
