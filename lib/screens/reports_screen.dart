import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:file_picker/file_picker.dart';

import '../main.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  List<Map<String, dynamic>> dailyData = [];
  List<Map<String, dynamic>> weeklyData = [];
  List<Map<String, dynamic>> monthlyData = [];

  bool loading = true;
  String? errorMessage;

  @override
  void initState() {
    super.initState();

    _tabController = TabController(length: 3, vsync: this);

    loadReports();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Map<String, dynamic>? getJobData(Map<String, dynamic> transaction) {
    final job = transaction['jobs'];

    if (job is Map<String, dynamic>) {
      return job;
    }

    if (job is Map) {
      return Map<String, dynamic>.from(job);
    }

    if (job is List && job.isNotEmpty && job.first is Map) {
      return Map<String, dynamic>.from(job.first);
    }

    return null;
  }

  String getJobPrefix(Map<String, dynamic> transaction) {
    final job = getJobData(transaction);

    final jobNo = job?['job_no']?.toString().toUpperCase().trim() ?? '';

    if (jobNo.startsWith('CR')) return 'CR';
    if (jobNo.startsWith('DR')) return 'DR';
    if (jobNo.startsWith('OPS')) return 'OPS';
    if (jobNo.startsWith('SUB')) return 'SUB';

    return 'OTHER';
  }

  Map<String, List<Map<String, dynamic>>> groupTransactionsByPrefix(
    List<Map<String, dynamic>> transactions,
  ) {
    final grouped = <String, List<Map<String, dynamic>>>{
      'CR': [],
      'DR': [],
      'OPS': [],
      'SUB': [],
      'OTHER': [],
    };

    for (final transaction in transactions) {
      final prefix = getJobPrefix(transaction);

      grouped[prefix]!.add(transaction);
    }

    return grouped;
  }

  Color prefixColor(String prefix) {
    switch (prefix) {
      case 'CR':
        return Colors.blue;
      case 'DR':
        return Colors.deepPurple;
      case 'OPS':
        return Colors.orange;
      case 'SUB':
        return Colors.teal;
      default:
        return Colors.grey;
    }
  }

  IconData prefixIcon(String prefix) {
    switch (prefix) {
      case 'CR':
        return Icons.construction;
      case 'DR':
        return Icons.build_circle;
      case 'OPS':
        return Icons.engineering;
      case 'SUB':
        return Icons.account_tree;
      default:
        return Icons.inventory_2;
    }
  }

  Widget buildPrefixSection({
    required String prefix,
    required List<Map<String, dynamic>> transactions,
  }) {
    if (transactions.isEmpty) {
      return const SizedBox.shrink();
    }

    final color = prefixColor(prefix);
    final icon = prefixIcon(prefix);

    final summary = generateSummary(transactions);
    final totalQuantity = calculateTotalQuantity(transactions);

    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withOpacity(0.20)),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Group Header
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [color, color.withOpacity(0.70)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(18),
                topRight: Radius.circular(18),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 45,
                  height: 45,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.20),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(icon, color: Colors.white, size: 25),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$prefix Material Issue',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${transactions.length} Transactions',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text(
                      'Total Qty',
                      style: TextStyle(color: Colors.white70, fontSize: 11),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      formatQuantity(totalQuantity),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Item Summary
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                ...summary.entries.map((entry) {
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: color.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.inventory_2_outlined,
                            color: color,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            entry.key,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          formatQuantity(entry.value),
                          style: TextStyle(
                            color: color,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  );
                }),

                const SizedBox(height: 6),

                // Detailed Job-wise Issue
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  leading: Icon(Icons.list_alt, color: color),
                  title: const Text(
                    'Job-wise Issue Details',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  children: transactions.map((transaction) {
                    final job = transaction['jobs'];
                    final item = transaction['items'];

                    final jobNo = job?['job_no']?.toString() ?? 'No Job';
                    final customer = job?['customer_name']?.toString() ?? '-';
                    final itemName =
                        item?['name']?.toString() ?? 'Unknown Item';
                    final unit = item?['unit']?.toString() ?? '';

                    final qty = (transaction['qty'] as num?)?.toDouble() ?? 0;

                    final rawDate = transaction['transaction_date'];

                    String dateText = '-';

                    if (rawDate != null) {
                      try {
                        dateText = DateFormat('dd/MM/yyyy')
                            .format(DateTime.parse(rawDate.toString()));
                      } catch (_) {}
                    }

                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundColor: color.withOpacity(0.12),
                            child: Icon(
                              Icons.assignment_outlined,
                              color: color,
                              size: 19,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  jobNo,
                                  style: TextStyle(
                                    color: color,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  customer,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.black87,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '$itemName • $dateText',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${formatQuantity(qty)} $unit',
                            style: TextStyle(
                              color: color,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> loadReports() async {
    if (!mounted) return;

    setState(() {
      loading = true;
      errorMessage = null;
    });

    try {
      final now = DateTime.now();

      final startOfDay = DateTime(now.year, now.month, now.day);

      final startOfWeek = startOfDay.subtract(Duration(days: now.weekday - 1));

      final startOfMonth = DateTime(now.year, now.month, 1);

      final response = await supabase
          .from('transactions')
          .select('''
      *,
      items(name, unit),
      jobs(job_no, customer_name, job_title)
    ''')
          .eq('type', 'ISSUE')
          .order('transaction_date', ascending: false);

      final List<Map<String, dynamic>> allTransactions =
          List<Map<String, dynamic>>.from(response);

      if (!mounted) return;

      setState(() {
        dailyData = filterByDate(allTransactions, startOfDay, now);

        weeklyData = filterByDate(allTransactions, startOfWeek, now);

        monthlyData = filterByDate(allTransactions, startOfMonth, now);

        loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        loading = false;
        errorMessage = 'Problem to load';
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  List<Map<String, dynamic>> filterByDate(
    List<Map<String, dynamic>> data,
    DateTime start,
    DateTime end,
  ) {
    return data.where((transaction) {
      final rawDate = transaction['transaction_date'];

      if (rawDate == null) return false;

      final date = DateTime.parse(rawDate.toString());

      return date.isAfter(start.subtract(const Duration(seconds: 1))) &&
          date.isBefore(end.add(const Duration(days: 1)));
    }).toList();
  }

  Map<String, double> generateSummary(List<Map<String, dynamic>> data) {
    final Map<String, double> summary = {};

    for (final transaction in data) {
      final item = transaction['items'];

      final itemName = item?['name']?.toString() ?? 'Unknown Item';
      final unit = item?['unit']?.toString() ?? '';

      final key = '$itemName ($unit)';

      final quantity = (transaction['qty'] as num?)?.toDouble() ?? 0;

      summary[key] = (summary[key] ?? 0) + quantity;
    }

    return summary;
  }

  double calculateTotalQuantity(List<Map<String, dynamic>> data) {
    double total = 0;

    for (final transaction in data) {
      total += (transaction['qty'] as num?)?.toDouble() ?? 0;
    }

    return total;
  }

  String formatQuantity(double quantity) {
    if (quantity == quantity.roundToDouble()) {
      return quantity.toInt().toString();
    }

    return quantity.toStringAsFixed(2);
  }

  Future<void> downloadPdfReport(
    List<Map<String, dynamic>> data,
    String title,
    Color themeColor,
  ) async {
    if (data.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No result found'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    try {
      final pdf = pw.Document();

      final summary = generateSummary(data);
      final totalQuantity = calculateTotalQuantity(data);
      final now = DateTime.now();
      final groupedTransactions = groupTransactionsByPrefix(data);

      final pdfThemeColor = PdfColor.fromInt(themeColor.value);

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(28),
          build: (pw.Context context) {
            return [
              pw.Container(
                padding: const pw.EdgeInsets.all(20),
                decoration: pw.BoxDecoration(
                  color: pdfThemeColor,
                  borderRadius: pw.BorderRadius.circular(12),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'STORE MANAGEMENT SYSTEM',
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 20,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 8),
                    pw.Text(
                      '$title Issue Report',
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 16,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 5),
                    pw.Text(
                      'Generated: ${DateFormat('dd MMMM yyyy, hh:mm a').format(now)}',
                      style: const pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),

              pw.SizedBox(height: 20),

              pw.Row(
                children: [
                  pw.Expanded(
                    child: buildPdfSummaryBox(
                      'Total Transactions',
                      data.length.toString(),
                      PdfColors.blue,
                    ),
                  ),
                  pw.SizedBox(width: 12),
                  pw.Expanded(
                    child: buildPdfSummaryBox(
                      'Total Quantity',
                      formatQuantity(totalQuantity),
                      PdfColors.green,
                    ),
                  ),
                  pw.SizedBox(width: 12),
                  pw.Expanded(
                    child: buildPdfSummaryBox(
                      'Unique Items',
                      summary.length.toString(),
                      PdfColors.orange,
                    ),
                  ),
                ],
              ),

              pw.SizedBox(height: 25),

              pw.Text(
                'Item-wise Summary',
                style: pw.TextStyle(
                  fontSize: 16,
                  fontWeight: pw.FontWeight.bold,
                  color: pdfThemeColor,
                ),
              ),

              pw.SizedBox(height: 10),

              pw.TableHelper.fromTextArray(
                headers: ['SL', 'Item Name', 'Total Quantity'],
                data: summary.entries
                    .toList()
                    .asMap()
                    .entries
                    .map(
                      (entry) => [
                        (entry.key + 1).toString(),
                        entry.value.key,
                        formatQuantity(entry.value.value),
                      ],
                    )
                    .toList(),
                headerStyle: pw.TextStyle(
                  color: PdfColors.white,
                  fontWeight: pw.FontWeight.bold,
                ),
                headerDecoration: pw.BoxDecoration(color: pdfThemeColor),
                cellStyle: const pw.TextStyle(fontSize: 9),
                cellPadding: const pw.EdgeInsets.all(8),
                border: pw.TableBorder.all(
                  color: PdfColors.grey400,
                  width: 0.5,
                ),
              ),

              pw.SizedBox(height: 25),

              pw.Text(
                'Material Issue Details by Job Type',
                style: pw.TextStyle(
                  fontSize: 16,
                  fontWeight: pw.FontWeight.bold,
                  color: pdfThemeColor,
                ),
              ),

              pw.SizedBox(height: 12),

              ...['CR', 'DR', 'OPS', 'SUB', 'OTHER'].map((prefix) {
                final prefixTransactions =
                    groupedTransactions[prefix] ?? <Map<String, dynamic>>[];

                if (prefixTransactions.isEmpty) {
                  return pw.SizedBox();
                }

                final prefixTotalQuantity = calculateTotalQuantity(
                  prefixTransactions,
                );

                return pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Container(
                      width: double.infinity,
                      padding: const pw.EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      margin: const pw.EdgeInsets.only(top: 12, bottom: 8),
                      decoration: pw.BoxDecoration(
                        color: pdfThemeColor,
                        borderRadius: pw.BorderRadius.circular(6),
                      ),
                      child: pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text(
                            '$prefix MATERIAL ISSUE',
                            style: pw.TextStyle(
                              color: PdfColors.white,
                              fontSize: 13,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                          pw.Text(
                            'Transactions: ${prefixTransactions.length}   '
                            'Total Qty: ${formatQuantity(prefixTotalQuantity)}',
                            style: const pw.TextStyle(
                              color: PdfColors.white,
                              fontSize: 9,
                            ),
                          ),
                        ],
                      ),
                    ),

                    pw.TableHelper.fromTextArray(
                      headers: [
                        'Job No',
                        'Date',
                        'Item',
                        'Qty',
                        'Unit',
                        'Issued By',
                      ],
                      data: prefixTransactions.map((transaction) {
                        final item = transaction['items'];
                        final job = getJobData(transaction);

                        DateTime? date;

                        try {
                          date = DateTime.parse(
                            transaction['transaction_date'].toString(),
                          );
                        } catch (_) {}

                        return [
                          job?['job_no']?.toString() ?? 'No Job',
                          date == null
                              ? '-'
                              : DateFormat('dd/MM/yyyy').format(date),
                          item is Map
                              ? item['name']?.toString() ?? 'Unknown'
                              : 'Unknown',
                          formatQuantity(
                            (transaction['qty'] as num?)?.toDouble() ?? 0,
                          ),
                          item is Map ? item['unit']?.toString() ?? '' : '',
                          transaction['issuer_name']?.toString() ?? '-',
                        ];
                      }).toList(),
                      headerStyle: pw.TextStyle(
                        color: PdfColors.white,
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 8,
                      ),
                      headerDecoration: pw.BoxDecoration(color: pdfThemeColor),
                      cellStyle: const pw.TextStyle(fontSize: 8),
                      cellPadding: const pw.EdgeInsets.all(6),
                      border: pw.TableBorder.all(
                        color: PdfColors.grey400,
                        width: 0.5,
                      ),
                      columnWidths: {
                        0: const pw.FlexColumnWidth(1.5),
                        1: const pw.FlexColumnWidth(1.2),
                        2: const pw.FlexColumnWidth(2.2),
                        3: const pw.FlexColumnWidth(1.0),
                        4: const pw.FlexColumnWidth(0.9),
                        5: const pw.FlexColumnWidth(1.5),
                      },
                    ),
                  ],
                );
              }).toList(),

              pw.SizedBox(height: 25),
              pw.Divider(),

              pw.Align(
                alignment: pw.Alignment.center,
                child: pw.Text(
                  'Generated by Store Management System',
                  style: const pw.TextStyle(
                    fontSize: 9,
                    color: PdfColors.grey700,
                  ),
                ),
              ),
            ];
          },
        ),
      );

      // PDF bytes তৈরি
      final Uint8List pdfBytes = await pdf.save();

      // Windows Save Location Dialog
      final String? savePath = await FilePicker.platform.saveFile(
        dialogTitle: 'Save PDF Report',
        fileName:
            '${title}_Report_${DateFormat('yyyy-MM-dd_HH-mm-ss').format(now)}.pdf',
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );

      // User Cancel করলে
      if (savePath == null || savePath.isEmpty) {
        return;
      }

      // Extension না থাকলে .pdf যোগ করা
      String finalPath = savePath;

      if (!finalPath.toLowerCase().endsWith('.pdf')) {
        finalPath = '$finalPath.pdf';
      }

      // সরাসরি ফাইলে লেখা
      final file = File(finalPath);
      await file.writeAsBytes(pdfBytes, flush: true);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('PDF saved successfully:\n$finalPath'),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 5),
          action: SnackBarAction(
            label: 'OK',
            textColor: Colors.white,
            onPressed: () {},
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Problem to save PDF: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Widget buildReportList(
    List<Map<String, dynamic>> data,
    String title,
    Color primaryColor,
    Color secondaryColor,
    IconData icon,
  ) {
    final groupedTransactions = groupTransactionsByPrefix(data);

    final summary = generateSummary(data);
    final totalQuantity = calculateTotalQuantity(data);

    return RefreshIndicator(
      onRefresh: loadReports,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [primaryColor, secondaryColor],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: primaryColor.withOpacity(0.25),
                  blurRadius: 12,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: Colors.white.withOpacity(0.2),
                  child: Icon(icon, size: 32, color: Colors.white),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$title Report',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'Issued item summary and history',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.85),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          Row(
            children: [
              Expanded(
                child: buildSummaryCard(
                  title: 'Transactions',
                  value: data.length.toString(),
                  icon: Icons.receipt_long,
                  color: Color(0xff00A6C7),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: buildSummaryCard(
                  title: 'Total Quantity',
                  value: formatQuantity(totalQuantity),
                  icon: Icons.inventory_2,
    color: Color(0xff00A6C7),))

            ]
          ),

          const SizedBox(height: 12),

          buildSummaryCard(
            title: 'Unique Items',
            value: summary.length.toString(),
            icon: Icons.category,
    color: Color(0xff00A6C7),
            fullWidth: true,
          ),

          const SizedBox(height: 20),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Item-wise Summary',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              ElevatedButton.icon(
                onPressed: data.isEmpty
                    ? null
                    : () => downloadPdfReport(data, title, primaryColor),
                icon: const Icon(Icons.picture_as_pdf),
                label: const Text('PDF'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          if (data.isEmpty)
            buildEmptyState()
          else ...[
            buildPrefixSection(
              prefix: 'CR',
              transactions: groupedTransactions['CR'] ?? [],
            ),
            buildPrefixSection(
              prefix: 'DR',
              transactions: groupedTransactions['DR'] ?? [],
            ),
            buildPrefixSection(
              prefix: 'OPS',
              transactions: groupedTransactions['OPS'] ?? [],
            ),
            buildPrefixSection(
              prefix: 'SUB',
              transactions: groupedTransactions['SUB'] ?? [],
            ),
            buildPrefixSection(
              prefix: 'OTHER',
              transactions: groupedTransactions['OTHER'] ?? [],
            ),
          ],

          const SizedBox(height: 20),

          if (data.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: primaryColor),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Total ${data.length} issue transaction',
                      style: const TextStyle(
                        color: Colors.black87,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget buildSummaryCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    bool fullWidth = false,
  }) {
    return Container(
      width: fullWidth ? double.infinity : null,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.18)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 26),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                ),
                const SizedBox(height: 5),
                Text(
                  value,
                  style: TextStyle(
                    color: color,
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget buildItemCard({
    required String itemName,
    required String quantity,
    required Color color,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.035),
            blurRadius: 7,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: color.withOpacity(0.2)),
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(0.06),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 5,
            ),
            leading: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.inventory_2_outlined, color: color),
            ),
            title: Text(
              itemName,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
            ),
            subtitle: const Text(
              'Total issued quantity',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                quantity,
                style: TextStyle(
                  color: color,
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget buildEmptyState() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 45, horizontal: 20),
      decoration: BoxDecoration(
        color: Color(0xff00A6C7),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          Icon(Icons.analytics_outlined, size: 65, color: Color(0xff00A6C7),),
          const SizedBox(height: 15),
          const Text(
            'No Report Data',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.black54,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'No found issue transaction',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade600),
          ),
        ],
      ),
    );
  }

  pw.Widget buildPdfSummaryBox(String title, String value, PdfColor color) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: PdfColors.grey100,
        borderRadius: pw.BorderRadius.circular(8),
        border: pw.Border.all(color: color, width: 1.5),
      ),
      child: pw.Column(
        mainAxisAlignment: pw.MainAxisAlignment.center,
        children: [
          pw.Text(
            title,
            textAlign: pw.TextAlign.center,
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 5),
          pw.Text(
            value,
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(
              fontSize: 18,
              fontWeight: pw.FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        title: const Text(
          'Reports',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh Reports',
            onPressed: loadReports,
            icon: const Icon(Icons.refresh, color:  Color(0xff00A6C7),),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.blue,
          indicatorWeight: 3,
          labelColor: Colors.blue,
          unselectedLabelColor: Colors.grey,
          tabs: const [
            Tab(icon: Icon(Icons.today), text: 'Daily'),
            Tab(icon: Icon(Icons.date_range), text: 'Weekly'),
            Tab(icon: Icon(Icons.calendar_month), text: 'Monthly'),
          ],
        ),
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : errorMessage != null
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, size: 60, color: Colors.red),
                  const SizedBox(height: 12),
                  Text(errorMessage!),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: loadReports,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Try Again'),
                  ),
                ],
              ),
            )
          : TabBarView(
              controller: _tabController,
              children: [
                buildReportList(
                  dailyData,
                  'Daily',
                  Colors.blue,
                  Colors.lightBlue,
                  Icons.today,
                ),
                buildReportList(
                  weeklyData,
                  'Weekly',
                  Colors.deepPurple,
                  Colors.purpleAccent,
                  Icons.date_range,
                ),
                buildReportList(
                  monthlyData,
                  'Monthly',
                  Colors.teal,
                  Colors.green,
                  Icons.calendar_month,
                ),
              ],
            ),
    );
  }
}
