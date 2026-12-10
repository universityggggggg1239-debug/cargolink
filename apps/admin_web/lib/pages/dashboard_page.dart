import 'dart:math' as math;

import 'package:cargolink_core/cargolink_core.dart';
import 'package:flutter/material.dart';

import '../admin_store.dart';
import '../widgets/booking_detail_drawer.dart';

/// Admin overview: KPIs, charts, what needs attention, team on duty and latest requests.
class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key, required this.store, this.onOpenRequests, this.onOpenDrivers});

  final AdminStore store;

  /// Opens the Requests page with a status filter (null = All).
  final ValueChanged<BookingStatus?>? onOpenRequests;
  final VoidCallback? onOpenDrivers;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  int _days = 7;
  bool _showRevenue = false;

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final openRequests = widget.onOpenRequests ?? (_) {};
    final openDrivers = widget.onOpenDrivers ?? () {};

    final kpis = [
      _Kpi('${store.countBy(BookingStatus.pending)}', 'New requests', Icons.inbox_outlined, AppColors.pendingText,
          () => openRequests(BookingStatus.pending)),
      _Kpi('${store.activeTrips}', 'Active trips', Icons.local_shipping_outlined, AppColors.infoText,
          () => openRequests(BookingStatus.assigned)),
      _Kpi('${store.countBy(BookingStatus.delivered)}', 'Delivered', Icons.task_alt, AppColors.successText,
          () => openRequests(BookingStatus.delivered)),
      _Kpi(formatThousands(store.revenue), 'Revenue (PKR)', Icons.payments_outlined, AppColors.orange, null),
      _Kpi(formatThousands(store.avgOrderValue), 'Avg order (PKR)', Icons.receipt_long_outlined, AppColors.navy,
          null),
      _Kpi('${store.pendingStaff}', 'Staff to verify', Icons.verified_user_outlined, AppColors.dangerText,
          openDrivers),
    ];

    final series = store.daily(_days);
    final chart = SectionCard(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text('${_showRevenue ? 'Revenue' : 'Shipments'} ${_days == 7 ? 'this week' : 'last 30 days'}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          ),
          _Toggle(
            options: const ['Shipments', 'Revenue'],
            selected: _showRevenue ? 1 : 0,
            onChanged: (i) => setState(() => _showRevenue = i == 1),
          ),
          const SizedBox(width: 8),
          _Toggle(
            options: const ['7 days', '30 days'],
            selected: _days == 7 ? 0 : 1,
            onChanged: (i) => setState(() => _days = i == 0 ? 7 : 30),
          ),
        ]),
        const SizedBox(height: 16),
        SizedBox(
          height: 240,
          child: _BarChart(
            values: _showRevenue ? series.revenue : [for (final c in series.counts) c.toDouble()],
            labels: series.labels,
            tooltip: (v) => _showRevenue ? formatPkr(v) : '${v.round()} shipments',
            color: _showRevenue ? AppColors.navy : AppColors.orange,
          ),
        ),
      ]),
    );

    final attention = _AttentionCard(
      items: store.needsAttention(),
      loaded: store.bookingsLoaded,
      onTap: (item) =>
          item.target == AttentionTarget.drivers ? openDrivers() : openRequests(item.filter),
    );

    final pipeline = SectionCard(
      title: 'Booking pipeline',
      padding: const EdgeInsets.all(16),
      child: _Pipeline(stages: store.pipeline, onTap: openRequests),
    );

    final split = store.modeSplit;
    final route = store.routeSplit;
    final mix = SectionCard(
      title: 'Booking mix',
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _SplitBar(
          title: 'Delivery mode',
          left: ('Saver', split.saver, AppColors.orange),
          right: ('Express', split.express, AppColors.navy),
        ),
        const SizedBox(height: 6),
        Text('Revenue: Saver ${formatPkr(split.saverRevenue)} · Express ${formatPkr(split.expressRevenue)}',
            style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
        const SizedBox(height: 18),
        _SplitBar(
          title: 'Route',
          left: ('Intra-city', route.intra, AppColors.infoText),
          right: ('Inter-city', route.inter, AppColors.successText),
        ),
      ]),
    );

    final vehicles = SectionCard(
      title: 'Vehicle demand',
      padding: const EdgeInsets.all(16),
      child: _VehicleBars(rows: store.vehicleDemand),
    );

    final team = _TeamCard(
      online: store.onlineStaff,
      verifiedDrivers: store.verifiedDriverList.length,
      verifiedHelpers: store.verifiedHelperList.length,
    );

    final latest = SectionCard(
      title: 'Latest requests',
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        if (!store.bookingsLoaded)
          const Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator())
        else if (store.bookings.isEmpty)
          const _Empty('No bookings yet. Customers book from the CargoLink mobile app.'),
        for (final b in store.bookings.take(6))
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => showBookingDetail(context, b),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${b.code} ${b.customerName}', style: const TextStyle(fontSize: 15)),
                    Text('${b.mode.label} · ${formatPkr(b.price)}',
                        style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                  ]),
                ),
                StatusChip(b.status),
              ]),
            ),
          ),
      ]),
    );

    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth - 40;
      final perRow = w >= 1150 ? 6 : (w >= 700 ? 3 : 2);
      final tileW = (w - (perRow - 1) * 14) / perRow;
      final wide = w >= 950;

      Widget row(List<Widget> children, List<int> flex) => wide
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) const SizedBox(width: 14),
                Expanded(flex: flex[i], child: children[i]),
              ],
            ])
          : Column(children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) const SizedBox(height: 14),
                children[i],
              ],
            ]);

      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Wrap(spacing: 14, runSpacing: 14, children: [
            for (final k in kpis) SizedBox(width: tileW, child: _KpiCard(k)),
          ]),
          const SizedBox(height: 14),
          row([chart, attention], [3, 2]),
          const SizedBox(height: 14),
          row([pipeline, mix], [3, 2]),
          const SizedBox(height: 14),
          row([vehicles, team, latest], [1, 1, 1]),
        ],
      );
    });
  }
}

