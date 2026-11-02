import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:intl/intl.dart';
import '../main.dart';

class LoanRegisterScreen extends StatefulWidget {
  const LoanRegisterScreen({super.key});

  @override
  State<LoanRegisterScreen> createState() => _LoanRegisterScreenState();
}

class _LoanRegisterScreenState extends State<LoanRegisterScreen> {
  static const Color primaryColor = Color(0xFF00A6C7);
  static const Color darkColor = Color(0xFF12343B);
  static const Color successColor = Color(0xFF16A34A);
  static const Color warningColor = Color(0xFFF59E0B);
  static const Color dangerColor = Color(0xFFDC2626);

  List<Map<String, dynamic>> loans = [];
  List<Map<String, dynamic>> workerData = [];
  List<String> shops = [];

  bool loading = true;
  bool loadingWorkers = false;
  bool saving = false;

  String searchText = '';
  String statusFilter = 'All';

  final TextEditingController searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    searchController.addListener(() {
      if (!mounted) return;
      setState(() {
        searchText = searchController.text.trim().toLowerCase();
      });
    });
    _loadData();
  }

  Future<void> _loadData() async {
    await fetchWorkers();
    await fetchLoans();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  // ============================================================
  // FETCH LOANS
  // ============================================================
  Future<void> fetchLoans({bool showLoader = true}) async {
    if (showLoader && mounted) {
      setState(() => loading = true);
    }
    try {
      final response = await supabase.from('loan_register').select().order('created_at', ascending: false);
      final List<Map<String, dynamic>> data = List<Map<String, dynamic>>.from(response);
      final today = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
      for (final loan in data) {
        final currentStatus = (loan['status'] ?? 'Pending').toString();
        if (currentStatus.toLowerCase() == 'pending') {
          final returnDate = _parseDate(loan['return_date']);
          if (returnDate != null) {
            final dateOnly = DateTime(returnDate.year, returnDate.month, returnDate.day);
            if (dateOnly.isBefore(today)) {
              loan['status'] = 'Overdue';
              try {
                await supabase.from('loan_register').update({
                  'status': 'Overdue',
                  'updated_at': DateTime.now().toIso8601String(),
                }).eq('id', loan['id']);
              } catch (_) {}
            }
          }
        }
      }
      if (!mounted) return;
      setState(() {
        loans = data;
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => loading = false);
      _showMessage('Loan data loading failed:\n$e', error: true);
    }
  }

  // ============================================================
  // FETCH WORKERS - SECOND SUPABASE
  // ============================================================
  Future<void> fetchWorkers() async {
    if (loadingWorkers) return;
    if (mounted) setState(() => loadingWorkers = true);
    try {
      final response = await workerSupabase.from('worker').select('shop_name, worker_name').order('shop_name', ascending: true);
      final List<Map<String, dynamic>> result = [];
      final Set<String> uniqueKeys = {};
      for (final row in response) {
        final shopName = (row['shop_name'] ?? '').toString().trim();
        final rawWorkerName = (row['worker_name'] ?? '').toString().trim();
        if (shopName.isEmpty || rawWorkerName.isEmpty) continue;
        final workerNames = rawWorkerName.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty);
        for (final workerName in workerNames) {
          final key = '${shopName.toLowerCase()}|${workerName.toLowerCase()}';
          if (uniqueKeys.contains(key)) continue;
          uniqueKeys.add(key);
          result.add({'shop_name': shopName, 'worker_name': workerName});
        }
      }
      result.sort((a, b) {
        final shopCompare = a['shop_name'].toString().toLowerCase().compareTo(b['shop_name'].toString().toLowerCase());
        if (shopCompare != 0) return shopCompare;
        return a['worker_name'].toString().toLowerCase().compareTo(b['worker_name'].toString().toLowerCase());
      });
      final List<String> uniqueShops = [];
      for (final worker in result) {
        final shop = worker['shop_name'].toString();
        if (!uniqueShops.any((e) => e.toLowerCase() == shop.toLowerCase())) uniqueShops.add(shop);
      }
      if (!mounted) return;
      setState(() {
        workerData = result;
        shops = uniqueShops;
        loadingWorkers = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => loadingWorkers = false);
      _showMessage('Worker data loading failed:\n$e', error: true);
    }
  }

  List<String> getWorkersByShop(String? selectedShop) {
    if (selectedShop == null || selectedShop.trim().isEmpty) return [];
    final List<String> result = [];
    for (final worker in workerData) {
      if (worker['shop_name'].toString().trim().toLowerCase() == selectedShop.toLowerCase()) {
        final name = worker['worker_name'].toString().trim();
        if (!result.any((e) => e.toLowerCase() == name.toLowerCase())) result.add(name);
      }
    }
    result.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return result;
  }

  List<Map<String, dynamic>> get filteredLoans {
    return loans.where((loan) {
      final name = (loan['name'] ?? '').toString().toLowerCase();
      final shop = (loan['shop_name'] ?? '').toString().toLowerCase();
      final mobile = (loan['mobile'] ?? '').toString().toLowerCase();
      final item = (loan['item_name'] ?? '').toString().toLowerCase();
      final voucher = (loan['voucher_no'] ?? '').toString().toLowerCase();
      final status = (loan['status'] ?? 'Pending').toString();
      final matchesSearch = searchText.isEmpty || name.contains(searchText) || shop.contains(searchText) || mobile.contains(searchText) || item.contains(searchText) || voucher.contains(searchText);
      final matchesStatus = statusFilter == 'All' || status.toLowerCase() == statusFilter.toLowerCase();
      return matchesSearch && matchesStatus;
    }).toList();
  }

  int get totalLoans => loans.length;
  int get pendingLoans => loans.where((l) => l['status'].toString().toLowerCase() == 'pending').length;
  int get overdueLoans => loans.where((l) => l['status'].toString().toLowerCase() == 'overdue').length;
  int get returnedLoans => loans.where((l) => l['status'].toString().toLowerCase() == 'returned').length;

  // ============================================================
  // PDF GENERATE - ALL, PENDING, OVERDUE, RETURNED
  // ============================================================
  Future<void> generateAndDownloadPdf({required List<Map<String, dynamic>> data, required String filterName}) async {
    final pdf = pw.Document();
    final now = DateTime.now();
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(16),
        header: (context) => pw.Container(
          padding: const pw.EdgeInsets.only(bottom: 8),
          child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
            pw.Text('Loan Register - $filterName', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
            pw.Text(DateFormat('dd/MM/yyyy hh:mm a').format(now), style: const pw.TextStyle(fontSize: 8)),
          ]),
        ),
        build: (context) => [
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.blueGrey800),
            cellStyle: const pw.TextStyle(fontSize: 7),
            headers: ['Name', 'Shop', 'Item', 'Qty', 'Mobile', 'Return', 'Status'],
            data: data.map((loan) => [
              (loan['name'] ?? '-').toString(),
              (loan['shop_name'] ?? '-').toString(),
              (loan['item_name'] ?? '-').toString(),
              '${loan['quantity'] ?? 0} ${loan['unit'] ?? ''}',
              (loan['mobile'] ?? '-').toString(),
              formatDate(loan['return_date']),
              (loan['status'] ?? '-').toString(),
            ]).toList(),
          ),
          pw.SizedBox(height: 10),
          pw.Align(alignment: pw.Alignment.centerRight, child: pw.Text('Total: ${data.length}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold))),
        ],
      ),
    );
    await Printing.sharePdf(bytes: await pdf.save(), filename: 'loan_${filterName.toLowerCase()}_${DateFormat('yyyyMMdd_HHmm').format(now)}.pdf');
  }

  void _showPdfOptions() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(10))),
            const SizedBox(height: 16),
            const Text('Download PDF Report', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 10),
            _pdfOptionTile('All Loans', Icons.picture_as_pdf_rounded, primaryColor, loans),
            _pdfOptionTile('Pending Only', Icons.pending_actions_rounded, warningColor, loans.where((e) => e['status'].toString().toLowerCase() == 'pending').toList()),
            _pdfOptionTile('Overdue Only', Icons.warning_amber_rounded, dangerColor, loans.where((e) => e['status'].toString().toLowerCase() == 'overdue').toList()),
            _pdfOptionTile('Returned Only', Icons.assignment_turned_in_rounded, successColor, loans.where((e) => e['status'].toString().toLowerCase() == 'returned').toList()),
            _pdfOptionTile('Current Filtered (${filteredLoans.length})', Icons.filter_list_rounded, darkColor, filteredLoans),
          ]),
        );
      },
    );
  }

  Widget _pdfOptionTile(String title, IconData icon, Color color, List<Map<String, dynamic>> data) {
    return ListTile(
      leading: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: color.withOpacity(.12), borderRadius: BorderRadius.circular(10)), child: Icon(icon, color: color, size: 20)),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
      subtitle: Text('${data.length} records'),
      trailing: const Icon(Icons.download_rounded),
      onTap: () {
        Navigator.pop(context);
        if (data.isEmpty) {
          _showMessage('No data for $title', error: true);
          return;
        }
        generateAndDownloadPdf(data: data, filterName: title);
      },
    );
  }

  // ... তোমার বাকি সব ফাংশন (showLoanDialog, saveLoan, deleteLoan, markReturned, formatDate, _parseDate, _showMessage, getStatusColor) আগের মতোই থাকবে ...

  Future<void> showLoanDialog({Map<String, dynamic>? loan}) async {
    if (workerData.isEmpty || shops.isEmpty) await fetchWorkers();
    if (!mounted) return;
    final result = await showDialog<_LoanFormResult>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _LoanFormDialog(shops: List<String>.from(shops), workerData: List<Map<String, dynamic>>.from(workerData), loan: loan),
    );
    if (result == null || !mounted) return;
    await saveLoan(loan: loan, data: result.data);
  }

  Future<void> saveLoan({required Map<String, dynamic>? loan, required Map<String, dynamic> data}) async {
    if (saving) return;
    setState(() => saving = true);
    try {
      final saveData = {
        'shop_name': data['shop_name'],
        'name': data['name'],
        'mobile': data['mobile'],
        'item_name': data['item_name'],
        'quantity': data['quantity'],
        'unit': data['unit'],
        'voucher_no': data['voucher_no'],
        'return_date': data['return_date'],
        'status': data['status'],
        'note': data['note'],
        'updated_at': DateTime.now().toIso8601String(),
      };
      final id = loan?['id'];
      if (id == null) {
        saveData['issue_date'] = DateTime.now().toIso8601String();
        await supabase.from('loan_register').insert(saveData).select().single();
      } else {
        await supabase.from('loan_register').update(saveData).eq('id', id).select().single();
      }
      if (!mounted) return;
      setState(() => saving = false);
      await fetchLoans(showLoader: false);
      _showMessage(id == null ? 'Loan added successfully.' : 'Loan updated successfully.');
    } on PostgrestException catch (e) {
      if (!mounted) return;
      setState(() => saving = false);
      _showMessage('Supabase Error\nCode: ${e.code}\n${e.message}', error: true);
    } catch (e) {
      if (!mounted) return;
      setState(() => saving = false);
      _showMessage('Save failed:\n$e', error: true);
    }
  }

  Future<void> deleteLoan(Map<String, dynamic> loan) async {
    final id = loan['id'];
    if (id == null) return;
    final confirm = await showDialog<bool>(context: context, builder: (c) => AlertDialog(title: const Text('Delete Loan'), content: const Text('Are you sure?'), actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')), FilledButton(style: FilledButton.styleFrom(backgroundColor: dangerColor), onPressed: () => Navigator.pop(c, true), child: const Text('Delete'))]));
    if (confirm != true || !mounted) return;
    try {
      await supabase.from('loan_register').delete().eq('id', id);
      await fetchLoans(showLoader: false);
      _showMessage('Loan deleted successfully.');
    } catch (e) {
      _showMessage('Delete failed:\n$e', error: true);
    }
  }

  Future<void> markReturned(Map<String, dynamic> loan) async {
    final id = loan['id'];
    if (id == null) return;
    try {
      await supabase.from('loan_register').update({'status': 'Returned', 'returned_at': DateTime.now().toIso8601String(), 'updated_at': DateTime.now().toIso8601String()}).eq('id', id);
      await fetchLoans(showLoader: false);
      _showMessage('Item marked as returned.');
    } catch (e) {
      _showMessage('Return update failed:\n$e', error: true);
    }
  }

  DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    final text = value.toString().trim();
    if (text.isEmpty) return null;
    return DateTime.tryParse(text);
  }

  String formatDate(dynamic value) {
    final date = _parseDate(value);
    if (date == null) return '-';
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  void _showMessage(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)..hideCurrentSnackBar()..showSnackBar(SnackBar(content: Text(message), backgroundColor: error ? dangerColor : successColor, behavior: SnackBarBehavior.floating));
  }

  Color getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'returned': return successColor;
      case 'overdue': return dangerColor;
      case 'pending': return warningColor;
      default: return primaryColor;
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = filteredLoans;
    return Scaffold(
      backgroundColor: const Color(0xFFF5F8FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: darkColor,
        elevation: 0,
        title: const Text('Loan Register', style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          IconButton(tooltip: 'Download PDF', onPressed: () => _showPdfOptions(), icon: const Icon(Icons.picture_as_pdf_rounded, color: Color(0xff00A6C7))),
          IconButton(tooltip: 'Refresh', onPressed: loadingWorkers || saving ? null : () async { await fetchWorkers(); await fetchLoans(showLoader: false); }, icon: const Icon(Icons.refresh_rounded,color: Color(0xff00A6C7))),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(backgroundColor: primaryColor, foregroundColor: Colors.white, onPressed: saving ? null : () => showLoanDialog(), icon: const Icon(Icons.add_rounded), label: const Text('New Loan', style: TextStyle(fontWeight: FontWeight.w700))),
      body: RefreshIndicator(
        onRefresh: () async { await fetchWorkers(); await fetchLoans(showLoader: false); },
        child: loading ? const Center(child: CircularProgressIndicator(color: primaryColor)) : CustomScrollView(physics: const AlwaysScrollableScrollPhysics(), slivers: [
          SliverToBoxAdapter(child: buildSummary()),
          SliverToBoxAdapter(child: buildSearchFilter()),
          if (list.isEmpty) SliverFillRemaining(hasScrollBody: false, child: buildEmptyState()) else SliverPadding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 100), sliver: SliverList(delegate: SliverChildBuilderDelegate((context, index) => buildLoanCard(list[index]), childCount: list.length))),
        ]),
      ),
    );
  }

  Widget buildSummary() {
    return Padding(padding: const EdgeInsets.all(16), child: Wrap(spacing: 10, runSpacing: 10, children: [
      summaryCard('Total', totalLoans, Icons.assignment_rounded, primaryColor),
      summaryCard('Pending', pendingLoans, Icons.pending_actions_rounded, warningColor),
      summaryCard('Overdue', overdueLoans, Icons.warning_amber_rounded, dangerColor),
      summaryCard('Returned', returnedLoans, Icons.assignment_turned_in_rounded, successColor),
    ]));
  }

  Widget summaryCard(String title, int value, IconData icon, Color color) {
    return Container(width: 180, padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10, offset: const Offset(0, 4))]), child: Row(children: [Container(width: 40, height: 40, decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(11)), child: Icon(icon, color: color, size: 21)), const SizedBox(width: 10), Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: TextStyle(fontSize: 12, color: Colors.grey.shade600, fontWeight: FontWeight.w600)), Text('$value', style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: darkColor))])]));
  }

  Widget buildSearchFilter() {
    return Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: LayoutBuilder(builder: (context, constraints) {
      final search = TextField(controller: searchController, decoration: InputDecoration(hintText: 'Search name, shop, item...', prefixIcon: const Icon(Icons.search_rounded), suffixIcon: searchText.isNotEmpty ? IconButton(onPressed: () => searchController.clear(), icon: const Icon(Icons.clear_rounded)) : null, filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)));
      final filter = DropdownButtonFormField<String>(value: statusFilter, decoration: InputDecoration(labelText: 'Status', filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)), items: const [DropdownMenuItem(value: 'All', child: Text('All')), DropdownMenuItem(value: 'Pending', child: Text('Pending')), DropdownMenuItem(value: 'Overdue', child: Text('Overdue')), DropdownMenuItem(value: 'Returned', child: Text('Returned'))], onChanged: (v) { if (v == null) return; setState(() => statusFilter = v); });
      if (constraints.maxWidth < 700) return Column(children: [search, const SizedBox(height: 10), filter]);
      return Row(children: [Expanded(child: search), const SizedBox(width: 10), SizedBox(width: 180, child: filter)]);
    }));
  }

  Widget buildEmptyState() => Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.inventory_2_outlined, size: 70, color: Colors.grey.shade400), const SizedBox(height: 14), Text(searchText.isNotEmpty || statusFilter != 'All' ? 'No matching records' : 'No loan records found', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.grey.shade700))]));

  Widget buildLoanCard(Map<String, dynamic> loan) {
    final name = (loan['name'] ?? '-').toString();
    final shop = (loan['shop_name'] ?? '-').toString();
    final item = (loan['item_name'] ?? '-').toString();
    final quantity = (loan['quantity'] ?? 0).toString();
    final unit = (loan['unit'] ?? 'pcs').toString();
    final mobile = (loan['mobile'] ?? '').toString();
    final voucher = (loan['voucher_no'] ?? '').toString();
    final status = (loan['status'] ?? 'Pending').toString();
    final note = (loan['note'] ?? '').toString();
    final color = getStatusColor(status);
    return Container(margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(15), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.grey.shade200)), child: Column(children: [
      Row(children: [Container(width: 46, height: 46, decoration: BoxDecoration(color: color.withOpacity(0.10), borderRadius: BorderRadius.circular(12)), child: Icon(Icons.person_outline, color: color)), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: darkColor)), Text(shop, style: TextStyle(fontSize: 12, color: Colors.grey.shade600))])), Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: BoxDecoration(color: color.withOpacity(0.10), borderRadius: BorderRadius.circular(20)), child: Text(status, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w800)))]),
      const SizedBox(height: 13),
      Container(width: double.infinity, padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: const Color(0xFFF7FAFB), borderRadius: BorderRadius.circular(12)), child: Row(children: [const Icon(Icons.inventory_2_outlined, color: primaryColor), const SizedBox(width: 9), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(item, style: const TextStyle(fontWeight: FontWeight.w700)), Text('Quantity: $quantity $unit', style: TextStyle(fontSize: 12, color: Colors.grey.shade600))]))])),
      const SizedBox(height: 12),
      Wrap(spacing: 18, runSpacing: 8, children: [infoItem(Icons.calendar_today_outlined, 'Issue', formatDate(loan['issue_date'] ?? loan['created_at'])), infoItem(Icons.event_outlined, 'Return', formatDate(loan['return_date'])), if (mobile.isNotEmpty) infoItem(Icons.phone_outlined, 'Mobile', mobile), if (voucher.isNotEmpty) infoItem(Icons.receipt_long_outlined, 'Voucher', voucher)]),
      if (note.isNotEmpty) ...[const SizedBox(height: 10), Align(alignment: Alignment.centerLeft, child: Text('Note: $note', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)))],
      const SizedBox(height: 10), Divider(color: Colors.grey.shade200),
      Row(children: [if (status.toLowerCase() != 'returned') TextButton.icon(onPressed: () => markReturned(loan), icon: const Icon(Icons.assignment_turned_in_outlined, size: 18), label: const Text('Returned'), style: TextButton.styleFrom(foregroundColor: successColor)), const Spacer(), IconButton(tooltip: 'Edit', onPressed: saving ? null : () => showLoanDialog(loan: loan), icon: const Icon(Icons.edit_outlined,color: Color(0xff00A6C7))), IconButton(tooltip: 'Delete', onPressed: saving ? null : () => deleteLoan(loan), icon: const Icon(Icons.delete_outline, color: dangerColor))]),
    ]));
  }

  Widget infoItem(IconData icon, String label, String value) => Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 15, color: Colors.grey.shade500), const SizedBox(width: 4), Text('$label: ', style: TextStyle(fontSize: 11, color: Colors.grey.shade500)), Text(value, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.grey.shade700))]);
}

