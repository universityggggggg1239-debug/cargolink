import 'package:cargolink_core/cargolink_core.dart';
import 'package:flutter/material.dart';

import '../admin_store.dart';
import '../widgets/booking_detail_drawer.dart';

/// Every customer with booking count, total spent and last booking. Click a row for their bookings.
class CustomersPage extends StatefulWidget {
  const CustomersPage({super.key, required this.store});

  final AdminStore store;

  @override
  State<CustomersPage> createState() => _CustomersPageState();
}

class _CustomersPageState extends State<CustomersPage> {
  String? _selectedId;
  String _query = '';

  static String _date(DateTime? d) => d == null ? '—' : '${d.day}/${d.month}/${d.year}';

  @override
  Widget build(BuildContext context) {
    final all = widget.store.customerSummaries;
    final q = _query.trim().toLowerCase();
    final list = q.isEmpty
        ? all
        : all.where((c) => c.name.toLowerCase().contains(q) || c.email.toLowerCase().contains(q)).toList();
    final selected = all.where((c) => c.id == _selectedId).firstOrNull;
    final totalSpent = all.fold<double>(0, (s, c) => s + c.spent);
    final repeat = all.where((c) => c.bookings.length > 1).length;

    final table = SectionCard(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: AppTextField(
            hint: 'Search by name or email',
            prefixIcon: Icons.search,
            onChanged: (v) => setState(() => _query = v),
          ),
        ),
        const _HeaderRow(),
        const Divider(height: 1),
        if (list.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              all.isEmpty
                  ? 'No customers yet. Customers sign up in the CargoLink mobile app.'
                  : 'No customer matches "$_query".',
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ),
        for (final c in list)
          Material(
            color: c.id == _selectedId ? AppColors.orangeTint : Colors.transparent,
            child: InkWell(
              onTap: () => setState(() => _selectedId = c.id),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: AppColors.navy,
                    child: Text(c.name.isEmpty ? '?' : c.name[0].toUpperCase(),
                        style: const TextStyle(color: Colors.white, fontSize: 14)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 3,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(c.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      if (c.email.isNotEmpty)
                        Text(c.email, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                    ]),
                  ),
                  Expanded(child: Text('${c.bookings.length}')),
                  Expanded(flex: 2, child: Text(formatPkr(c.spent))),
                  Expanded(flex: 2, child: Text(_date(c.lastBooking))),
                ]),
              ),
            ),
          ),
      ]),
    );

    final detail = selected == null
        ? const SectionCard(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child:
                    Text('Select a customer to see their bookings.', style: TextStyle(color: AppColors.textSecondary)),
              ),
            ),
          )
        : SectionCard(
            title: '${selected.name} · ${selected.bookings.length} booking(s)',
            child: Material(
              color: Colors.transparent,
              child: Column(children: [
                if (selected.bookings.isEmpty)
                  const Text('No bookings yet.', style: TextStyle(color: AppColors.textSecondary)),
                for (final b in selected.bookings)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    onTap: () => showBookingDetail(context, b),
                    title: Text('${b.code} · ${b.items.isEmpty ? 'Cargo' : b.items.first.name}',
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text('${b.pickup.address} → ${b.drop.address}\n'
                        '${_date(b.createdAt)} · ${b.mode.label} · ${formatPkr(b.price)}'),
                    isThreeLine: true,
                    trailing: StatusChip(b.status),
                  ),
              ]),
            ),
          );

    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth >= 1000;
      return ListView(padding: const EdgeInsets.all(20), children: [
        Wrap(spacing: 14, runSpacing: 14, children: [
          _MiniStat('${all.length}', 'Customers'),
          _MiniStat('$repeat', 'Repeat customers'),
          _MiniStat(formatPkr(totalSpent), 'Total spent'),
        ]),
        const SizedBox(height: 14),
        if (wide)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 3, child: table),
            const SizedBox(width: 14),
            Expanded(flex: 2, child: detail),
          ])
        else ...[
          table,
          const SizedBox(height: 14),
          detail,
        ],
      ]);
    });
  }
}

class _HeaderRow extends StatelessWidget {
  const _HeaderRow();

  @override
  Widget build(BuildContext context) {
    const s = TextStyle(fontSize: 12.5, color: AppColors.textSecondary, fontWeight: FontWeight.w600);
    return const Padding(
      padding: EdgeInsets.fromLTRB(60, 6, 16, 8),
      child: Row(children: [
        Expanded(flex: 3, child: Text('CUSTOMER', style: s)),
        Expanded(child: Text('BOOKINGS', style: s)),
        Expanded(flex: 2, child: Text('SPENT', style: s)),
        Expanded(flex: 2, child: Text('LAST BOOKING', style: s)),
      ]),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat(this.value, this.label);

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 220,
        child: SectionCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(color: AppColors.textSecondary)),
          ]),
        ),
      );
}