// ------------------------------------------------------------------ KPI tiles

class _Kpi {
  const _Kpi(this.value, this.label, this.icon, this.color, this.onTap);

  final String value;
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
}

class _KpiCard extends StatelessWidget {
  const _KpiCard(this.k);

  final _Kpi k;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppTheme.cardRadius),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        onTap: k.onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: k.color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(k.icon, color: k.color, size: 20),
            ),
            const SizedBox(height: 12),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(k.value, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(height: 4),
            Text(k.label, style: const TextStyle(fontSize: 14, color: AppColors.textSecondary)),
          ]),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ chart

class _Toggle extends StatelessWidget {
  const _Toggle({required this.options, required this.selected, required this.onChanged});

  final List<String> options;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: AppColors.inputFill, borderRadius: BorderRadius.circular(10)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < options.length; i++)
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => onChanged(i),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: i == selected ? AppColors.surface : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(options[i],
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: i == selected ? FontWeight.w600 : FontWeight.w400,
                    color: i == selected ? AppColors.textPrimary : AppColors.textSecondary,
                  )),
            ),
          ),
      ]),
    );
  }
}

/// Plain bar chart drawn with containers (no chart package needed).
class _BarChart extends StatelessWidget {
  const _BarChart({required this.values, required this.labels, required this.tooltip, required this.color});

  final List<double> values;
  final List<String> labels;
  final String Function(double) tooltip;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final maxV = values.fold<double>(0, math.max);
    if (maxV == 0) {
      return const Center(child: _Empty('Nothing in this period yet.'));
    }
    // On the 30-day view, label every 5th day so the axis stays readable.
    final every = values.length > 10 ? 5 : 1;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < values.length; i++)
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: values.length > 10 ? 2 : 6),
              child: Column(children: [
                Expanded(
                  child: Tooltip(
                    message: '${labels[i]}: ${tooltip(values[i])}',
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: FractionallySizedBox(
                        // a thin stub for empty days so the axis is still visible
                        heightFactor: values[i] == 0 ? 0.01 : values[i] / maxV,
                        child: Container(
                          decoration: BoxDecoration(
                            color: color,
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 16,
                  child: (i % every == 0 || i == values.length - 1)
                      ? FittedBox(
                          child: Text(labels[i], style: const TextStyle(color: AppColors.textSecondary)),
                        )
                      : null,
                ),
              ]),
            ),
          ),
      ],
    );
  }
}

// ------------------------------------------------------------------ attention

class _AttentionCard extends StatelessWidget {
  const _AttentionCard({required this.items, required this.loaded, required this.onTap});

