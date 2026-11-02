import 'package:flutter/material.dart';

import 'package:store_management/screens/loan_register_screen.dart';
import 'package:store_management/screens/rack_map_screen.dart';
import 'package:store_management/screens/stock_history_screen.dart';
import 'package:store_management/screens/transactions_screen.dart';
import 'package:store_management/screens/workers_screen.dart';

import 'dashboard_screen.dart';
import 'items_screen.dart';
import 'jobs_screen.dart';
import 'reports_screen.dart';
import 'settings_screen.dart';

class MainNav extends StatefulWidget {
  const MainNav({super.key});

  @override
  State<MainNav> createState() => _MainNavState();
}

class _MainNavState extends State<MainNav> {
  final GlobalKey<ItemsScreenState> itemsScreenKey = GlobalKey<ItemsScreenState>();

  int _index = 0;

  final List<String> _titles = [
    'Dashboard',
    'Items',
    'Jobs',
    'Loan Register',
    'Reports',
    'Stock History',
    'Workers',
    'Transactions',
    'Rack Map',
    'Settings',
  ];

  final List<String> _subtitles = [
    'Overview of your store',
    'Manage store items',
    'Manage running jobs',
    'Maintain loan account',
    'View reports',
    'View stock history',
    'Manage workers',
    'Manage transactions',
    'Visual rack location map',
    'Application settings',
  ];

  final List<IconData> _menuIcons = [
    Icons.dashboard_rounded,
    Icons.inventory_2_rounded,
    Icons.work_rounded,
    Icons.assignment_return_rounded,
    Icons.analytics_rounded,
    Icons.history_rounded,
    Icons.people_alt_rounded,
    Icons.receipt_long_rounded,
    Icons.map_rounded,
    Icons.settings_rounded,
  ];

  final List<Color> _menuColors = const [
    Color(0xff00A6C7),
    Color(0xff0891B2),
    Color(0xff7C3AED),
    Color(0xffE11D48),
    Color(0xffDB2777),
    Color(0xffEA580C),
    Color(0xff16A34A),
    Color(0xffCA8A04),
    Color(0xff475569),
    Color(0xff64748B),
  ];

