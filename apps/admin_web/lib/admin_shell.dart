import 'package:cargolink_core/cargolink_core.dart';
import 'package:cargolink_data/cargolink_data.dart';
import 'package:flutter/material.dart';

import 'admin_store.dart';
import 'pages/dashboard_page.dart';
import 'pages/chats_page.dart';
import 'pages/customers_page.dart';
import 'pages/drivers_page.dart';
import 'pages/live_map_page.dart';
import 'pages/pricing_page.dart';
import 'pages/requests_page.dart';
import 'pages/saver_groups_page.dart';

enum AdminPage {
  dashboard('Dashboard', Icons.dashboard_outlined),
  requests('Requests', Icons.inbox_outlined),
  saverGroups('Saver Groups', Icons.groups_outlined),
  drivers('Drivers', Icons.local_shipping_outlined),
  liveMap('Live Map', Icons.map_outlined),
  customers('Customers', Icons.people_outline),
  chats('Chats', Icons.forum_outlined),
  pricing('Pricing', Icons.sell_outlined);

  const AdminPage(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// Navy sidebar + white top bar + page body (admin dashboard mockup).
class AdminShell extends StatefulWidget {
  const AdminShell({super.key, required this.store, this.me});

  final AdminStore store;

  /// The logged-in admin (null in widget tests).
  final AppUser? me;

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  AdminPage _page = AdminPage.dashboard;

  /// Filter the Requests page opens with. Dashboard shortcuts change it.
  BookingStatus? _requestsFilter = BookingStatus.pending;

  /// Bumped on every shortcut so the Requests page starts again with the new filter.
  int _requestsKey = 0;

  void _select(AdminPage p) => setState(() {
        if (p == AdminPage.requests && _page != AdminPage.requests) {
          _requestsFilter = BookingStatus.pending;
          _requestsKey++;
        }
        _page = p;
      });

  /// Opens the Requests page with [filter] selected (null = All).
  void _openRequests(BookingStatus? filter) => setState(() {
        _requestsFilter = filter;
        _requestsKey++;
        _page = AdminPage.requests;
      });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final store = widget.store;
        final badges = {
          AdminPage.requests: store.countBy(BookingStatus.pending),
          AdminPage.drivers: store.pendingStaff,
          AdminPage.saverGroups: store.saverQueue.length,
        };
        return Scaffold(
          body: Row(children: [
            _Sidebar(selected: _page, badges: badges, onSelect: _select),
            Expanded(
              child: Column(children: [
                _TopBar(title: _page.label, adminName: widget.me?.name ?? 'Admin'),
                if (store.error != null)
                  Container(
                    width: double.infinity,
                    color: AppColors.dangerTint,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                    child: Text(store.error!, style: const TextStyle(color: AppColors.dangerText)),
                  ),
                Expanded(
                  child: switch (_page) {
                    AdminPage.dashboard => DashboardPage(
                        store: store,
                        onOpenRequests: _openRequests,
                        onOpenDrivers: () => _select(AdminPage.drivers),
                      ),
                    AdminPage.requests => RequestsPage(
                        key: ValueKey(_requestsKey),
                        store: store,
                        initialFilter: _requestsFilter,
                      ),
                    AdminPage.drivers => DriversPage(store: store),
                    AdminPage.saverGroups => SaverGroupsPage(store: store),
                    AdminPage.liveMap => LiveMapPage(store: store),
                    AdminPage.customers => CustomersPage(store: store),
                    AdminPage.chats => ChatsPage(store: store),
                    AdminPage.pricing => PricingPage(store: store),
                  },
                ),
              ]),
            ),
          ]),
        );
      },
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.selected, required this.badges, required this.onSelect});

  final AdminPage selected;
  final Map<AdminPage, int> badges;
  final ValueChanged<AdminPage> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 230,
      color: AppColors.navy,
      padding: const EdgeInsets.fromLTRB(14, 22, 14, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(
          padding: EdgeInsets.only(left: 4, bottom: 28),
          child: Row(children: [
            LogoTile(size: 38),
            SizedBox(width: 10),
            Flexible(
              child: FittedBox(fit: BoxFit.scaleDown, child: CargoLinkWordmark(fontSize: 21)),
            ),
          ]),
        ),
        for (final p in AdminPage.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Material(
              color: p == selected ? AppColors.navyLight : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => onSelect(p),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  child: Row(children: [
                    Icon(p.icon, color: Colors.white, size: 20),
                    const SizedBox(width: 12),
                    Expanded(child: Text(p.label, style: const TextStyle(color: Colors.white, fontSize: 15))),
                    if ((badges[p] ?? 0) > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                        decoration: BoxDecoration(color: AppColors.orange, borderRadius: BorderRadius.circular(10)),
                        child: Text('${badges[p]}',
                            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                      ),
                  ]),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.title, required this.adminName});

  final String title;
  final String adminName;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 68,
      color: AppColors.surface,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(children: [
        Text(title, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w600)),
        const Spacer(),
        Text(adminName, style: const TextStyle(fontSize: 17, color: AppColors.textSecondary)),
        const SizedBox(width: 8),
        IconButton(
          tooltip: 'Log out',
          onPressed: AuthRepository.instance.signOut,
          icon: const Icon(Icons.logout, color: AppColors.textSecondary),
        ),
      ]),
    );
  }
}
