import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../main.dart';

class DashboardScreen extends StatefulWidget {
  final VoidCallback? onItemsTap;
  final VoidCallback? onLowStockTap;
  final VoidCallback? onTodayIssueTap;
  final VoidCallback? onRunningJobsTap;

  const DashboardScreen({
    super.key,
    this.onItemsTap,
    this.onLowStockTap,
    this.onTodayIssueTap,
    this.onRunningJobsTap,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int totalItems = 0;
  int lowStock = 0;
  int todayIssue = 0;
  int runningJobs = 0;

  bool loading = true;
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    loadData();
  }

  Future<void> loadData() async {
    if (mounted) {
      setState(() {
        loading = true;
        errorMessage = null;
      });
    }
    try {
      // 1. Total Items Count - সব data না এনে শুধু count
      final totalItemsRes = await supabase.from('items').select('id').count(CountOption.exact);
      final totalItemsCount = totalItemsRes.count ?? 0;

      // 2. Low Stock - 1000 পর্যন্ত fetch করে calculate (তোমার threshold check এর জন্য)
      // যদি 1000 এর বেশি item থাকে তাহলে সবগুলো page করে আনতে হবে
      final allItems = await _fetchAllItemsForDashboard();
      final lowStockCount = allItems.where((item) {
        final quantity = double.tryParse(item['quantity'].toString()) ?? 0;
        final threshold = double.tryParse(item['low_stock_threshold'].toString()) ?? 0;
        return quantity <= threshold;
      }).length;

      // 3. Running Jobs Count
      final jobsRes = await supabase.from('jobs').select('id').eq('status', 'Running').count(CountOption.exact);
      final runningJobsCount = jobsRes.count ?? 0;

      // 4. Today Issue Count
      final today = DateTime.now();
      final start = DateTime(today.year, today.month, today.day).toIso8601String();
      final transactionsRes = await supabase.from('transactions').select('id').eq('type', 'ISSUE').gte('transaction_date', start).count(CountOption.exact);
      final todayIssueCount = transactionsRes.count ?? 0;

      if (!mounted) return;
      setState(() {
        totalItems = totalItemsCount;
        lowStock = lowStockCount;
        todayIssue = todayIssueCount;
        runningJobs = runningJobsCount;
        loading = false;
      });
    } catch (e) {
      debugPrint('Dashboard load error: $e');
      if (!mounted) return;
      setState(() {
        loading = false;
        errorMessage = e.toString();
      });
    }
  }

  Future<List<Map<String, dynamic>>> _fetchAllItemsForDashboard() async {
    const int pageSize = 1000;
    int from = 0;
    final List<Map<String, dynamic>> allItems = [];
    while (true) {
      final to = from + pageSize - 1;
      final response = await supabase.from('items').select('quantity, low_stock_threshold').range(from, to);
      final page = List<Map<String, dynamic>>.from(response);
      allItems.addAll(page);
      if (page.length < pageSize) break;
      from += pageSize;
    }
    return allItems;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xff00A6C7)))
          : errorMessage != null
          ? _errorView()
          : RefreshIndicator(
        onRefresh: loadData,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _header(),
              const SizedBox(height: 20),
              _summaryCards(),
              const SizedBox(height: 24),
              _quickOverview(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(color: Colors.blue.withOpacity(0.10), borderRadius: BorderRadius.circular(12)),
          child: const Icon(Icons.dashboard_rounded, color: Colors.blue, size: 25),
        ),
        const SizedBox(width: 12),
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Dashboard', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w700, color: Color(0xff202938))),
            SizedBox(height: 3),
            Text('Overview of your workshop', style: TextStyle(fontSize: 13, color: Colors.grey)),
          ],
        ),
        const Spacer(),
        IconButton(onPressed: loadData, icon: const Icon(Icons.refresh_rounded, color: Color(0xff00A6C7))),
      ],
    );
  }

  Widget _summaryCards() {
    return LayoutBuilder(builder: (context, constraints) {
      final width = constraints.maxWidth;
      int crossAxisCount = 4;
      if (width < 850) crossAxisCount = 2;
      return GridView.count(
        crossAxisCount: crossAxisCount,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 2.25,
        children: [
          _smallCard(title: 'Total Items', value: totalItems, icon: Icons.inventory_2_rounded, color: Colors.blue, onTap: widget.onItemsTap),
          _smallCard(title: 'Low Stock', value: lowStock, icon: Icons.warning_amber_rounded, color: Colors.orange, onTap: widget.onLowStockTap),
          _smallCard(title: 'Today Issue', value: todayIssue, icon: Icons.output_rounded, color: Colors.purple, onTap: widget.onTodayIssueTap),
          _smallCard(title: 'Running Jobs', value: runningJobs, icon: Icons.work_outline_rounded, color: Colors.green, onTap: widget.onRunningJobsTap),
        ],
      );
    });
  }

  Widget _smallCard({required String title, required int value, required IconData icon, required Color color, VoidCallback? onTap}) {
    return _AnimatedSmallCard(title: title, value: value, icon: icon, color: color, onTap: onTap);
  }

  Widget _quickOverview() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: const Color(0xff00A6C7), borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: Colors.yellow, borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.insights_rounded, color: Colors.white, size: 22)),
          const SizedBox(width: 12),
          const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Quick Overview', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.white)), SizedBox(height: 4), Text('Monitor your inventory, issues and running jobs from here.', style: TextStyle(fontSize: 12, color: Colors.white70))])),
        ],
      ),
    );
  }

  Widget _errorView() {
    return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.error_outline_rounded, size: 45, color: Colors.red), const SizedBox(height: 12), Text(errorMessage ?? 'Failed to load dashboard', textAlign: TextAlign.center, style: const TextStyle(fontSize: 13)), const SizedBox(height: 12), ElevatedButton.icon(onPressed: loadData, icon: const Icon(Icons.refresh), label: const Text('Retry'))]));
  }
}

