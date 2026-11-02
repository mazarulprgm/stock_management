import 'dart:convert';
import 'dart:io';

import 'package:csv/csv.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../main.dart';

class StockHistoryScreen extends StatefulWidget {
  const StockHistoryScreen({super.key});

  @override
  State<StockHistoryScreen> createState() => _StockHistoryScreenState();
}

class _StockHistoryScreenState extends State<StockHistoryScreen> {
  final TextEditingController searchController = TextEditingController();

  List<Map<String, dynamic>> histories = [];
  List<Map<String, dynamic>> filteredHistories = [];
  List<Map<String, dynamic>> items = [];
  List<Map<String, dynamic>> suggestions = [];

  bool loading = true;
  bool downloading = false;
  bool showSuggestions = false;

  String searchText = '';
  String selectedItemId = 'ALL';

  @override
  void initState() {
    super.initState();
    loadData();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  // =========================================================
  // Load History and Items
  // =========================================================

  Future<void> loadData() async {
    if (!mounted) return;

    setState(() {
      loading = true;
    });

    try {
      final historyResponse = await supabase
          .from('transactions')
          .select('''
            id,
            item_id,
            type,
            qty,
            voucher_no,
            transaction_date,
            items (
              id,
              name,
              imc,
              unit
            )
          ''')
          .eq('type', 'RESTOCK')
          .order('transaction_date', ascending: false);

      final itemResponse = await supabase
          .from('items')
          .select('id, name, imc, unit')
          .order('name', ascending: true);

      histories = List<Map<String, dynamic>>.from(historyResponse);
      items = List<Map<String, dynamic>>.from(itemResponse);

      applyFilter();
    } catch (e) {
      if (!mounted) return;

      showMessage('Problem to load data: $e', isError: true);
    }

    if (!mounted) return;

    setState(() {
      loading = false;
    });
  }

  // =========================================================
  // Apply Search and Item Filter
  // =========================================================

  void applyFilter() {
    final search = searchText.trim().toLowerCase();

    final result = histories.where((history) {
      final item = history['items'] is Map
          ? Map<String, dynamic>.from(history['items'])
          : null;

      final itemId = history['item_id']?.toString() ?? '';

      final itemName = item?['name']?.toString().toLowerCase() ?? '';

      final imc = item?['imc']?.toString().toLowerCase() ?? '';

      final voucherNo = history['voucher_no']?.toString().toLowerCase() ?? '';

      final matchesItem = selectedItemId == 'ALL' || itemId == selectedItemId;

      final matchesSearch =
          search.isEmpty ||
          itemName.contains(search) ||
          imc.contains(search) ||
          voucherNo.contains(search);

      return matchesItem && matchesSearch;
    }).toList();

    // Search খালি থাকলে শুধু সর্বশেষ ১০টি দেখাবে
    if (search.isEmpty && selectedItemId == 'ALL') {
      filteredHistories = result.take(10).toList();
    } else {
      filteredHistories = result;
    }

    if (mounted) {
      setState(() {});
    }
  }

  // =========================================================
  // Search Suggestions
  // =========================================================

  void updateSuggestions(String value) {
    final query = value.trim().toLowerCase();

    searchText = value;

    if (query.isEmpty) {
      setState(() {
        suggestions = [];
        showSuggestions = false;
      });

      applyFilter();
      return;
    }

    final result = items
        .where((item) {
          final name = item['name']?.toString().toLowerCase() ?? '';
          final imc = item['IMC']?.toString().toLowerCase() ?? '';

          return name.contains(query) || imc.contains(query);
        })
        .take(6)
        .toList();

    setState(() {
      suggestions = result;
      showSuggestions = result.isNotEmpty;
    });

    applyFilter();
  }

  void selectSuggestion(Map<String, dynamic> item) {
    final name = item['name']?.toString() ?? '';

    searchController.text = name;
    searchController.selection = TextSelection.fromPosition(
      TextPosition(offset: searchController.text.length),
    );

    searchText = name;

    setState(() {
      showSuggestions = false;
      suggestions = [];
    });

    applyFilter();
  }

  void clearSearch() {
    searchController.clear();

    setState(() {
      searchText = '';
      suggestions = [];
      showSuggestions = false;
    });

    applyFilter();
  }

  // =========================================================
  // Date Format
  // =========================================================

  String formatDate(dynamic value) {
    if (value == null) return '-';

    try {
      final date = DateTime.parse(value.toString()).toLocal();

      String twoDigits(int number) {
        return number.toString().padLeft(2, '0');
      }

      return '${date.year}-'
          '${twoDigits(date.month)}-'
          '${twoDigits(date.day)} '
          '${twoDigits(date.hour)}:'
          '${twoDigits(date.minute)}';
    } catch (_) {
      return value.toString();
    }
  }

  // =========================================================
  // Number Format
  // =========================================================

  String formatQuantity(dynamic value) {
    if (value == null) return '0';

    final number = double.tryParse(value.toString()) ?? 0;

    if (number == number.roundToDouble()) {
      return number.toInt().toString();
    }

    return number.toStringAsFixed(2);
  }

  // =========================================================
  // SnackBar Message
  // =========================================================

  void showMessage(String message, {bool isError = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red.shade700 : Colors.green.shade700,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  // =========================================================
  // CSV Download
  // =========================================================

  Future<void> downloadHistory() async {
    if (filteredHistories.isEmpty) {
      showMessage('No history found', isError: true);
      return;
    }

    setState(() {
      downloading = true;
    });

    try {
      final rows = <List<dynamic>>[
        [
          'SL',
          'Voucher No',
          'Item Name',
          'IMC',
          'Quantity',
          'Unit',
          'Transaction Date',
          'Transaction Type',
        ],
      ];

      for (int i = 0; i < filteredHistories.length; i++) {
        final history = filteredHistories[i];

        final item = history['items'] is Map
            ? Map<String, dynamic>.from(history['items'])
            : null;

        rows.add([
          i + 1,
          history['voucher_no']?.toString() ?? '',
          item?['name']?.toString() ?? '',
          item?['IMC']?.toString() ?? '',
          history['qty']?.toString() ?? '0',
          item?['unit']?.toString() ?? '',
          formatDate(history['transaction_date']),
          history['type']?.toString() ?? '',
        ]);
      }

      final csvData = const ListToCsvConverter().convert(rows);

      Directory? downloadsDirectory;

      if (Platform.isWindows) {
        final userProfile = Platform.environment['USERPROFILE'];

        if (userProfile != null && userProfile.isNotEmpty) {
          final windowsDownloads = Directory('$userProfile\\Downloads');

          if (await windowsDownloads.exists()) {
            downloadsDirectory = windowsDownloads;
          }
        }
      }

      downloadsDirectory ??= await getDownloadsDirectory();
      downloadsDirectory ??= await getApplicationDocumentsDirectory();

      final now = DateTime.now();

      String twoDigits(int number) {
        return number.toString().padLeft(2, '0');
      }

      final fileName =
          'stock_history_'
          '${now.year}'
          '${twoDigits(now.month)}'
          '${twoDigits(now.day)}_'
          '${twoDigits(now.hour)}'
          '${twoDigits(now.minute)}'
          '${twoDigits(now.second)}.csv';

      final filePath = [
        downloadsDirectory.path,
        fileName,
      ].join(Platform.pathSeparator);

      final file = File(filePath);

      // UTF-8 BOM: Microsoft Excel-এ বাংলা সঠিকভাবে দেখানোর জন্য
      final csvWithBom = '\uFEFF$csvData';

      await file.writeAsString(csvWithBom, encoding: utf8, flush: true);

      if (!mounted) return;

      showMessage('History download successfully:\n$filePath');
    } catch (e) {
      if (!mounted) return;

      showMessage('Problem to download: $e', isError: true);
    }

    if (!mounted) return;

    setState(() {
      downloading = false;
    });
  }

  // =========================================================
  // Download Confirmation
  // =========================================================

  Future<void> confirmDownload() async {
    final isAll = selectedItemId == 'ALL';

    final selectedItem = isAll
        ? null
        : items.firstWhere(
            (item) => item['id'].toString() == selectedItemId,
            orElse: () => {},
          );

    final itemName = selectedItem?['name']?.toString() ?? '';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.download_outlined,
                  color: Colors.blue.shade700,
                ),
              ),
              const SizedBox(width: 10),
              const Text('History download'),
            ],
          ),
          content: Text(
            isAll
                ? 'All items ${filteredHistories.length}to download?'
                : 'Do you want to $itemName ${filteredHistories.length} history download?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              icon: const Icon(Icons.download),
              label: const Text('Download'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await downloadHistory();
    }
  }

