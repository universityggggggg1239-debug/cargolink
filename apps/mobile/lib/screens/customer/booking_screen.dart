import 'dart:async';

import 'package:cargolink_core/cargolink_core.dart';
import 'package:cargolink_data/cargolink_data.dart';
import 'package:flutter/material.dart';

import '../../app.dart';
import '../shared/address_search_field.dart';
import 'ar_measure_screen.dart';

/// Opens the AR measuring screen for one item; null when the customer gives up.
typedef MeasureItem = Future<CargoSize?> Function(BuildContext context, String itemName);

Future<CargoSize?> _openArMeasure(BuildContext context, String itemName) =>
    Navigator.of(context).push<CargoSize>(MaterialPageRoute(builder: (_) => ArMeasureScreen(itemName: itemName)));

/// "Book a Shipment": 1. Route, 2. Cargo, 3. Delivery mode, estimate, send to admin.
class BookingScreen extends StatefulWidget {
  const BookingScreen({super.key, required this.me, this.pricing, this.measure = _openArMeasure});

  final AppUser me;

  /// The admin's rates (defaults to Firestore). Tests pass their own stream.
  final Stream<PricingConfig>? pricing;

  /// Opens AR measuring (tests pass a fake).
  final MeasureItem measure;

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
    _pricingSub = (widget.pricing ?? PricingRepository.instance.watch()).listen(
      (c) => setState(() => _pricing = c),
      onError: (_) {}, // keep the default rates if offline
    );
  }

  final _pickup = TextEditingController();
  final _drop = TextEditingController();

  /// Set when the address was picked from the suggestions (has coordinates).
  Place? _pickupPlace;
  Place? _dropPlace;

  /// Road distance between the picked places; null until both are picked.
  RouteDistance? _distance;
  bool _measuring = false;
  int _distanceRequest = 0;

  /// Used when the customer typed addresses without picking suggestions.
  static const _fallbackKm = {RouteType.intraCity: 12.0, RouteType.interCity: 180.0};

  /// Inter-city when the trip is longer than this.
  static const _interCityKm = 60.0;

  Future<void> _measure() async {
    final a = _pickupPlace, b = _dropPlace;
    if (a == null || b == null) {
      setState(() => _distance = null);
      return;
    }
    final id = ++_distanceRequest;
    setState(() => _measuring = true);
    final d = await GeoService.instance.distance(a, b);
    if (!mounted || id != _distanceRequest) return;
    setState(() {
      _measuring = false;
      _distance = d;
      if (d != null) _route = d.km > _interCityKm ? RouteType.interCity : RouteType.intraCity;
    });
  }

  /// One form per cargo item; the customer can add several.
  final List<_ItemForm> _items = [_ItemForm()];

  /// Most items one booking may have.
  static const _maxItems = 10;

  @override
  void dispose() {
    _pricingSub?.cancel();
    _pickup.dispose();
    _drop.dispose();
    for (final i in _items) {
      i.dispose();
    }
    super.dispose();
  }

  /// Road distance when both addresses were picked, otherwise a typical distance for the route type.
  double get _distanceKm => _distance?.km.roundToDouble() ?? _fallbackKm[_route]!;

  List<CargoItem> get _cargo => [for (final i in _items) i.item];

  void _addItem() => setState(() => _items.add(_ItemForm()));

  void _removeItem(_ItemForm f) => setState(() {
        _items.remove(f);
        f.dispose();
      });

  /// AR measuring for one item: fills its L × W × H when the customer accepts the size.
  Future<void> _measureWithAr(_ItemForm f) async {
    final size = await widget.measure(context, f.name.text.trim());
    if (size == null || !mounted || !_items.contains(f)) return;
    setState(() => f.applyArSize(size));
    showMessage(context, 'Size filled in from AR: ${f.item.sizeLabel}. Check it before sending.');
  }

  Future<void> _send(PriceQuote q) async {
    final cargo = _cargo;
    if (_pickup.text.trim().isEmpty || _drop.text.trim().isEmpty) {
      showMessage(context, 'Please fill in the pickup and drop-off addresses.');
      return;
    }
    for (final (n, c) in cargo.indexed) {
      if (c.name.isEmpty || c.volumeCm3 <= 0 || c.weightKg <= 0) {
        showMessage(context, 'Please fill in the name, size and weight of item ${n + 1}.');
        return;
      }
    }
    setState(() => _sending = true);
    try {
      final code = await BookingRepository.instance.create(Booking(
        id: '',
        code: '',
        customerId: widget.me.uid,
        customerName: widget.me.name,
        routeType: _route,
        pickup: _pickupPlace ?? Place(address: _pickup.text.trim()),
        drop: _dropPlace ?? Place(address: _drop.text.trim()),
        distanceKm: _distanceKm,
        items: cargo,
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
    final quote = PricingEngine.quote(items: _cargo, distanceKm: _distanceKm, routeType: _route, config: _pricing);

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
              AddressSearchField(
                controller: _pickup,
                hint: 'Pickup address',
                icon: Icons.trip_origin,
                picked: _pickupPlace != null,
                onPicked: (s) {
                  setState(() => _pickupPlace = s.toPlace());
                  _measure();
                },
                onEdited: () {
                  if (_pickupPlace != null) setState(() => _pickupPlace = _distance = null);
                },
              ),
              const SizedBox(height: 10),
              AddressSearchField(
                controller: _drop,
                hint: 'Drop-off address',
                icon: Icons.location_on_outlined,
                picked: _dropPlace != null,
                onPicked: (s) {
                  setState(() => _dropPlace = s.toPlace());
                  _measure();
                },
                onEdited: () {
                  if (_dropPlace != null) setState(() => _dropPlace = _distance = null);
                },
              ),
              const SizedBox(height: 10),
              _DistanceNote(
                measuring: _measuring,
                distance: _distance,
                km: _distanceKm,
                bothPicked: _pickupPlace != null && _dropPlace != null,
              ),
            ]),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: '2. Cargo',
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (n, f) in _items.indexed) ...[
                if (n > 0) const Divider(height: 28),
                _ItemFields(
                  key: ObjectKey(f),
                  form: f,
                  number: n + 1,
                  showNumber: _items.length > 1,
                  onChanged: () => setState(() {}),
                  onRemove: _items.length > 1 ? () => _removeItem(f) : null,
                  onMeasure: () => _measureWithAr(f),
                ),
              ],
              const SizedBox(height: 6),
              if (_items.length < _maxItems)
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
                  onPressed: _addItem,
                  icon: const Icon(Icons.add),
                  label: const Text('Add another item'),
                ),
              if (_items.length > 1)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    '${_items.length} items · '
                    '${_cargo.fold<double>(0, (s, i) => s + i.totalWeightKg).toStringAsFixed(0)} kg in total',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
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

