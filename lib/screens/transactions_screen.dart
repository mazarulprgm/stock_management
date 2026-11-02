import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../main.dart';

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key});

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  List<Map<String, dynamic>> transactions = [];

  // ==================================================
  // TRANSACTION KEY
  // ==================================================
  String getTransactionKey(Map<String, dynamic> transaction) {
    return transaction['id']?.toString() ?? transaction.hashCode.toString();
  }

  // ==================================================
  // ITEM ID
  // ==================================================
  String getTransactionItemId(Map<String, dynamic> transaction) {
    final itemData = transaction['items'];

    if (itemData is Map) {
      return itemData['id']?.toString() ?? '';
    }

    return transaction['item_id']?.toString() ?? '';
  }

  // ==================================================
  // CURRENT ITEM QUANTITY
  // ==================================================
  num getCurrentItemQuantity(Map<String, dynamic> transaction) {
    final itemData = transaction['items'];

    if (itemData is Map) {
      return num.tryParse(itemData['quantity']?.toString() ?? '0') ?? 0;
    }

    return 0;
  }

  // ==================================================
  // BUILD HISTORICAL REMAINING STOCK
  // ==================================================
  Map<String, num> buildRemainingMap() {
    final Map<String, num> remainingMap = {};

    // একই Item-এর সব transaction একসাথে রাখা হবে
    final Map<String, List<Map<String, dynamic>>> groupedTransactions = {};

    for (final transaction in transactions) {
      final itemId = getTransactionItemId(transaction);

      if (itemId.isEmpty) continue;

      groupedTransactions.putIfAbsent(itemId, () => []).add(transaction);
    }

    // প্রতিটি Item-এর জন্য হিসাব করা হবে
    for (final entry in groupedTransactions.entries) {
      final itemTransactions = [...entry.value];

      // সর্বশেষ transaction আগে থাকবে
      itemTransactions.sort((a, b) {
        final dateA =
            DateTime.tryParse(a['transaction_date']?.toString() ?? '') ??
            DateTime(1970);

        final dateB =
            DateTime.tryParse(b['transaction_date']?.toString() ?? '') ??
            DateTime(1970);

        return dateB.compareTo(dateA);
      });

      // সর্বশেষ বর্তমান stock
      num balance = getCurrentItemQuantity(itemTransactions.first);

      // Latest থেকে পুরোনোর দিকে হিসাব
      for (final transaction in itemTransactions) {
        final qty = num.tryParse(transaction['qty']?.toString() ?? '0') ?? 0;

        final type = transaction['type']?.toString().toUpperCase() ?? '';

        /*
       * বর্তমানে balance হলো transaction-এর পরে
       * থাকা Remaining Stock।
       *
       * তাই এই balance-ই ঐ transaction-এর
       * historical Remaining।
       */
        remainingMap[getTransactionKey(transaction)] = balance;

        // আগের transaction-এর balance বের করা
        if (type == 'ISSUE') {
          // ISSUE হলে আগের stock বেশি ছিল
          balance += qty;
        } else if (type == 'RESTOCK') {
          // RESTOCK হলে আগের stock কম ছিল
          balance -= qty;
        }
      }
    }

    return remainingMap;
  }

  bool loading = true;
  bool exporting = false;

  String searchText = '';
  String selectedType = 'ALL';

  DateTime? fromDate;
  DateTime? toDate;

  @override
  void initState() {
    super.initState();
    loadTransactions();
  }

  // ==================================================
  // LOAD TRANSACTIONS
  // ==================================================
  Future<void> loadTransactions() async {
    try {
      setState(() {
        loading = true;
      });

      final response = await supabase
          .from('transactions')
          .select('''
      *,
      items (
        id,
        name,
        imc,
        unit,
        quantity
      ),
      workers (
        id,
        name,
        designation
      )
    ''')
          .order('transaction_date', ascending: false);

      if (!mounted) return;

      setState(() {
        transactions = List<Map<String, dynamic>>.from(response);
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        loading = false;
      });

      showMessage('Transaction load failed: $e', isError: true);
    }
  }

  // ==================================================
  // DATE PICKER
  // ==================================================
  Future<void> selectFromDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: fromDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: 'Select From Date',
    );

    if (selected == null) return;

    setState(() {
      fromDate = DateTime(selected.year, selected.month, selected.day);
    });
  }

  Future<void> selectToDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: toDate ?? fromDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: 'Select To Date',
    );

    if (selected == null) return;

    setState(() {
      toDate = DateTime(selected.year, selected.month, selected.day);
    });
  }

  void clearDateFilter() {
    setState(() {
      fromDate = null;
      toDate = null;
    });
  }

  // ==================================================
  // DATE RANGE VALIDATION
  // ==================================================
  bool isDateRangeValid() {
    if (fromDate == null || toDate == null) {
      return true;
    }

    return !toDate!.isBefore(fromDate!);
  }

  num get totalIssueQuantity {
    return filteredTransactions
        .where(
          (transaction) =>
              transaction['type']?.toString().toUpperCase() == 'ISSUE',
        )
        .fold<num>(
          0,
          (sum, transaction) =>
              sum + (num.tryParse(transaction['qty']?.toString() ?? '0') ?? 0),
        );
  }

  num get totalRestockQuantity {
    return filteredTransactions
        .where(
          (transaction) =>
              transaction['type']?.toString().toUpperCase() == 'RESTOCK',
        )
        .fold<num>(
          0,
          (sum, transaction) =>
              sum + (num.tryParse(transaction['qty']?.toString() ?? '0') ?? 0),
        );
  }

  // ==================================================
  // FILTERED TRANSACTIONS
  // ==================================================
  List<Map<String, dynamic>> get filteredTransactions {
    return transactions.where((transaction) {
      final type = transaction['type']?.toString() ?? '';

      final itemData = transaction['items'];

      final itemName = itemData is Map
          ? itemData['name']?.toString() ?? ''
          : '';

      final issuer = transaction['issuer_name']?.toString() ?? '';

      final voucher = transaction['voucher_no']?.toString() ?? '';

      final note = transaction['note']?.toString() ?? '';

      final query = searchText.toLowerCase().trim();

      final matchesSearch =
          query.isEmpty ||
          itemName.toLowerCase().contains(query) ||
          issuer.toLowerCase().contains(query) ||
          voucher.toLowerCase().contains(query) ||
          note.toLowerCase().contains(query) ||
          type.toLowerCase().contains(query);

      final matchesType = selectedType == 'ALL' || type == selectedType;

      // --------------------------------------------------
      // DATE FILTER
      // --------------------------------------------------
      bool matchesDate = true;

      final transactionDate = DateTime.tryParse(
        transaction['transaction_date']?.toString() ?? '',
      );

      if (transactionDate != null) {
        if (fromDate != null) {
          final startDate = DateTime(
            fromDate!.year,
            fromDate!.month,
            fromDate!.day,
          );

          if (transactionDate.isBefore(startDate)) {
            matchesDate = false;
          }
        }

        if (toDate != null) {
          final endDate = DateTime(
            toDate!.year,
            toDate!.month,
            toDate!.day,
            23,
            59,
            59,
            999,
          );

          if (transactionDate.isAfter(endDate)) {
            matchesDate = false;
          }
        }
      }

      return matchesSearch && matchesType && matchesDate;
    }).toList();
  }

  // ==================================================
  // DATE FORMAT
  // ==================================================
  String formatDate(dynamic value) {
    if (value == null) return '-';

    try {
      final date = DateTime.parse(value.toString());

      return DateFormat('dd MMM yyyy, hh:mm a').format(date);
    } catch (_) {
      return value.toString();
    }
  }

  String formatShortDate(DateTime? date) {
    if (date == null) return 'Select date';

    return DateFormat('dd MMM yyyy').format(date);
  }

  String shortDate(dynamic value) {
    if (value == null) return '-';

    try {
      final date = DateTime.parse(value.toString());

      return DateFormat('dd-MM-yyyy').format(date);
    } catch (_) {
      return '-';
    }
  }

  // ==================================================
  // NUMBER FORMAT
  // ==================================================
  String formatNumber(dynamic value) {
    if (value == null) return '0';

    final number = num.tryParse(value.toString());

    if (number == null) return value.toString();

    if (number % 1 == 0) {
      return number.toInt().toString();
    }

    return number.toStringAsFixed(2);
  }

  // ==================================================
  // MESSAGE
  // ==================================================
  void showMessage(String message, {bool isError = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // ==================================================
  // ITEM NAME
  // ==================================================
  String getItemName(Map<String, dynamic> transaction) {
    final itemData = transaction['items'];

    if (itemData is Map) {
      return itemData['name']?.toString() ?? 'Unknown Item';
    }

    return 'Unknown Item';
  }

  // ==================================================
  // ITEM UNIT
  // ==================================================
  String getItemUnit(Map<String, dynamic> transaction) {
    final itemData = transaction['items'];

    if (itemData is Map) {
      return itemData['unit']?.toString() ?? '';
    }

    return '';
  }

  // ==================================================
  // WORKER NAME
  // ==================================================
  String getWorkerName(Map<String, dynamic> transaction) {
    final workerData = transaction['workers'];

    if (workerData is Map) {
      return workerData['name']?.toString() ??
          transaction['issuer_name']?.toString() ??
          '-';
    }

    return transaction['issuer_name']?.toString() ?? '-';
  }

  // ==================================================
  // PDF GENERATION
  // ==================================================
  Future<Uint8List> generatePdf() async {
    final pdf = pw.Document();

    final data = filteredTransactions;

    final remainingMap = buildRemainingMap();

    final issueCount = data
        .where((item) => item['type']?.toString().toUpperCase() == 'ISSUE')
        .length;

    final restockCount = data
        .where((item) => item['type']?.toString().toUpperCase() == 'RESTOCK')
        .length;

    // ISSUE মোট Quantity
    final num issueQuantity = data
        .where((item) => item['type']?.toString().toUpperCase() == 'ISSUE')
        .fold<num>(0, (sum, item) {
          final qty = num.tryParse(item['qty']?.toString() ?? '0') ?? 0;
          return sum + qty;
        });

    // RESTOCK মোট Quantity
    final num restockQuantity = data
        .where((item) => item['type']?.toString().toUpperCase() == 'RESTOCK')
        .fold<num>(0, (sum, item) {
          final qty = num.tryParse(item['qty']?.toString() ?? '0') ?? 0;
          return sum + qty;
        });

    // ISSUE + RESTOCK মোট Quantity
    final num totalQuantity = data.fold<num>(0, (sum, item) {
      final qty = num.tryParse(item['qty']?.toString() ?? '0') ?? 0;
      return sum + qty;
    });

    // বর্তমানে সব ইউনিক Item-এর Remaining Quantity
    final Set<String> countedItemIds = {};
    num remainingQuantity = 0;

    for (final transaction in transactions) {
      final itemData = transaction['items'];

      if (itemData is Map) {
        final itemId = itemData['id']?.toString() ?? '';

        if (itemId.isNotEmpty && countedItemIds.add(itemId)) {
          remainingQuantity +=
              num.tryParse(itemData['quantity']?.toString() ?? '0') ?? 0;
        }
      }
    }

    String dateRangeText;

    if (fromDate != null && toDate != null) {
      dateRangeText =
          '${formatShortDate(fromDate)} - ${formatShortDate(toDate)}';
    } else if (fromDate != null) {
      dateRangeText = 'From ${formatShortDate(fromDate)}';
    } else if (toDate != null) {
      dateRangeText = 'Up to ${formatShortDate(toDate)}';
    } else {
      dateRangeText = 'All Dates';
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),

        // ==================================================
        // PDF HEADER
        // ==================================================
        header: (context) {
          return pw.Container(
            padding: const pw.EdgeInsets.only(bottom: 12),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: PdfColors.blue, width: 2),
              ),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'WORKSHOP IMS',
                      style: pw.TextStyle(
                        fontSize: 20,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.blue900,
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      'Inventory Management System',
                      style: const pw.TextStyle(
                        fontSize: 9,
                        color: PdfColors.grey700,
                      ),
                    ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'TRANSACTION HISTORY',
                      style: pw.TextStyle(
                        fontSize: 13,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.blue700,
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      'Date: $dateRangeText',
                      style: const pw.TextStyle(
                        fontSize: 8,
                        color: PdfColors.grey700,
                      ),
                    ),
                    pw.SizedBox(height: 3),
                    pw.Text(
                      'Generated: ${DateFormat('dd MMM yyyy, hh:mm a').format(DateTime.now())}',
                      style: const pw.TextStyle(
                        fontSize: 8,
                        color: PdfColors.grey700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },

        // ==================================================
        // PDF FOOTER
        // ==================================================
        footer: (context) {
          return pw.Container(
            padding: const pw.EdgeInsets.only(top: 10),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Workshop IMS - Transaction Report',
                  style: const pw.TextStyle(
                    fontSize: 8,
                    color: PdfColors.grey600,
                  ),
                ),
                pw.Text(
                  'Page ${context.pageNumber} of ${context.pagesCount}',
                  style: const pw.TextStyle(
                    fontSize: 8,
                    color: PdfColors.grey600,
                  ),
                ),
              ],
            ),
          );
        },

        build: (context) {
          return [
            // ==================================================
            // SUMMARY
            // ==================================================
            pw.Row(
              children: [
                _pdfSummaryBox(
                  title: 'Total Records',
                  value: '${data.length}\n${formatNumber(totalQuantity)} Qty',
                  color: PdfColors.blue,
                ),
                pw.SizedBox(width: 8),
                _pdfSummaryBox(
                  title: 'Issue',
                  value: '$issueCount\n${formatNumber(issueQuantity)} Qty',
                  color: PdfColors.red,
                ),
                pw.SizedBox(width: 8),
                _pdfSummaryBox(
                  title: 'Restock',
                  value: '$restockCount\n${formatNumber(restockQuantity)} Qty',
                  color: PdfColors.green,
                ),
              ],
            ),

            pw.SizedBox(height: 20),

            pw.Text(
              'Transaction Records',
              style: pw.TextStyle(
                fontSize: 14,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.blue900,
              ),
            ),

            pw.SizedBox(height: 10),

            if (data.isEmpty)
              pw.Center(
                child: pw.Padding(
                  padding: const pw.EdgeInsets.all(30),
                  child: pw.Text(
                    'No transaction records found.',
                    style: const pw.TextStyle(
                      fontSize: 12,
                      color: PdfColors.grey700,
                    ),
                  ),
                ),
              )
            else
              pw.TableHelper.fromTextArray(
                border: pw.TableBorder.all(
                  color: PdfColors.grey300,
                  width: 0.5,
                ),
                headerDecoration: const pw.BoxDecoration(
                  color: PdfColors.blue900,
                ),
                headerStyle: pw.TextStyle(
                  color: PdfColors.white,
                  fontSize: 8,
                  fontWeight: pw.FontWeight.bold,
                ),
                cellStyle: const pw.TextStyle(
                  fontSize: 7.5,
                  color: PdfColors.grey900,
                ),
                cellPadding: const pw.EdgeInsets.all(6),

                columnWidths: {
                  0: const pw.FlexColumnWidth(1.2),
                  1: const pw.FlexColumnWidth(2.3),
                  2: const pw.FlexColumnWidth(0.9),
                  3: const pw.FlexColumnWidth(1.0),
                  4: const pw.FlexColumnWidth(1.5),
                  5: const pw.FlexColumnWidth(1.2),
                  6: const pw.FlexColumnWidth(1.5),
                  7: const pw.FlexColumnWidth(1.2),
                },

                headers: [
                  'Date',
                  'Item',
                  'Qty',
                  'Type',
                  'Worker',
                  'Voucher',
                  'Note',
                  'Remaining',
                ],

                data: data.map((transaction) {
                  final type =
                      transaction['type']?.toString().toUpperCase() ?? '-';

                  final remaining =
                      remainingMap[getTransactionKey(transaction)] ?? 0;

                  return [
                    shortDate(transaction['transaction_date']),
                    getItemName(transaction),
                    '${formatNumber(transaction['qty'])} ${getItemUnit(transaction)}',
                    type,
                    getWorkerName(transaction),
                    transaction['voucher_no']?.toString() ?? '-',
                    transaction['note']?.toString() ?? '-',
                    '${formatNumber(remaining)} ${getItemUnit(transaction)}',
                  ];
                }).toList(),
              ),
          ];
        },
      ),
    );

    return pdf.save();
  }

  // ==================================================
  // PDF SUMMARY BOX
  // ==================================================
  pw.Widget _pdfSummaryBox({
    required String title,
    required String value,
    required PdfColor color,
  }) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          color: color.shade(0.92),
          borderRadius: pw.BorderRadius.circular(6),
          border: pw.Border.all(color: color, width: 1),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              title,
              style: pw.TextStyle(
                fontSize: 8,
                color: color,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 5),
            pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 16,
                color: color,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==================================================
  // DOWNLOAD PDF
  // ==================================================
  Future<void> downloadPdf() async {
    if (exporting) return;

    if (!isDateRangeValid()) {
      showMessage('From Date obviously before To Date', isError: true);
      return;
    }

    try {
      setState(() {
        exporting = true;
      });

      final bytes = await generatePdf();

      await Printing.sharePdf(
        bytes: bytes,
        filename:
            'transaction_history_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.pdf',
      );

      if (mounted) {
        showMessage('PDF made successfully');
      }
    } catch (e) {
      if (mounted) {
        showMessage('No found PDF: $e', isError: true);
      }
    } finally {
      if (mounted) {
        setState(() {
          exporting = false;
        });
      }
    }
  }

  // ==================================================
  // TRANSACTION CARD
  // ==================================================
  Widget transactionCard(Map<String, dynamic> transaction) {
    final type = transaction['type']?.toString().toUpperCase() ?? '';

    final isIssue = type == 'ISSUE';

    final itemData = transaction['items'];

    final remaining = itemData is Map
        ? formatNumber(itemData['quantity'])
        : '-';

    final itemName = getItemName(transaction);

    final qty = formatNumber(transaction['qty']);

    final unit = getItemUnit(transaction);

    final workerName = getWorkerName(transaction);

    final voucher = transaction['voucher_no']?.toString() ?? '';

    final note = transaction['note']?.toString() ?? '';

    final transactionDate = transaction['transaction_date']?.toString() ?? '';

    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ==================================================
            // ITEM NAME + TYPE
            // ==================================================
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    itemName,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),

                const SizedBox(width: 8),

                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: isIssue ? Colors.red.shade50 : Colors.green.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    type,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: isIssue
                          ? Colors.red.shade700
                          : Colors.green.shade700,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // ==================================================
            // QUANTITY
            // ==================================================
            Row(
              children: [
                Icon(
                  isIssue
                      ? Icons.arrow_upward_rounded
                      : Icons.arrow_downward_rounded,
                  size: 18,
                  color: isIssue ? Colors.red.shade700 : Colors.green.shade700,
                ),

                const SizedBox(width: 6),

                Text(
                  'Quantity: $qty $unit',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: isIssue
                        ? Colors.red.shade700
                        : Colors.green.shade700,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8),

            // ==================================================
            // WORKER
            // ==================================================
            if (workerName.isNotEmpty)
              Row(
                children: [
                  Icon(
                    Icons.person_outline,
                    size: 17,
                    color: Colors.grey.shade700,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Worker: $workerName',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade800,
                      ),
                    ),
                  ),
                ],
              ),

            const SizedBox(height: 6),

            // ==================================================
            // DATE
            // ==================================================
            if (transactionDate.isNotEmpty)
              Row(
                children: [
                  Icon(
                    Icons.calendar_today_outlined,
                    size: 16,
                    color: Colors.grey.shade700,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    transactionDate,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                  ),
                ],
              ),

            // ==================================================
            // VOUCHER
            // ==================================================
            if (voucher.isNotEmpty) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(
                    Icons.receipt_long_outlined,
                    size: 16,
                    color: Colors.grey.shade700,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Voucher: $voucher',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                  ),
                ],
              ),
            ],

            // ==================================================
            // NOTE
            // ==================================================
            if (note.isNotEmpty) ...[
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.notes_outlined,
                    size: 16,
                    color: Colors.grey.shade700,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Note: $note',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 10),

            // ==================================================
            // REMAINING STOCK
            // ==================================================
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: Colors.orange.shade100),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.inventory_2_outlined,
                    size: 17,
                    color: Colors.orange.shade800,
                  ),

                  const SizedBox(width: 7),

                  Expanded(
                    child: Text(
                      'Remaining: $remaining $unit',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Colors.orange.shade800,
                      ),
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

  // ==================================================
  // DATE SELECTOR WIDGET
  // ==================================================
  Widget dateSelector({
    required String title,
    required DateTime? date,
    required VoidCallback onTap,
    required IconData icon,
    required Color color,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: date != null ? color : Colors.grey.shade300,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, color: color, size: 20),

              const SizedBox(width: 9),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xff6b7280),
                        fontWeight: FontWeight.w600,
                      ),
                    ),

                    const SizedBox(height: 4),

                    Text(
                      formatShortDate(date),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: date != null
                            ? const Color(0xff202938)
                            : Colors.grey,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = filteredTransactions;

    final issueTransactions = data
        .where((item) => item['type']?.toString().toUpperCase() == 'ISSUE')
        .toList();

    final restockTransactions = data
        .where((item) => item['type']?.toString().toUpperCase() == 'RESTOCK')
        .toList();

    final issueCount = issueTransactions.length;
    final restockCount = restockTransactions.length;

    final issueQuantity = issueTransactions.fold<num>(
      0,
      (sum, item) => sum + (num.tryParse(item['qty']?.toString() ?? '0') ?? 0),
    );

    final restockQuantity = restockTransactions.fold<num>(
      0,
      (sum, item) => sum + (num.tryParse(item['qty']?.toString() ?? '0') ?? 0),
    );

    final totalQuantity = data.fold<num>(
      0,
      (sum, item) => sum + (num.tryParse(item['qty']?.toString() ?? '0') ?? 0),
    );

    // বর্তমান Items table-এর মোট Remaining Stock
    final Map<String, num> remainingByItem = {};

    for (final transaction in data) {
      final itemData = transaction['items'];

      if (itemData is Map) {
        final itemId = itemData['id']?.toString();

        if (itemId != null && itemId.isNotEmpty) {
          remainingByItem[itemId] =
              num.tryParse(itemData['quantity']?.toString() ?? '0') ?? 0;
        }
      }
    }

    final remainingQuantity = remainingByItem.values.fold<num>(
      0,
      (sum, quantity) => sum + quantity,
    );

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,

      appBar: AppBar(
        title: const Text(
          'Transaction History',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xff202938),
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: loadTransactions,
            icon: const Icon(Icons.refresh_rounded,color: Color(0xff00A6C7),),
          ),

          Padding(
            padding: const EdgeInsets.only(right: 12, top: 8, bottom: 8),
            child: ElevatedButton.icon(
              onPressed: exporting ? null : downloadPdf,
              icon: exporting
                  ? const SizedBox(
                      width: 17,
                      height: 17,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.picture_as_pdf_rounded, size: 18),
              label: Text(exporting ? 'Preparing...' : 'Download PDF'),
              style: ElevatedButton.styleFrom(
                backgroundColor:  Color(0xff00A6C7),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),

      body: loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: loadTransactions,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(18),
                children: [
                  // ==================================================
                  // HEADER
                  // ==================================================
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Color(0xff00A6C7),

                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 54,
                          height: 54,
                          decoration: BoxDecoration(
                            color: Color(0xff00A6C7),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Icon(
                            Icons.history_rounded,
                            color: Colors.white,
                            size: 29,
                          ),
                        ),

                        const SizedBox(width: 15),

                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'All Transactions',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 21,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              SizedBox(height: 5),
                              Text(
                                'Complete inventory movement history',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // ==================================================
                  // DATE RANGE SECTION
                  // ==================================================
                  Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.date_range_rounded,
                              color: Color(0xff00A6C7),
                              size: 21,
                            ),

                            const SizedBox(width: 8),

                            const Expanded(
                              child: Text(
                                'PDF Date Range',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xff202938),
                                ),
                              ),
                            ),

                            if (fromDate != null || toDate != null)
                              TextButton(
                                onPressed: clearDateFilter,
                                child: const Text('Clear'),
                              ),
                          ],
                        ),

                        const SizedBox(height: 12),

                        Row(
                          children: [
                            dateSelector(
                              title: 'FROM DATE',
                              date: fromDate,
                              onTap: selectFromDate,
                              icon: Icons.calendar_month_rounded,
                                color: Color(0xff00A6C7),
                            ),

                            const SizedBox(width: 10),

                            dateSelector(
                              title: 'TO DATE',
                              date: toDate,
                              onTap: selectToDate,
                              icon: Icons.event_available_rounded,
                              color: Color(0xff00A6C7),
                            ),
                          ],
                        ),

                        if (!isDateRangeValid()) ...[
                          const SizedBox(height: 10),
                          const Text(
                            'From Date obviously before To Date',
                            style: TextStyle(
                              color: Colors.red,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // ==================================================
                  // SUMMARY
                  // ==================================================
                  Row(
                    children: [
                      Expanded(
                        child: _summaryCard(
                          title: 'Total',
                          value: data.length.toString(),
                          subtitle: '${formatNumber(totalQuantity)} Qty',
                          icon: Icons.receipt_long_rounded,
                          color: Color(0xff00A6C7),
                        ),
                      ),

                      const SizedBox(width: 10),

                      Expanded(
                        child: _summaryCard(
                          title: 'Issue',
                          value: issueCount.toString(),
                          subtitle: '${formatNumber(issueQuantity)} Qty',
                          icon: Icons.arrow_upward_rounded,
                          color: Color(0xff00A6C7),
                        ),
                      ),

                      const SizedBox(width: 10),

                      Expanded(
                        child: _summaryCard(
                          title: 'Restock',
                          value: restockCount.toString(),
                          subtitle: '${formatNumber(restockQuantity)} Qty',
                          icon: Icons.arrow_downward_rounded,
                          color: Color(0xff00A6C7),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.orange.shade200),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.orange.shade50,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.inventory_2_outlined,
                            color: Color(0xff00A6C7),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Remaining Stock',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Color(0xff6b7280),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${formatNumber(remainingQuantity)} Qty',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.orange.shade800,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.inventory_outlined,
                          color: Color(0xff00A6C7),
                          size: 28,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // ==================================================
                  // SEARCH
                  // ==================================================
                  TextField(
                    onChanged: (value) {
                      setState(() {
                        searchText = value;
                      });
                    },
                    decoration: InputDecoration(
                      hintText: 'Search item, worker, voucher...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: searchText.isNotEmpty
                          ? IconButton(
                              onPressed: () {
                                setState(() {
                                  searchText = '';
                                });
                              },
                              icon: const Icon(Icons.clear_rounded),
                            )
                          : null,
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: Colors.grey.shade200),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Colors.blue),
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // ==================================================
                  // TYPE FILTER
                  // ==================================================
                  Row(
                    children: [
                      _filterButton(title: 'All', value: 'ALL'),

                      const SizedBox(width: 8),

                      _filterButton(title: 'Issue', value: 'ISSUE'),

                      const SizedBox(width: 8),

                      _filterButton(title: 'Restock', value: 'RESTOCK'),
                    ],
                  ),

                  const SizedBox(height: 18),

                  // ==================================================
                  // TRANSACTION LIST
                  // ==================================================
                  if (data.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(35),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const Column(
                        children: [
                          Icon(
                            Icons.history_toggle_off_rounded,
                            size: 55,
                            color: Color(0xff00A6C7),
                          ),
                          SizedBox(height: 12),
                          Text(
                            'No found Transaction',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ...data.map((transaction) => transactionCard(transaction)),
                ],
              ),
            ),
    );
  }

  // ==================================================
  // SUMMARY CARD
  // ==================================================
  Widget _summaryCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  title,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xff6b7280),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          Text(
            value,
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),

          const SizedBox(height: 3),

          Text(
            subtitle,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color.withOpacity(0.75),
            ),
          ),
        ],
      ),
    );
  }

  // ==================================================
  // FILTER BUTTON
  // ==================================================
  Widget _filterButton({required String title, required String value}) {
    final selected = selectedType == value;

    final Color color = value == 'ISSUE'
        ? Colors.red
        : value == 'RESTOCK'
        ? Colors.green
        : Colors.blue;

    return InkWell(
      onTap: () {
        setState(() {
          selectedType = value;
        });
      },
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? color.withOpacity(0.12) : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? color : Colors.grey.shade300),
        ),
        child: Text(
          title,
          style: TextStyle(
            color: selected ? color : const Color(0xff6b7280),
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}