  final List<AttentionItem> items;
  final bool loaded;
  final ValueChanged<AttentionItem> onTap;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: 'Needs attention',
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        if (loaded && items.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Row(children: [
              Icon(Icons.check_circle_outline, color: AppColors.successText),
              SizedBox(width: 10),
              Expanded(child: Text('All caught up. Nothing is waiting for you.')),
            ]),
          ),
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: AppColors.inputFill,
              borderRadius: BorderRadius.circular(10),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => onTap(item),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  child: Row(children: [
                    Container(
                      constraints: const BoxConstraints(minWidth: 30),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.orange,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text('${item.count}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Text(item.text, style: const TextStyle(fontSize: 14.5))),
                    const Icon(Icons.chevron_right, color: AppColors.textSecondary),
                  ]),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

// ------------------------------------------------------------------ pipeline

class _Pipeline extends StatelessWidget {
  const _Pipeline({required this.stages, required this.onTap});

  final List<(BookingStatus, int)> stages;
  final ValueChanged<BookingStatus?> onTap;

  @override
  Widget build(BuildContext context) {
    final total = stages.fold<int>(0, (s, e) => s + e.$2);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        for (var i = 0; i < stages.length; i++) ...[
          if (i > 0) const Icon(Icons.chevron_right, size: 18, color: AppColors.hint),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => onTap(stages[i].$1),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
                decoration: BoxDecoration(
                  color: stages[i].$1.tint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(children: [
                  Text('${stages[i].$2}',
                      style: TextStyle(
                          fontSize: 22, fontWeight: FontWeight.w700, color: stages[i].$1.textColor)),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(stages[i].$1 == BookingStatus.pending ? 'Requested' : stages[i].$1.label,
                        style: TextStyle(fontSize: 12.5, color: stages[i].$1.textColor)),
                  ),
                ]),
              ),
            ),
          ),
        ],
      ]),
      const SizedBox(height: 14),
      // One stacked bar showing where all bookings currently are.
      ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: SizedBox(
          height: 10,
          child: total == 0
              ? Container(color: AppColors.inputFill)
              : Row(children: [
                  for (final s in stages)
                    if (s.$2 > 0) Expanded(flex: s.$2, child: Container(color: s.$1.textColor)),
                ]),
        ),
      ),
      const SizedBox(height: 8),
      Text(
        total == 0
            ? 'Bookings show here as they move from request to delivery.'
            : '$total booking(s) in progress or done. Click a stage to open those requests.',
        style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
      ),
    ]);
  }
}

// ------------------------------------------------------------------ splits

class _SplitBar extends StatelessWidget {
  const _SplitBar({required this.title, required this.left, required this.right});

  final String title;
  final (String, int, Color) left;
  final (String, int, Color) right;

  @override
  Widget build(BuildContext context) {
    final total = left.$2 + right.$2;
    String pct(int v) => total == 0 ? '0%' : '${(v * 100 / total).round()}%';
    Widget legend((String, int, Color) e) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: e.$3, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text('${e.$1} ${e.$2} (${pct(e.$2)})', style: const TextStyle(fontSize: 13)),
        ]);

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
      const SizedBox(height: 6),
      ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: SizedBox(
          height: 14,
          child: total == 0
              ? Container(color: AppColors.inputFill)
              : Row(children: [
                  if (left.$2 > 0) Expanded(flex: left.$2, child: Container(color: left.$3)),
                  if (right.$2 > 0) Expanded(flex: right.$2, child: Container(color: right.$3)),
                ]),
        ),
      ),
      const SizedBox(height: 8),
      Wrap(spacing: 16, runSpacing: 4, children: [legend(left), legend(right)]),
    ]);
  }
}

class _VehicleBars extends StatelessWidget {
  const _VehicleBars({required this.rows});

  final List<(VehicleType, int)> rows;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return const _Empty('Shows which vehicles customers need most.');
    final maxV = rows.fold<int>(1, (m, r) => math.max(m, r.$2));
    return Column(children: [
      for (final r in rows)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(r.$1.label, style: const TextStyle(fontSize: 14))),
              Text('${r.$2}', style: const TextStyle(fontWeight: FontWeight.w600)),
            ]),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: r.$2 / maxV,
                minHeight: 8,
                backgroundColor: AppColors.inputFill,
                valueColor: const AlwaysStoppedAnimation(AppColors.orange),
              ),
            ),
          ]),
        ),
    ]);
  }
}

// ------------------------------------------------------------------ team

class _TeamCard extends StatelessWidget {
  const _TeamCard({required this.online, required this.verifiedDrivers, required this.verifiedHelpers});

  final List<AppUser> online;
  final int verifiedDrivers;
  final int verifiedHelpers;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: 'Team on duty',
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${online.length} online · $verifiedDrivers verified driver(s) · $verifiedHelpers helper(s)',
            style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
        const SizedBox(height: 10),
        if (online.isEmpty)
          const _Empty('Nobody is online. Drivers and helpers go online from the mobile app.'),
        for (final u in online.take(6))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              Stack(clipBehavior: Clip.none, children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: AppColors.inputFill,
                  child: Icon(
                    u.role == UserRole.driver ? Icons.local_shipping_outlined : Icons.handyman_outlined,
                    size: 16,
                    color: AppColors.navy,
                  ),
                ),
                const Positioned(
                  right: -1,
                  bottom: -1,
                  child: CircleAvatar(radius: 5, backgroundColor: AppColors.successText),
                ),
              ]),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(u.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text(u.role == UserRole.driver ? (u.vehicleType?.label ?? 'Driver') : 'Helper',
                      style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                ]),
              ),
            ]),
          ),
      ]),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Text(text, style: const TextStyle(color: AppColors.textSecondary)),
      );
}