/// Explains where the distance in the price comes from.
class _DistanceNote extends StatelessWidget {
  const _DistanceNote({required this.measuring, required this.distance, required this.km, required this.bothPicked});

  final bool measuring;
  final RouteDistance? distance;
  final double km;
  final bool bothPicked;

  @override
  Widget build(BuildContext context) {
    final (IconData icon, Color color, String text) = measuring
        ? (Icons.route, AppColors.textSecondary, 'Measuring the road distance…')
        : distance == null
            ? (
                Icons.info_outline,
                AppColors.textSecondary,
                bothPicked
                    ? 'Could not measure the distance. Using ${km.toStringAsFixed(0)} km for the estimate.'
                    : 'Pick both addresses from the list for the exact distance '
                        '(using ${km.toStringAsFixed(0)} km for now).'
              )
            : distance!.byRoad
                ? (Icons.route, AppColors.successText, 'Road distance: ${km.toStringAsFixed(0)} km')
                : (Icons.route, AppColors.pendingText, 'About ${km.toStringAsFixed(0)} km (straight-line estimate)');
    return Row(children: [
      Icon(icon, size: 16, color: color),
      const SizedBox(width: 6),
      Expanded(child: Text(text, style: TextStyle(fontSize: 12.5, color: color))),
    ]);
  }
}

/// The text fields of one cargo item.
class _ItemForm {
  final name = TextEditingController();
  final l = TextEditingController();
  final w = TextEditingController();
  final h = TextEditingController();
  final kg = TextEditingController();
  int quantity = 1;

