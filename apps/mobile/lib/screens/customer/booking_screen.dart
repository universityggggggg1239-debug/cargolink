import 'dart:async';

import 'package:cargolink_core/cargolink_core.dart';
import 'package:cargolink_data/cargolink_data.dart';
import 'package:flutter/material.dart';

import '../../app.dart';

/// "Book a Shipment": 1. Route, 2. Cargo, 3. Delivery mode, estimate, send to admin.
class BookingScreen extends StatefulWidget {
  const BookingScreen({super.key, required this.me});

  final AppUser me;

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  RouteType _route = RouteType.intraCity;
  DeliveryMode _mode = DeliveryMode.express;
  bool _sending = false;

  /// The admin's current rates (from `config/pricing`); defaults until loaded.
  PricingConfig _pricing = PricingConfig.defaults;
  StreamSubscription<PricingConfig>? _pricingSub;

  @override
  void initState() {
    super.initState();
    _pricingSub = PricingRepository.instance.watch().listen(
          (c) => setState(() => _pricing = c),
          onError: (_) {}, // keep the default rates if offline
        );
  }

  final _pickup = TextEditingController(text: 'Gulberg, Lahore');
  final _drop = TextEditingController(text: 'DHA, Lahore');
  final _item = TextEditingController(text: 'Sofa set');
  final _l = TextEditingController(text: '120');
  final _w = TextEditingController(text: '80');
  final _h = TextEditingController(text: '70');
  final _kg = TextEditingController(text: '60');

  @override
  void dispose() {
    _pricingSub?.cancel();
    for (final c in [_pickup, _drop, _item, _l, _w, _h, _kg]) {
      c.dispose();
    }
    super.dispose();
  }

  double _num(TextEditingController c) => double.tryParse(c.text.trim()) ?? 0;

  /// DEMO distance until OSRM routing is connected (week 3–4).
  double get _distanceKm => _route == RouteType.intraCity ? 12 : 180;

  CargoItem get _cargo => CargoItem(
        name: _item.text.trim(),
        lengthCm: _num(_l),
        widthCm: _num(_w),
        heightCm: _num(_h),
        weightKg: _num(_kg),
      );

  Widget _sizeField(TextEditingController c, String hint) => AppTextField(
        controller: c,
        hint: hint,
        keyboardType: TextInputType.number,
        textAlign: TextAlign.center,
        onChanged: (_) => setState(() {}),
      );

  Future<void> _send(PriceQuote q) async {
    final cargo = _cargo;
    if (_pickup.text.trim().isEmpty ||
        _drop.text.trim().isEmpty ||
        cargo.name.isEmpty ||
        cargo.volumeCm3 <= 0 ||
        cargo.weightKg <= 0) {
      showMessage(context, 'Please fill in the route, item name, size and weight.');
      return;
    }
    setState(() => _sending = true);
    try {
      final code = await BookingRepository.instance.create(Booking(
        id: '',
        code: '',
        customerId: widget.me.uid,
        customerName: widget.me.name,
        routeType: _route,
        pickup: Place(address: _pickup.text.trim()),
        drop: Place(address: _drop.text.trim()),
        distanceKm: _distanceKm,
        items: [cargo],
        mode: _mode,
        priceSaver: q.saverPrice,
        priceExpress: q.expressPrice,
        status: BookingStatus.pending,
        createdAt: DateTime.now(),
        qrToken: '',
        suggestedVehicle: q.vehicle.type,
        suggestedHelpers: q.helpers,
        overloadWarning: q.overloaded,
      ));
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text('Request $code sent'),
          content: Text('Your ${_mode.label} request (${formatPkr(q.priceFor(_mode))}) was sent to the admin. '
              'Its status updates on your home screen.'),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showMessage(context, AuthRepository.friendlyError(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final quote =
        PricingEngine.quote(items: [_cargo], distanceKm: _distanceKm, routeType: _route, config: _pricing);

    return Scaffold(
      appBar: AppBar(
        title: const Row(children: [
          Icon(Icons.inventory_2_outlined, size: 22),
          SizedBox(width: 8),
          Text('Book a Shipment'),
        ]),
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          SectionCard(
            title: '1. Route',
            child: Column(children: [
              SegmentedToggle(
                options: [for (final r in RouteType.values) r.label],
                selectedIndex: _route.index,
                onChanged: (i) => setState(() => _route = RouteType.values[i]),
              ),
              const SizedBox(height: 10),
              AppTextField(controller: _pickup, hint: 'Pickup address', prefixIcon: Icons.trip_origin),
              const SizedBox(height: 10),
              AppTextField(controller: _drop, hint: 'Drop-off address', prefixIcon: Icons.location_on_outlined),
            ]),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: '2. Cargo',
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              AppTextField(controller: _item, hint: 'Item name, e.g. Sofa set'),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: _sizeField(_l, 'L cm')),
                const SizedBox(width: 8),
                Expanded(child: _sizeField(_w, 'W cm')),
                const SizedBox(width: 8),
                Expanded(child: _sizeField(_h, 'H cm')),
              ]),
              const SizedBox(height: 10),
              AppTextField(
                controller: _kg,
                hint: 'Weight (kg)',
                prefixIcon: Icons.scale_outlined,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('AR measurement (ARCore) is added in week 11.')),
                ),
                icon: const Icon(Icons.view_in_ar_outlined, size: 20),
                label: const Text('Scan with AR', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: '3. Delivery mode',
            child: Column(children: [
              for (final m in DeliveryMode.values) ...[
                ModeOptionTile(
                  label: m.label,
                  subtitle: m.subtitle,
                  price: quote.priceFor(m),
                  selected: _mode == m,
                  onTap: () => setState(() => _mode = m),
                ),
                if (m != DeliveryMode.values.last) const SizedBox(height: 8),
              ],
              const SizedBox(height: 10),
              _QuoteInfo(quote: quote, distanceKm: _distanceKm),
            ]),
          ),
          const SizedBox(height: 12),
          PriceCard(amount: quote.priceFor(_mode), footnote: 'Final price is confirmed by the admin.'),
          const SizedBox(height: 12),
          PrimaryButton(label: 'Send request to admin', loading: _sending, onPressed: () => _send(quote)),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _QuoteInfo extends StatelessWidget {
  const _QuoteInfo({required this.quote, required this.distanceKm});

  final PriceQuote quote;
  final double distanceKm;

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(fontSize: 12.5, color: AppColors.textSecondary);
    final helpers = quote.helpers == 1 ? '1 helper' : '${quote.helpers} helpers';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Icon(Icons.local_shipping_outlined, size: 16, color: AppColors.textSecondary),
        const SizedBox(width: 6),
        Expanded(
          child: Text('${quote.vehicle.type.label} · $helpers · ${distanceKm.toStringAsFixed(0)} km', style: style),
        ),
      ]),
      if (quote.overloaded)
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Row(children: [
            Icon(Icons.warning_amber_rounded, size: 16, color: AppColors.dangerText),
            SizedBox(width: 6),
            Expanded(
              child: Text('This load is more than our largest vehicle can carry. The admin will contact you.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.dangerText)),
            ),
          ]),
        ),
    ]);
  }
}