class _AnimatedSmallCard extends StatefulWidget {
  final String title; final int value; final IconData icon; final Color color; final VoidCallback? onTap;
  const _AnimatedSmallCard({required this.title, required this.value, required this.icon, required this.color, this.onTap});
  @override State<_AnimatedSmallCard> createState() => _AnimatedSmallCardState();
}

class _AnimatedSmallCardState extends State<_AnimatedSmallCard> {
  bool isHovered = false; bool isPressed = false;
  @override
  Widget build(BuildContext context) {
    final active = isHovered || isPressed;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => isHovered = true),
      onExit: (_) => setState(() => isHovered = false),
      child: GestureDetector(
        onTapDown: (_) => setState(() => isPressed = true),
        onTapUp: (_) => setState(() => isPressed = false),
        onTapCancel: () => setState(() => isPressed = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: isPressed? 0.96 : isHovered? 1.025 : 1.0,
          duration: const Duration(milliseconds: 160),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(color: active? widget.color.withOpacity(0.08) : Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: active? widget.color.withOpacity(0.35) : const Color(0xffe7ebf2)), boxShadow: [BoxShadow(color: active? widget.color.withOpacity(0.12) : Colors.black.withOpacity(0.025), blurRadius: active? 14 : 7, offset: const Offset(0, 4))]),
            child: Row(children: [
              AnimatedContainer(duration: const Duration(milliseconds: 180), width: 42, height: 42, decoration: BoxDecoration(color: widget.color.withOpacity(active? 0.18 : 0.10), borderRadius: BorderRadius.circular(12)), child: Icon(widget.icon, color: widget.color, size: 22)),
              const SizedBox(width: 11),
              Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.w500)), const SizedBox(height: 3), AnimatedSwitcher(duration: const Duration(milliseconds: 180), child: Text(widget.value.toString(), key: ValueKey(widget.value), style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: widget.color)))])),
              Icon(Icons.arrow_forward_ios_rounded, size: 13, color: widget.color.withOpacity(active? 0.9 : 0.35)),
            ]),
          ),
        ),
      ),
    );
  }
}