  void changeTab(int index) {
    if (index < 0 || index >= _titles.length) return;
    if (!mounted) return;
    setState(() => _index = index);
    if (Navigator.canPop(context)) Navigator.pop(context);
    if (index == 1) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          itemsScreenKey.currentState?.clearLowStockFilter();
          itemsScreenKey.currentState?.fetchItems();
        }
      });
    }
  }

  Future<void> openTab(int index, {bool lowStockOnly = false}) async {
    if (index < 0 || index >= _titles.length) return;
    if (!mounted) return;
    setState(() => _index = index);
    if (Navigator.canPop(context)) Navigator.pop(context);
    if (index == 1) {
      await Future.delayed(const Duration(milliseconds: 100));
      if (mounted) {
        if (lowStockOnly) {
          itemsScreenKey.currentState?.setLowStockFilter(true);
        } else {
          itemsScreenKey.currentState?.clearLowStockFilter();
        }
        await itemsScreenKey.currentState?.fetchItems();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final safeIndex = _index.clamp(0, _titles.length - 1);
    final selectedColor = _menuColors[safeIndex];

    return Scaffold(
      backgroundColor: const Color(0xffF5F7FB),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: const Color(0xff00A6C7),
        surfaceTintColor: Colors.transparent,
        foregroundColor: Colors.white,
        titleSpacing: 22,
        title: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: selectedColor.withOpacity(0.95),
                borderRadius: BorderRadius.circular(11),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.12), blurRadius: 10, offset: const Offset(0, 4))],
              ),
              child: Icon(_menuIcons[safeIndex], color: Colors.white, size: 20),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_titles[safeIndex], style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Colors.white)),
                const SizedBox(height: 2),
                Text(_subtitles[safeIndex], style: const TextStyle(fontSize: 11, color: Colors.white70, fontWeight: FontWeight.w500)),
              ],
            ),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 20),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
            child: Row(children: [
              Container(width: 8, height: 8, decoration: const BoxDecoration(color: Color(0xff22C55E), shape: BoxShape.circle)),
              const SizedBox(width: 7),
              const Text('P & W WORKSHOP IMS', style: TextStyle(fontSize: 8, fontWeight: FontWeight.w700, color: Color(0xff00A6C7), letterSpacing: 2.5)),
            ]),
          ),
        ],
      ),
      drawer: Drawer(
        width: 292,
        backgroundColor: const Color(0xffF8FAFC),
        elevation: 0,
        child: SafeArea(
          child: Column(
            children: [
              _drawerHeader(),
              const SizedBox(height: 18),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Align(alignment: Alignment.centerLeft, child: Text('MAIN MENU', style: TextStyle(fontSize: 10, letterSpacing: 1.4, fontWeight: FontWeight.w800, color: Colors.grey.shade500))),
              ),
              const SizedBox(height: 9),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: _titles.length,
                  itemBuilder: (context, index) => _drawerItem(index: index, icon: _menuIcons[index], title: _titles[index], color: _menuColors[index]),
                ),
              ),
              _drawerBottomProfile(),
            ],
          ),
        ),
      ),
      body: IndexedStack(
        index: safeIndex,
        children: [
          DashboardScreen(
            onItemsTap: () => openTab(1, lowStockOnly: false),
            onLowStockTap: () => openTab(1, lowStockOnly: true),
            onTodayIssueTap: () => openTab(7),
            onRunningJobsTap: () => openTab(2),
          ),
          ItemsScreen(key: itemsScreenKey),
          JobsScreen(),
          LoanRegisterScreen(),
          ReportsScreen(),
          StockHistoryScreen(),
          WorkersScreen(),
          TransactionsScreen(),
          RackMapScreen(),
          SettingsScreen(),
        ],
      ),
    );
  }

  Widget _drawerHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 24),
      decoration: const BoxDecoration(
        gradient: LinearGradient(colors: [Color(0xff00A6C7), Color(0xff006994)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.only(bottomLeft: Radius.circular(28), bottomRight: Radius.circular(28)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 52, height: 52, decoration: BoxDecoration(color: Colors.white.withOpacity(0.16), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white.withOpacity(0.25))), child: const Icon(Icons.storefront_rounded, color: Colors.white, size: 29)),
          const SizedBox(width: 13),
          const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Workshop IMS', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)), SizedBox(height: 4), Text('Inventory Management', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w500))])),
        ]),
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          decoration: BoxDecoration(color: Colors.white.withOpacity(0.13), borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.white.withOpacity(0.16))),
          child: const Row(children: [Icon(Icons.verified_rounded, size: 16, color: Colors.white), SizedBox(width: 8), Text('Professional Workspace', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600))]),
        ),
      ]),
    );
  }

  Widget _drawerItem({required int index, required IconData icon, required String title, required Color color}) {
    final selected = _index == index;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => changeTab(index),
          hoverColor: color.withOpacity(0.06),
          splashColor: color.withOpacity(0.10),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(gradient: selected? LinearGradient(colors: [color.withOpacity(0.15), color.withOpacity(0.06)]) : null, borderRadius: BorderRadius.circular(14), border: Border.all(color: selected? color.withOpacity(0.18) : Colors.transparent)),
            child: Row(children: [
              AnimatedContainer(duration: const Duration(milliseconds: 220), width: 4, height: selected? 30 : 0, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(10))),
              SizedBox(width: selected? 10 : 0),
              Container(width: 38, height: 38, decoration: BoxDecoration(color: selected? color.withOpacity(0.15) : const Color(0xffEEF2F7), borderRadius: BorderRadius.circular(11)), child: Icon(icon, size: 20, color: selected? color : const Color(0xff64748B))),
              const SizedBox(width: 12),
              Expanded(child: Text(title, style: TextStyle(fontSize: 13, fontWeight: selected? FontWeight.w800 : FontWeight.w600, color: selected? color : const Color(0xff475569)))),
              if (selected) Icon(Icons.arrow_forward_ios_rounded, size: 13, color: color),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _drawerBottomProfile() {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 14),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xff006994), Color(0xff00A6C7)], begin: Alignment.topLeft, end: Alignment.bottomRight), borderRadius: BorderRadius.circular(16), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 12, offset: const Offset(0, 4))]),
      child: Row(children: [
        Container(width: 42, height: 42, decoration: BoxDecoration(color: Colors.white.withOpacity(0.18), borderRadius: BorderRadius.circular(13)), child: const Icon(Icons.person_rounded, color: Colors.white, size: 22)),
        const SizedBox(width: 11),
        const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Administrator', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white)), SizedBox(height: 3), Text('System Manager', style: TextStyle(fontSize: 11, color: Colors.white70))])),
        Container(width: 8, height: 8, decoration: const BoxDecoration(color: Color(0xff22C55E), shape: BoxShape.circle)),
      ]),
    );
  }
}