  // =========================================================
  // Summary Card
  // =========================================================

  Widget summaryCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [color.withOpacity(0.95), color.withOpacity(0.70)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(0.18),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.20),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, color: Colors.white, size: 23),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.90),
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    value,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // Search Section
  // =========================================================

  Widget searchSection() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.035),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: Colors.indigo.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.manage_search, color: Color(0xff00A6C7),),
              ),
              const SizedBox(width: 10),
              const Text(
                'Search History',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
            ],
          ),

          const SizedBox(height: 15),

          TextField(
            controller: searchController,
            onChanged: updateSuggestions,
            decoration: InputDecoration(
              hintText: 'Search Voucher, Item Name or imc',
              prefixIcon: const Icon(Icons.search,color: Color(0xff00A6C7),),
              suffixIcon: searchText.isNotEmpty
                  ? IconButton(
                      onPressed: clearSearch,
                      icon: const Icon(Icons.clear),
                    )
                  : null,
              filled: true,
              fillColor: const Color(0xfff6f8fc),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 15,
                vertical: 15,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(
                  color: Colors.indigo.shade400,
                  width: 1.4,
                ),
              ),
            ),
          ),

          // Search Suggestion Dropdown
          if (showSuggestions && suggestions.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 6),
              constraints: const BoxConstraints(maxHeight: 270),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey.shade200),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.10),
                    blurRadius: 14,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: ListView.separated(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                itemCount: suggestions.length,
                separatorBuilder: (_, __) {
                  return Divider(height: 1, color: Colors.grey.shade200);
                },
                itemBuilder: (context, index) {
                  final item = suggestions[index];

                  final name = item['name']?.toString() ?? '';
                  final imc = item['imc']?.toString() ?? '-';
                  final unit = item['unit']?.toString() ?? '-';

                  return InkWell(
                    onTap: () {
                      selectSuggestion(item);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.indigo.shade400,
                                  Colors.purple.shade400,
                                ],
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.inventory_2_outlined,
                              color: Colors.white,
                              size: 21,
                            ),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'IMC: $imc • Unit: $unit',
                                  style: TextStyle(
                                    color: Colors.grey.shade600,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.arrow_forward_ios,
                            size: 14,
                            color: Colors.grey.shade400,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

          const SizedBox(height: 15),

          DropdownButtonFormField<String>(
            value: selectedItemId,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: 'Item Filter',
              prefixIcon: const Icon(Icons.filter_alt_outlined,color: Color(0xff00A6C7),),
              filled: true,
              fillColor: const Color(0xfff6f8fc),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
            items: [
              const DropdownMenuItem<String>(
                value: 'ALL',
                child: Text('All Items'),
              ),
              ...items.map((item) {
                return DropdownMenuItem<String>(
                  value: item['id'].toString(),
                  child: Text(
                    '${item['name']}'
                    '${item['imce'] != null ? ' - ${item['imc']}' : ''}',
                    overflow: TextOverflow.ellipsis,
                  ),
                );
              }),
            ],
            onChanged: (value) {
              if (value == null) return;

              setState(() {
                selectedItemId = value;
              });

              applyFilter();
            },
          ),
        ],
      ),
    );
  }

  // =========================================================
  // History Card
  // =========================================================

  Widget historyCard(Map<String, dynamic> history, int index) {
    final item = history['items'] is Map
        ? Map<String, dynamic>.from(history['items'])
        : null;

    final itemName = item?['name']?.toString() ?? 'Unknown Item';

    final imc = item?['imc']?.toString() ?? '-';
    final unit = item?['unit']?.toString() ?? '';

    final voucherNo = history['voucher_no']?.toString() ?? '-';

    final qty = formatQuantity(history['qty']);
    final date = formatDate(history['transaction_date']);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.045),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Number / Icon
            Column(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Colors.indigo.shade500, Colors.purple.shade400],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: const Icon(
                    Icons.inventory_2_outlined,
                    color: Colors.white,
                    size: 25,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '#${index + 1}',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade500,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),

            const SizedBox(width: 14),

            // Main Information
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          itemName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: Color(0xff202124),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'RESTOCK',
                          style: TextStyle(
                            color: Colors.green.shade700,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 5),

                  Text(
                    'IMC: $imc',
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                  ),

                  const SizedBox(height: 12),

                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      infoBadge(
                        icon: Icons.receipt_long_outlined,
                        text: 'Voucher: $voucherNo',
                        color: Colors.blue,
                      ),
                      infoBadge(
                        icon: Icons.calendar_month_outlined,
                        text: date,
                        color: Colors.orange,
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(width: 12),

            // Quantity
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.green.shade500, Colors.teal.shade400],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(15),
                boxShadow: [
                  BoxShadow(
                    color: Colors.green.withOpacity(0.18),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text(
                    'ADDED',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '+$qty',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    unit,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget infoBadge({
    required IconData icon,
    required String text,
    required MaterialColor color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
      decoration: BoxDecoration(
        color: color.shade50,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: color.shade100),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color.shade700),
          const SizedBox(width: 5),
          Text(
            text,
            style: TextStyle(
              color: color.shade700,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // Empty State
  // =========================================================

  Widget emptyState() {
    final searching = searchText.trim().isNotEmpty;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 90,
              height: 90,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.indigo.shade50, Colors.purple.shade50],
                ),
                shape: BoxShape.circle,
              ),
              child: Icon(
                searching ? Icons.search_off : Icons.history_toggle_off,
                size: 45,
                color: Colors.indigo.shade400,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              searching ? 'No result found' : 'Stock history not available',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              searching
                  ? 'Please try another item name, imc or voucher number'
                  : 'Restock history',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // Build
  // =========================================================

  @override
  Widget build(BuildContext context) {
    final totalHistory = histories.length;
    final visibleHistory = filteredHistories.length;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,

      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xff202124),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Color(0xff00A6C7),

                borderRadius: BorderRadius.circular(11),
              ),
              child: const Icon(Icons.history, color: Colors.white, size: 21),
            ),
            const SizedBox(width: 10),
            const Text(
              'Stock History',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: loading ? null : loadData,
            icon: const Icon(Icons.refresh,color: Color(0xff00A6C7),),
          ),
          const SizedBox(width: 4),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: downloading
                ? const Center(
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : IconButton(
                    tooltip: 'Download',
                    onPressed: confirmDownload,
                    icon: const Icon(Icons.download_outlined,color: Color(0xff00A6C7),),
                  ),
          ),
        ],
      ),

      body: loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: loadData,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(18),
                children: [
                  // Gradient Header
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: Color(0xff00A6C7),

                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.indigo.withOpacity(0.22),
                          blurRadius: 18,
                          offset: const Offset(0, 7),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Stock Movement',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 23,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 7),
                              Text(
                                'Show all restock transaction',
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.82),
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          width: 65,
                          height: 65,
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.15),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.inventory_2_outlined,
                            color: Colors.white,
                            size: 34,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // Summary Cards
                  Row(
                    children: [
                      summaryCard(
                        title: 'Total History',
                        value: totalHistory.toString(),
                        icon: Icons.history,
                          color: Color(0xff00A6C7),
                      ),
                      const SizedBox(width: 12),
                      summaryCard(
                        title: 'Result History',
                        value: visibleHistory.toString(),
                        icon: Icons.visibility_outlined,
                        color: Color(0xff00A6C7),
                      ),
                    ],
                  ),

                  const SizedBox(height: 18),

                  // Search and Filter
                  searchSection(),

                  const SizedBox(height: 18),

                  Row(
                    children: [
                      Container(
                        width: 5,
                        height: 23,
                        decoration: BoxDecoration(
                          color: Color(0xff00A6C7),

                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      const SizedBox(width: 9),
                      const Text(
                        'Recent Transactions',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        searchText.trim().isEmpty && selectedItemId == 'ALL'
                            ? 'Latest 10'
                            : '$visibleHistory items',
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 13),

                  filteredHistories.isEmpty
                      ? SizedBox(height: 300, child: emptyState())
                      : Column(
                          children: [
                            for (int i = 0; i < filteredHistories.length; i++)
                              historyCard(filteredHistories[i], i),
                          ],
                        ),
                ],
              ),
            ),
    );
  }
}