class _LoanFormResult { final Map<String, dynamic> data; const _LoanFormResult({required this.data}); }

// _LoanFormDialog class আগের মতোই থাকবে - ওটা change করতে হবে না
class _LoanFormDialog extends StatefulWidget {
  final List<String> shops; final List<Map<String, dynamic>> workerData; final Map<String, dynamic>? loan;
  const _LoanFormDialog({required this.shops, required this.workerData, this.loan});
  @override State<_LoanFormDialog> createState() => _LoanFormDialogState();
}
class _LoanFormDialogState extends State<_LoanFormDialog> {
  static const Color primaryColor = Color(0xFF00A6C7); static const Color darkColor = Color(0xFF12343B);
  final formKey = GlobalKey<FormState>();
  late TextEditingController mobileController; late TextEditingController itemController; late TextEditingController quantityController; late TextEditingController unitController; late TextEditingController voucherController; late TextEditingController noteController;
  String? selectedShop; String? selectedWorker; String status = 'Pending'; DateTime? selectedReturnDate; bool submitting = false;
  @override void initState() {
    super.initState();
    final loan = widget.loan;
    selectedShop = loan?['shop_name']?.toString(); selectedWorker = loan?['name']?.toString(); status = loan?['status']?.toString() ?? 'Pending'; selectedReturnDate = _parseDate(loan?['return_date']);
    mobileController = TextEditingController(text: loan?['mobile']?.toString() ?? ''); itemController = TextEditingController(text: loan?['item_name']?.toString() ?? ''); quantityController = TextEditingController(text: loan?['quantity']?.toString() ?? ''); unitController = TextEditingController(text: loan?['unit']?.toString() ?? 'pcs'); voucherController = TextEditingController(text: loan?['voucher_no']?.toString() ?? ''); noteController = TextEditingController(text: loan?['note']?.toString() ?? '');
    if (selectedShop != null && selectedWorker != null) {
      final available = getWorkersByShop(selectedShop);
      if (!available.any((w) => w.toLowerCase() == selectedWorker!.toLowerCase())) selectedWorker = null;
    }
  }
  @override void dispose() { mobileController.dispose(); itemController.dispose(); quantityController.dispose(); unitController.dispose(); voucherController.dispose(); noteController.dispose(); super.dispose(); }
  List<String> getWorkersByShop(String? shop) {
    if (shop == null || shop.trim().isEmpty) return [];
    final result = <String>[];
    for (final worker in widget.workerData) {
      if (worker['shop_name'].toString().trim().toLowerCase() == shop.toLowerCase()) {
        final workerName = worker['worker_name'].toString().trim();
        if (!result.any((e) => e.toLowerCase() == workerName.toLowerCase())) result.add(workerName);
      }
    }
    result.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return result;
  }
  DateTime? _parseDate(dynamic value) { if (value == null) return null; final text = value.toString().trim(); if (text.isEmpty) return null; return DateTime.tryParse(text); }
  String formatDate(DateTime? date) { if (date == null) return 'Select return date'; return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}'; }
  Future<void> selectReturnDate() async {
    final picked = await showDatePicker(context: context, initialDate: selectedReturnDate ?? DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime(2100), helpText: 'Select Return Date');
    if (picked == null || !mounted) return;
    setState(() => selectedReturnDate = picked);
  }
  InputDecoration fieldDecoration(String label, {IconData? icon, String? hint}) => InputDecoration(labelText: label, hintText: hint, prefixIcon: icon == null ? null : Icon(icon, size: 20), filled: true, fillColor: const Color(0xFFF7FAFB), border: OutlineInputBorder(borderRadius: BorderRadius.circular(11), borderSide: BorderSide.none), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(11), borderSide: BorderSide(color: Colors.grey.shade200)), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(11), borderSide: const BorderSide(color: primaryColor, width: 1.5)));
  void submit() {
    if (submitting) return;
    if (!formKey.currentState!.validate()) return;
    if (selectedShop == null || selectedShop!.isEmpty) { showError('Please select Shop.'); return; }
    if (selectedWorker == null || selectedWorker!.isEmpty) { showError('Please select Name & Designation.'); return; }
    if (selectedReturnDate == null) { showError('Please select Return Date.'); return; }
    final quantity = double.tryParse(quantityController.text.trim());
    if (quantity == null || quantity <= 0) { showError('Please enter a valid quantity.'); return; }
    setState(() => submitting = true);
    final data = {'shop_name': selectedShop!.trim(), 'name': selectedWorker!.trim(), 'mobile': mobileController.text.trim(), 'item_name': itemController.text.trim(), 'quantity': quantity, 'unit': unitController.text.trim().isEmpty ? 'pcs' : unitController.text.trim(), 'voucher_no': voucherController.text.trim(), 'return_date': selectedReturnDate!.toIso8601String(), 'status': status, 'note': noteController.text.trim()};
    Navigator.of(context).pop(_LoanFormResult(data: data));
  }
  void showError(String message) { if (!mounted) return; showDialog(context: context, builder: (c) => AlertDialog(title: const Text('Required'), content: Text(message), actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))])); }
  @override Widget build(BuildContext context) {
    final workers = getWorkersByShop(selectedShop); final isEdit = widget.loan != null;
    return AlertDialog(backgroundColor: Colors.white, surfaceTintColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)), title: Row(children: [Container(width: 42, height: 42, decoration: BoxDecoration(color: primaryColor.withOpacity(0.10), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.assignment_outlined, color: primaryColor)), const SizedBox(width: 12), Text(isEdit ? 'Edit Loan' : 'New Loan', style: const TextStyle(color: darkColor, fontWeight: FontWeight.w800, fontSize: 20))]),
      content: SizedBox(width: 620, child: SingleChildScrollView(child: Form(key: formKey, child: Column(children: [
        DropdownButtonFormField<String>(value: selectedShop, isExpanded: true, decoration: fieldDecoration('Shop *', icon: Icons.storefront_outlined), items: widget.shops.map((shop) => DropdownMenuItem<String>(value: shop, child: Text(shop, overflow: TextOverflow.ellipsis))).toList(), onChanged: submitting ? null : (v) => setState(() { selectedShop = v; selectedWorker = null; })),
        const SizedBox(height: 14),
        DropdownButtonFormField<String>(value: workers.contains(selectedWorker) ? selectedWorker : null, isExpanded: true, decoration: fieldDecoration('Name & Designation *', icon: Icons.person_outline_rounded, hint: selectedShop == null ? 'First select Shop' : 'Select Name & Designation'), items: workers.map((w) => DropdownMenuItem<String>(value: w, child: Text(w, overflow: TextOverflow.ellipsis))).toList(), onChanged: selectedShop == null || submitting ? null : (v) => setState(() => selectedWorker = v)),
        const SizedBox(height: 14),
        TextFormField(controller: itemController, enabled: !submitting, decoration: fieldDecoration('Item Name *', icon: Icons.inventory_2_outlined), validator: (v) => v == null || v.trim().isEmpty ? 'Item name is required' : null),
        const SizedBox(height: 14),
        Row(children: [Expanded(flex: 2, child: TextFormField(controller: quantityController, enabled: !submitting, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: fieldDecoration('Quantity *', icon: Icons.numbers_rounded), validator: (v) { final qty = double.tryParse(v?.trim() ?? ''); if (qty == null || qty <= 0) return 'Invalid quantity'; return null; })), const SizedBox(width: 12), Expanded(child: TextFormField(controller: unitController, enabled: !submitting, decoration: fieldDecoration('Unit')))]),
        const SizedBox(height: 14),
        TextFormField(controller: mobileController, enabled: !submitting, keyboardType: TextInputType.phone, decoration: fieldDecoration('Mobile', icon: Icons.phone_outlined, hint: 'Optional')),
        const SizedBox(height: 14),
        TextFormField(controller: voucherController, enabled: !submitting, decoration: fieldDecoration('Voucher / Reference No.', icon: Icons.receipt_long_outlined, hint: 'Optional')),
        const SizedBox(height: 14),
        InkWell(onTap: submitting ? null : selectReturnDate, child: InputDecorator(decoration: fieldDecoration('Return Date *', icon: Icons.event_outlined), child: Text(formatDate(selectedReturnDate), style: TextStyle(color: selectedReturnDate == null ? Colors.grey.shade500 : darkColor, fontWeight: FontWeight.w600)))),
        const SizedBox(height: 14),
        DropdownButtonFormField<String>(value: status, decoration: fieldDecoration('Status', icon: Icons.flag_outlined), items: const [DropdownMenuItem(value: 'Pending', child: Text('Pending')), DropdownMenuItem(value: 'Overdue', child: Text('Overdue')), DropdownMenuItem(value: 'Returned', child: Text('Returned'))], onChanged: submitting ? null : (v) { if (v == null) return; setState(() => status = v); }),
        const SizedBox(height: 14),
        TextFormField(controller: noteController, enabled: !submitting, maxLines: 3, decoration: fieldDecoration('Note', icon: Icons.notes_outlined, hint: 'Optional')),
      ])))),
      actions: [TextButton(onPressed: submitting ? null : () => Navigator.of(context).pop(), child: const Text('Cancel')), FilledButton.icon(onPressed: submitting ? null : submit, style: FilledButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))), icon: submitting ? const SizedBox(width: 17, height: 17, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.save_rounded, size: 18), label: Text(submitting ? 'Saving...' : 'Save'))],
    );
  }
}