  /// The size the AR screen gave, while the L/W/H fields still show it.
  CargoSize? arSize;

  static double _num(TextEditingController c) => double.tryParse(c.text.trim()) ?? 0;

  static String _cm(double v) => v.toStringAsFixed(0);

  void applyArSize(CargoSize s) {
    l.text = _cm(s.lengthCm);
    w.text = _cm(s.widthCm);
    h.text = _cm(s.heightCm);
    arSize = s;
  }

  /// True while the customer has not changed the AR size by hand.
  bool get measuredByAR {
    final s = arSize;
    return s != null && _num(l) == s.lengthCm && _num(w) == s.widthCm && _num(h) == s.heightCm;
  }

  CargoItem get item => CargoItem(
        name: name.text.trim(),
        lengthCm: _num(l),
        widthCm: _num(w),
        heightCm: _num(h),
        weightKg: _num(kg),
        quantity: quantity,
        measuredByAR: measuredByAR,
      );

  void dispose() {
    for (final c in [name, l, w, h, kg]) {
      c.dispose();
    }
  }
}

/// Name, L × W × H, weight per piece and how many pieces.
class _ItemFields extends StatelessWidget {
  const _ItemFields({
    super.key,
    required this.form,
    required this.number,
    required this.showNumber,
    required this.onChanged,
    this.onRemove,
    required this.onMeasure,
  });

  final _ItemForm form;
  final int number;
  final bool showNumber;
  final VoidCallback onChanged;
  final VoidCallback? onRemove;
  final VoidCallback onMeasure;

  Widget _num(TextEditingController c, String hint) => AppTextField(
        controller: c,
        hint: hint,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textAlign: TextAlign.center,
        onChanged: (_) => onChanged(),
      );

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (showNumber)
        Row(children: [
          Text('Item $number', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          const Spacer(),
          if (onRemove != null)
            IconButton(
              tooltip: 'Remove item $number',
              visualDensity: VisualDensity.compact,
              onPressed: onRemove,
              icon: const Icon(Icons.delete_outline, color: AppColors.dangerText),
            ),
        ]),
      AppTextField(
        controller: form.name,
        hint: number == 1 ? 'Item name, e.g. Sofa set' : 'Item name, e.g. Boxes',
        onChanged: (_) => onChanged(),
      ),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: _num(form.l, 'L cm')),
        const SizedBox(width: 8),
        Expanded(child: _num(form.w, 'W cm')),
        const SizedBox(width: 8),
        Expanded(child: _num(form.h, 'H cm')),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(
          child: AppTextField(
            controller: form.kg,
            hint: 'Weight per piece (kg)',
            prefixIcon: Icons.scale_outlined,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => onChanged(),
          ),
        ),
        const SizedBox(width: 8),
        _QuantityStepper(
          value: form.quantity,
          onChanged: (q) {
            form.quantity = q;
            onChanged();
          },
        ),
      ]),
      Row(children: [
        TextButton.icon(
          style: TextButton.styleFrom(padding: EdgeInsets.zero),
          onPressed: onMeasure,
          icon: const Icon(Icons.view_in_ar_outlined, size: 20),
          label: Text(
            form.measuredByAR ? 'Measure again with AR' : 'Scan with AR',
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
          ),
        ),
        const Spacer(),
        if (form.measuredByAR)
          const Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.check_circle, size: 16, color: AppColors.successText),
            SizedBox(width: 4),
            Text('Measured with AR', style: TextStyle(fontSize: 12.5, color: AppColors.successText)),
          ]),
      ]),
    ]);
  }
}

class _QuantityStepper extends StatelessWidget {
  const _QuantityStepper({required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(color: AppColors.inputFill, borderRadius: BorderRadius.circular(12)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(
          tooltip: 'Fewer',
          visualDensity: VisualDensity.compact,
          onPressed: value > 1 ? () => onChanged(value - 1) : null,
          icon: const Icon(Icons.remove),
        ),
        Text('× $value', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        IconButton(
          tooltip: 'More',
          visualDensity: VisualDensity.compact,
          onPressed: value < 99 ? () => onChanged(value + 1) : null,
          icon: const Icon(Icons.add),
        ),
      ]),
    );
  }
}
