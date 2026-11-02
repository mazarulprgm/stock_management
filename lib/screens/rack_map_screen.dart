import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class RackMapScreen extends StatefulWidget {
  final String? rackId;

  const RackMapScreen({super.key, this.rackId});

  @override
  State<RackMapScreen> createState() => _RackMapScreenState();
}

class _RackMapScreenState extends State<RackMapScreen> {
  final SupabaseClient supabase = Supabase.instance.client;
  final GlobalKey mapKey = GlobalKey();

  List<Map<String, dynamic>> racks = [];
  List<Map<String, dynamic>> items = [];

  bool loading = true;
  bool _focusedRack = false;

  String? errorMessage;
  String? selectedRackId;

  static const List<String> rackColors = [
    '#2563EB',
    '#16A34A',
    '#EA580C',
    '#9333EA',
    '#DC2626',
    '#0891B2',
    '#DB2777',
    '#CA8A04',
    '#475569',
    '#0F766E',
  ];

  @override
  void initState() {
    super.initState();
    fetchRacksAndItems();
  }

  // ------------------------------------------------------------
  // NEXT RACK POSITION
  // ------------------------------------------------------------

  Map<String, double> _getNextRackPosition() {
    const rackWidth = 250.0;
    const rackHeight = 270.0;
    const gap = 25.0;

    const startX = 30.0;
    const startY = 30.0;
    const columns = 3;

    final rackCount = racks.length;

    final column = rackCount % columns;
    final row = rackCount ~/ columns;

    return {
      'x': startX + column * (rackWidth + gap),
      'y': startY + row * (rackHeight + gap),
    };
  }

  // ------------------------------------------------------------
  // LOAD RACKS AND ITEMS
  // ------------------------------------------------------------

  Future<void> fetchRacksAndItems() async {
    if (mounted) {
      setState(() {
        loading = true;
        errorMessage = null;
      });
    }

    try {
      final rackResponse = await supabase
          .from('racks')
          .select()
          .order('name');

      final itemResponse = await supabase
          .from('items')
          .select('''
          id,
          name,
          imc,
          quantity,
          unit,
          low_stock_threshold,
          location,
          rack_id
        ''')
          .order('name');



      if (!mounted) return;

      setState(() {
        racks = List<Map<String, dynamic>>.from(rackResponse);
        items = List<Map<String, dynamic>>.from(itemResponse);
        loading = false;
      });

      // Item Card থেকে RackMapScreen-এ এলে
      // ডেটা load হওয়ার পর নির্দিষ্ট Rack select হবে।
      if (widget.rackId != null && !_focusedRack) {
        _focusedRack = true;

        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;

          _selectRackById(widget.rackId!);
        });
      }
    } on PostgrestException catch (e) {


      if (!mounted) return;

      setState(() {
        loading = false;
        errorMessage = e.message;
      });

      _showMessage(
        'Data load failed: ${e.message}',
        isError: true,
      );
    } catch (e) {


      if (!mounted) return;

      setState(() {
        loading = false;
        errorMessage = e.toString();
      });

      _showMessage(
        'Data load failed: $e',
        isError: true,
      );
    }
  }

  void _selectRackById(String rackId) {
    final index = racks.indexWhere((rack) => rack['id']?.toString() == rackId);

    if (index == -1) {
      _showMessage('এই আইটেমের Rack খুঁজে পাওয়া যায়নি', isError: true);
      return;
    }

    setState(() {
      selectedRackId = rackId;
    });
  }

  Future<void> fetchRacks() async {
    await fetchRacksAndItems();
  }

  // ------------------------------------------------------------
  // ITEM HELPERS
  // ------------------------------------------------------------

  List<Map<String, dynamic>> _itemsForRack(Map<String, dynamic> rack) {
    final rackId = rack['id']?.toString();

    return items.where((item) {
      return item['rack_id']?.toString() == rackId;
    }).toList();
  }

  bool _isLowStock(Map<String, dynamic> item) {
    final quantity = double.tryParse(item['quantity']?.toString() ?? '0') ?? 0;

    final threshold =
        double.tryParse(item['low_stock_threshold']?.toString() ?? '5') ?? 5;

    return quantity <= threshold;
  }

  double _itemQuantity(Map<String, dynamic> item) {
    return double.tryParse(item['quantity']?.toString() ?? '0') ?? 0;
  }

  double _itemThreshold(Map<String, dynamic> item) {
    return double.tryParse(item['low_stock_threshold']?.toString() ?? '5') ?? 5;
  }

  String _formatQuantity(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }

    return value.toStringAsFixed(2);
  }

  // ------------------------------------------------------------
  // PRINT RACK MAP
  // ------------------------------------------------------------

  Future<void> _printRackMap() async {
    try {
      if (racks.isEmpty) {
        _showMessage('No racks available for printing', isError: true);
        return;
      }

      final pdf = pw.Document();

      final sortedRacks = List<Map<String, dynamic>>.from(racks)
        ..sort(
          (a, b) => (a['name']?.toString() ?? '').compareTo(
            b['name']?.toString() ?? '',
          ),
        );

      int grandTotalItems = 0;
      double grandTotalQuantity = 0;
      int grandTotalLowStock = 0;

      for (final rack in sortedRacks) {
        final rackItems = _itemsForRack(rack);

        grandTotalItems += rackItems.length;

        for (final item in rackItems) {
          grandTotalQuantity += _itemQuantity(item);

          if (_isLowStock(item)) {
            grandTotalLowStock++;
          }
        }
      }

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4.landscape,
          margin: const pw.EdgeInsets.all(24),
          header: (context) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'RACK LOCATION MAP REPORT',
                  style: pw.TextStyle(
                    fontSize: 22,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 5),
                pw.Text(
                  'Rack-wise item and stock summary',
                  style: const pw.TextStyle(
                    fontSize: 11,
                    color: PdfColors.grey700,
                  ),
                ),
                pw.SizedBox(height: 5),
                pw.Text(
                  'Generated: ${DateTime.now().toString().substring(0, 19)}',
                  style: const pw.TextStyle(
                    fontSize: 9,
                    color: PdfColors.grey700,
                  ),
                ),
                pw.SizedBox(height: 12),
                pw.Divider(),
              ],
            );
          },
          footer: (context) {
            return pw.Container(
              alignment: pw.Alignment.centerRight,
              margin: const pw.EdgeInsets.only(top: 10),
              child: pw.Text(
                'Page ${context.pageNumber} of ${context.pagesCount}',
                style: const pw.TextStyle(
                  fontSize: 9,
                  color: PdfColors.grey700,
                ),
              ),
            );
          },
          build: (context) {
            return [
              pw.Row(
                children: [
                  pw.Expanded(
                    child: _pdfSummaryBox(
                      title: 'Total Racks',
                      value: sortedRacks.length.toString(),
                    ),
                  ),
                  pw.SizedBox(width: 10),
                  pw.Expanded(
                    child: _pdfSummaryBox(
                      title: 'Total Items',
                      value: grandTotalItems.toString(),
                    ),
                  ),
                  pw.SizedBox(width: 10),
                  pw.Expanded(
                    child: _pdfSummaryBox(
                      title: 'Total Quantity',
                      value: _formatQuantity(grandTotalQuantity),
                    ),
                  ),
                  pw.SizedBox(width: 10),
                  pw.Expanded(
                    child: _pdfSummaryBox(
                      title: 'Low Stock',
                      value: grandTotalLowStock.toString(),
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 20),
              pw.TableHelper.fromTextArray(
                headers: const [
                  'SL',
                  'Rack Name',
                  'Description',
                  'Total Items',
                  'Total Quantity',
                  'Low Stock',
                  'Position',
                ],
                data: List.generate(sortedRacks.length, (index) {
                  final rack = sortedRacks[index];
                  final rackItems = _itemsForRack(rack);

                  double totalQuantity = 0;
                  int lowStock = 0;

                  for (final item in rackItems) {
                    totalQuantity += _itemQuantity(item);

                    if (_isLowStock(item)) {
                      lowStock++;
                    }
                  }

                  return [
                    '${index + 1}',
                    rack['name']?.toString() ?? '',
                    rack['description']?.toString() ?? '',
                    rackItems.length.toString(),
                    _formatQuantity(totalQuantity),
                    lowStock.toString(),
                    'X: ${rack['position_x'] ?? 0}, '
                        'Y: ${rack['position_y'] ?? 0}',
                  ];
                }),
                border: pw.TableBorder.all(
                  color: PdfColors.grey400,
                  width: 0.6,
                ),
                headerStyle: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.white,
                  fontSize: 9,
                ),
                headerDecoration: const pw.BoxDecoration(
                  color: PdfColors.blue700,
                ),
                cellStyle: const pw.TextStyle(fontSize: 8),
                cellAlignment: pw.Alignment.centerLeft,
                cellPadding: const pw.EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 7,
                ),
              ),
              pw.SizedBox(height: 20),
              pw.Align(
                alignment: pw.Alignment.centerRight,
                child: pw.Text(
                  'Total Quantity: ${_formatQuantity(grandTotalQuantity)}',
                  style: pw.TextStyle(
                    fontSize: 12,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
            ];
          },
        ),
      );

      await Printing.layoutPdf(
        onLayout: (PdfPageFormat format) async {
          return pdf.save();
        },
        name: 'rack_location_map_report.pdf',
      );
    } catch (e) {
      _showMessage('Print failed: $e', isError: true);
    }
  }

  pw.Widget _pdfSummaryBox({required String title, required String value}) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: PdfColors.grey100,
        border: pw.Border.all(color: PdfColors.grey300),
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            title,
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 5),
          pw.Text(
            value,
            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------
  // SHOW RACK ITEMS
  // ------------------------------------------------------------

  Future<void> _showRackItems(Map<String, dynamic> rack) async {
    final rackId = rack['id']?.toString();

    if (rackId == null || rackId.isEmpty) {
      return;
    }

    final rackName = rack['name']?.toString() ?? 'Rack';

    final rackItems = _itemsForRack(rack);

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Row(
            children: [
              const Icon(Icons.storage_rounded, color: Color(0xff2563EB)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '$rackName Items',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 650,
            height: 460,
            child: rackItems.isEmpty
                ? const Center(
                    child: Text(
                      'এই Rack-এ কোনো আইটেম নেই',
                      style: TextStyle(color: Colors.grey),
                    ),
                  )
                : ListView.separated(
                    itemCount: rackItems.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final item = rackItems[index];

                      final itemName =
                          item['name']?.toString() ?? 'Unknown Item';

                      final quantity = _itemQuantity(item);
                      final threshold = _itemThreshold(item);

                      final unit =
                          item['unit']?.toString().trim().isNotEmpty == true
                          ? item['unit'].toString()
                          : 'pcs';

                      final lowStock = _isLowStock(item);

                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: lowStock
                              ? Colors.red.withOpacity(0.12)
                              : Colors.blue.withOpacity(0.12),
                          child: Icon(
                            lowStock
                                ? Icons.warning_amber_rounded
                                : Icons.inventory_2_outlined,
                            color: lowStock ? Colors.red : Colors.blue,
                          ),
                        ),
                        title: Text(
                          itemName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          'Low Alert: '
                          '${_formatQuantity(threshold)} $unit',
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${_formatQuantity(quantity)} $unit',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: lowStock ? Colors.red : Colors.green,
                              ),
                            ),
                            if (lowStock)
                              const Text(
                                'LOW STOCK',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: Colors.red,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  // ------------------------------------------------------------
  // SAVE RACK
  // ------------------------------------------------------------

  Future<void> saveRack({
    String? id,
    required String name,
    required String description,
    required String color,
    double? x,
    double? y,
  }) async {
    final rackName = name.trim();

    if (rackName.isEmpty) {
      _showMessage('Rack name is required', isError: true);
      return;
    }

    final nextPosition = _getNextRackPosition();

    final rackData = <String, dynamic>{
      'name': rackName,
      'description': description.trim(),
      'color': color,
      'width': 250,
      'height': 270,
      'position_x': id == null ? nextPosition['x'] : x ?? 100.0,
      'position_y': id == null ? nextPosition['y'] : y ?? 100.0,
    };

    try {
      final rackId = id?.trim();

      if (rackId == null || rackId.isEmpty) {
        final response = await supabase.from('racks').insert(rackData).select();



        await fetchRacksAndItems();

        if (!mounted) return;

        _showMessage('Rack added successfully', isError: false);
      } else {
        final response = await supabase
            .from('racks')
            .update(rackData)
            .eq('id', rackId)
            .select();



        await fetchRacksAndItems();

        if (!mounted) return;

        _showMessage('Rack updated successfully', isError: false);
      }
    } on PostgrestException catch (e) {


      if (!mounted) return;

      _showMessage('Database error: ${e.message}', isError: true, seconds: 7);
    } catch (e, stackTrace) {


      if (!mounted) return;

      _showMessage('Rack save failed: $e', isError: true, seconds: 7);
    }
  }

  // ------------------------------------------------------------
  // UPDATE RACK POSITION
  // ------------------------------------------------------------

  Future<void> updateRackPosition(String id, double x, double y) async {
    try {
      await supabase
          .from('racks')
          .update({'position_x': x, 'position_y': y})
          .eq('id', id);

      final index = racks.indexWhere((rack) => rack['id'].toString() == id);

      if (index != -1 && mounted) {
        setState(() {
          racks[index]['position_x'] = x;
          racks[index]['position_y'] = y;
        });
      }
    } on PostgrestException catch (e) {


      _showMessage('Position update failed: ${e.message}', isError: true);
    } catch (e) {


      _showMessage('Rack position update failed', isError: true);
    }
  }

  // ------------------------------------------------------------
  // DELETE RACK
  // ------------------------------------------------------------

  Future<void> deleteRack(Map<String, dynamic> rack) async {
    final rackName = rack['name']?.toString() ?? 'Rack';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Colors.red),
              SizedBox(width: 10),
              Text('Delete Rack'),
            ],
          ),
          content: Text('Do you want to delete "$rackName" Rack?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    try {
      await supabase.from('racks').delete().eq('id', rack['id']);

      if (selectedRackId == rack['id'].toString()) {
        selectedRackId = null;
      }

      await fetchRacksAndItems();

      if (!mounted) return;

      _showMessage('Rack deleted successfully', isError: false);
    } on PostgrestException catch (e) {
      if (!mounted) return;

      _showMessage('Delete failed: ${e.message}', isError: true);
    } catch (e) {
      if (!mounted) return;

      _showMessage('Rack delete failed: $e', isError: true);
    }
  }

  // ------------------------------------------------------------
  // ADD / EDIT RACK DIALOG
  // ------------------------------------------------------------

  Future<void> showRackDialog({Map<String, dynamic>? rack}) async {
    final nameController = TextEditingController(
      text: rack?['name']?.toString() ?? '',
    );

    final descriptionController = TextEditingController(
      text: rack?['description']?.toString() ?? '',
    );

    final savedColor = rack?['color']?.toString() ?? '#2563EB';

    String selectedColor = rackColors.contains(savedColor)
        ? savedColor
        : '#2563EB';

    await showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final selectedColorValue = parseColor(selectedColor);

            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
              ),
              titlePadding: const EdgeInsets.fromLTRB(24, 22, 24, 10),
              contentPadding: const EdgeInsets.fromLTRB(24, 8, 24, 10),
              actionsPadding: const EdgeInsets.fromLTRB(24, 8, 24, 20),

              title: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: Color(0xff00A6C7),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      rack == null
                          ? Icons.add_business_outlined
                          : Icons.edit_note_rounded,
                      color: selectedColorValue,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      rack == null ? 'Add New Rack' : 'Edit Rack',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),

              content: SingleChildScrollView(
                child: SizedBox(
                  width: 430,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: nameController,
                        autofocus: rack == null,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: 'Rack Name',
                          hintText: 'Example: Rack A-01',
                          prefixIcon: const Icon(Icons.shelves),
                          filled: true,
                          fillColor: const Color(0xffF8FAFC),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: Color(0xffCBD5E1),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(
                              color: selectedColorValue,
                              width: 2,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 14),

                      TextField(
                        controller: descriptionController,
                        maxLines: 3,
                        textInputAction: TextInputAction.newline,
                        decoration: InputDecoration(
                          labelText: 'Description / Materials',
                          hintText:
                          'Example: Electrical spare parts, Cable, Switch',
                          prefixIcon: const Icon(
                            Icons.description_outlined,
                          ),
                          filled: true,
                          fillColor: const Color(0xffF8FAFC),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: Color(0xffCBD5E1),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(
                              color: selectedColorValue,
                              width: 2,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 8),

                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Use comma, semicolon for more materials or use new line',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ),

                      const SizedBox(height: 18),

                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Choose Rack Color',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Colors.grey.shade800,
                          ),
                        ),
                      ),

                      const SizedBox(height: 10),

                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: rackColors.map((colorHex) {
                          final color = parseColor(colorHex);
                          final isSelected = selectedColor == colorHex;

                          return GestureDetector(
                            onTap: () {
                              setDialogState(() {
                                selectedColor = colorHex;
                              });
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: isSelected
                                      ? Colors.black87
                                      : Colors.transparent,
                                  width: isSelected ? 3 : 0,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: color.withOpacity(0.25),
                                    blurRadius: 6,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: isSelected
                                  ? const Icon(
                                Icons.check_rounded,
                                color: Colors.white,
                                size: 21,
                              )
                                  : null,
                            ),
                          );
                        }).toList(),
                      ),

                      const SizedBox(height: 16),

                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: selectedColorValue.withOpacity(0.10),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: selectedColorValue.withOpacity(0.35),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 18,
                              height: 18,
                              decoration: BoxDecoration(
                                color: selectedColorValue,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Selected color: $selectedColor',
                                style: TextStyle(
                                  color: selectedColorValue,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              actions: [
                OutlinedButton(
                  onPressed: () {
                    Navigator.pop(dialogContext);
                  },
                  child: const Text('Cancel'),
                ),

                const SizedBox(width: 8),

                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: selectedColorValue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 13,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                  icon: Icon(
                    rack == null
                        ? Icons.add_rounded
                        : Icons.save_rounded,
                  ),
                  label: Text(
                    rack == null ? 'Add Rack' : 'Save Changes',
                  ),
                  onPressed: () async {
                    final name = nameController.text.trim();
                    final description =
                    descriptionController.text.trim();

                    if (name.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Rack name'),
                          backgroundColor: Colors.orange,
                        ),
                      );
                      return;
                    }

                    final rackId = rack?['id']?.toString();

                    final x = rack == null
                        ? 100.0
                        : double.tryParse(
                      rack['position_x']?.toString() ?? '',
                    ) ??
                        100.0;

                    final y = rack == null
                        ? 100.0
                        : double.tryParse(
                      rack['position_y']?.toString() ?? '',
                    ) ??
                        100.0;

                    Navigator.pop(dialogContext);

                    await saveRack(
                      id: rackId,
                      name: name,
                      description: description,
                      color: selectedColor,
                      x: x,
                      y: y,
                    );
                  },
                ),
              ],
            );
          },
        );
      },
    );

    nameController.dispose();
    descriptionController.dispose();
  }

  // ------------------------------------------------------------
  // COLOR PARSER
  // ------------------------------------------------------------

  Color parseColor(String? value) {
    if (value == null || value.trim().isEmpty) {
      return const Color(0xff2563EB);
    }

    try {
      final hex = value.replaceAll('#', '').trim();

      if (hex.length == 6) {
        return Color(int.parse('FF$hex', radix: 16));
      }

      if (hex.length == 8) {
        return Color(int.parse(hex, radix: 16));
      }

      return const Color(0xff2563EB);
    } catch (_) {
      return const Color(0xff2563EB);
    }
  }

  // ------------------------------------------------------------
  // SNACKBAR
  // ------------------------------------------------------------

  void _showMessage(String message, {required bool isError, int seconds = 4}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError
              ? Colors.red.shade700
              : Colors.green.shade700,
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: seconds),
          margin: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
  }

  // ------------------------------------------------------------
  // BUILD
  // ------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.map_outlined,color: Color(0xff00A6C7),),
            SizedBox(width: 10),
            Text('Rack Location Map',style: TextStyle(fontWeight: FontWeight.bold),),
          ],
        ),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xff0F172A),
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Print Rack Map',
            onPressed: racks.isEmpty ? null : _printRackMap,
            icon: const Icon(Icons.print_outlined,    color: Color(0xff00A6C7),),
          ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: loading ? null : fetchRacksAndItems,
            icon: const Icon(Icons.refresh_rounded,    color: Color(0xff00A6C7),),
          ),
          const SizedBox(width: 4),
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor:  Color(0xff00A6C7),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () => showRackDialog(),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add Rack'),
            ),
          ),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : errorMessage != null
          ? _errorView()
          : Column(
              children: [
                _buildDirectionHeader(),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        return _buildMap(
                          constraints.maxWidth,
                          constraints.maxHeight,
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _errorView() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline_rounded, color: Colors.red, size: 50),
          const SizedBox(height: 12),
          const Text(
            'Failed to load rack data',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: fetchRacksAndItems,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------
  // DIRECTION HEADER
  // ------------------------------------------------------------

  Widget _buildDirectionHeader() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xff00A6C7)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 700;

          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _directionItem(
                Icons.north_rounded,
                'NORTH',
               Color(0xff00A6C7),
                compact,
              ),
              _directionItem(
                Icons.west_rounded,
                'WEST',
                Color(0xff00A6C7),
                compact,
              ),
              _directionItem(
                Icons.east_rounded,
                'EAST',
                Color(0xff00A6C7),
                compact,
              ),
              _directionItem(
                Icons.south_rounded,
                'SOUTH',
               Color(0xff00A6C7),
                compact,
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _directionItem(
    IconData icon,
    String title,
    Color color,
    bool compact,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: compact ? 18 : 22),
        SizedBox(width: compact ? 3 : 6),
        Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: const Color(0xff1E293B),
            fontSize: compact ? 10 : 13,
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------
  // MAP
  // ------------------------------------------------------------

  Widget _buildMap(double mapWidth, double mapHeight) {
    return Container(
      key: mapKey,
      clipBehavior: Clip.hardEdge,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xff00A6C7)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Stack(
        children: [
          _buildGridBackground(),
          _buildCompass(),

          if (racks.isEmpty)
            const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.inventory_2_outlined,
                    size: 56,
                    color: Color(0xff00A6C7),
                  ),
                  SizedBox(height: 12),
                  Text(
                    'No Rack',
                    style: TextStyle(
                      color: Color(0xff475569),
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Click on Add Rack',
                    style: TextStyle(color: Color(0xff64748B), fontSize: 14),
                  ),
                ],
              ),
            ),

          ...racks.map(
            (rack) => _buildDraggableRack(rack, mapWidth, mapHeight),
          ),
        ],
      ),
    );
  }

  Widget _buildGridBackground() {
    return Positioned.fill(child: CustomPaint(painter: _GridPainter()));
  }

  Widget _buildCompass() {
    return Positioned(
      top: 18,
      right: 18,
      child: Container(
        width: 92,
        height: 92,
        decoration: BoxDecoration(
          color: Color(0xff00A6C7),
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xffCBD5E1), width: 1.5),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 12),
          ],
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            const Positioned(
              top: 5,
              child: Text(
                'N',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Color(0xffDC2626),
                ),
              ),
            ),
            const Positioned(
              bottom: 5,
              child: Text(
                'S',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Color(0xff475569),
                ),
              ),
            ),
            const Positioned(
              left: 8,
              child: Text(
                'W',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Color(0xff475569),
                ),
              ),
            ),
            const Positioned(
              right: 8,
              child: Text(
                'E',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Color(0xff475569),
                ),
              ),
            ),
            Transform.rotate(
              angle: math.pi / 4,
              child: const Icon(
                Icons.navigation_rounded,
                color: Color(0xff2563EB),
                size: 30,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------
  // DRAGGABLE RACK
  // ------------------------------------------------------------

  Widget _buildDraggableRack(
    Map<String, dynamic> rack,
    double mapWidth,
    double mapHeight,
  ) {
    final rackId = rack['id'].toString();

    double x = double.tryParse(rack['position_x']?.toString() ?? '') ?? 100.0;

    double y = double.tryParse(rack['position_y']?.toString() ?? '') ?? 100.0;

    final rackWidth = double.tryParse(rack['width']?.toString() ?? '') ?? 250.0;

    final rackHeight =
        double.tryParse(rack['height']?.toString() ?? '') ?? 270.0;

    final safeWidth = math.max(230.0, rackWidth);
    final safeHeight = math.max(250.0, rackHeight);

    x = x.clamp(0.0, math.max(0.0, mapWidth - safeWidth));

    y = y.clamp(0.0, math.max(0.0, mapHeight - safeHeight));

    final isSelected = selectedRackId == rackId;

    return Positioned(
      left: x,
      top: y,
      child: GestureDetector(
        onTap: () {
          setState(() {
            selectedRackId = rackId;
          });
        },
        onDoubleTap: () {
          showRackDialog(rack: rack);
        },
        child: Draggable<String>(
          data: rackId,
          feedback: Material(
            color: Colors.transparent,
            child: _rackCard(rack, isDragging: true, isSelected: isSelected),
          ),
          childWhenDragging: Opacity(opacity: 0.25, child: _rackCard(rack)),
          onDragEnd: (details) {
            final RenderBox? mapBox =
                mapKey.currentContext?.findRenderObject() as RenderBox?;

            if (mapBox == null) return;

            final localOffset = mapBox.globalToLocal(details.offset);

            final newX = localOffset.dx.clamp(
              0.0,
              math.max(0.0, mapWidth - safeWidth),
            );

            final newY = localOffset.dy.clamp(
              0.0,
              math.max(0.0, mapHeight - safeHeight),
            );

            updateRackPosition(rackId, newX.toDouble(), newY.toDouble());
          },
          child: _rackCard(rack, isSelected: isSelected),
        ),
      ),
    );
  }

  // ------------------------------------------------------------
  // RACK CARD WITH ITEMS
  // ------------------------------------------------------------

  Widget _rackCard(
    Map<String, dynamic> rack, {
    bool isDragging = false,
    bool isSelected = false,
  }) {
    final rackColor = parseColor(rack['color']?.toString() ?? '#2563EB');

    final rackName = rack['name']?.toString() ?? 'Rack';

    final description = rack['description']?.toString().trim() ?? '';

    final rackItems = _itemsForRack(rack);

    final lowStockItems = rackItems.where(_isLowStock).toList();

    double totalQuantity = 0;

    for (final item in rackItems) {
      totalQuantity += _itemQuantity(item);
    }

    final rackWidth = math.max(
      230.0,
      double.tryParse(rack['width']?.toString() ?? '') ?? 250.0,
    );

    final rackHeight = math.max(
      250.0,
      double.tryParse(rack['height']?.toString() ?? '') ?? 270.0,
    );

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: rackWidth,
      height: rackHeight,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isSelected ? rackColor : rackColor.withOpacity(0.65),
          width: isSelected ? 3 : 2,
        ),
        boxShadow: [
          BoxShadow(
            color: isDragging
                ? rackColor.withOpacity(0.25)
                : Colors.black.withOpacity(0.08),
            blurRadius: isDragging ? 18 : 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Rack Header
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: rackColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.storage_rounded, color: rackColor, size: 21),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  rackName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Color(0xff1F2937),
                  ),
                ),
              ),
              PopupMenuButton<String>(
                padding: EdgeInsets.zero,
                iconSize: 20,
                tooltip: 'Rack options',
                onSelected: (value) {
                  if (value == 'view') {
                    _showRackItems(rack);
                  } else if (value == 'edit') {
                    showRackDialog(rack: rack);
                  } else if (value == 'delete') {
                    deleteRack(rack);
                  }
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(
                    value: 'view',
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.inventory_2_outlined,
                        color: Colors.blue,
                      ),
                      title: Text('View Items'),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'edit',
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.edit_rounded, color: Colors.orange),
                      title: Text('Edit Rack'),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.delete_outline_rounded,
                        color: Colors.red,
                      ),
                      title: Text('Delete Rack'),
                    ),
                  ),
                ],
              ),
            ],
          ),

          if (description.isNotEmpty) ...[
            const SizedBox(height: 5),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
              decoration: BoxDecoration(
                color: rackColor.withOpacity(0.06),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: rackColor.withOpacity(0.18)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.inventory_2_outlined, size: 14, color: rackColor),

                  const SizedBox(width: 6),

                  Expanded(
                    child: Text(
                      description,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        height: 1.35,
                        color: Colors.grey.shade800,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 8),

          // Summary
          Row(
            children: [
              Expanded(
                child: _rackSummaryBadge(
                  icon: Icons.inventory_2_rounded,
                  label: 'Items',
                  value: rackItems.length.toString(),
                  color: Colors.blue,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _rackSummaryBadge(
                  icon: Icons.numbers_rounded,
                  label: 'Qty',
                  value: _formatQuantity(totalQuantity),
                  color: Colors.indigo,
                ),
              ),
            ],
          ),

          const SizedBox(height: 6),

          _rackSummaryBadge(
            icon: Icons.warning_amber_rounded,
            label: 'Low Stock',
            value: lowStockItems.length.toString(),
            color: lowStockItems.isEmpty ? Colors.green : Colors.red,
          ),

          const SizedBox(height: 8),

          // Item List
          Expanded(
            child: rackItems.isEmpty
                ? const Center(
                    child: Text(
                      'No items assigned',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                  )
                : ListView.separated(
                    padding: EdgeInsets.zero,
                    itemCount: rackItems.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 5),
                    itemBuilder: (context, index) {
                      return _rackItemRow(rackItems[index]);
                    },
                  ),
          ),

          const SizedBox(height: 5),

          Text(
            'Click to select • Double click to edit',
            style: TextStyle(fontSize: 9, color: Colors.grey.shade500),
          ),
        ],
      ),
    );
  }

  Widget _rackSummaryBadge({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.07),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.15)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              '$label: $value',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _rackItemRow(Map<String, dynamic> item) {
    final itemName = item['name']?.toString() ?? 'Unnamed Item';

    final quantity = _itemQuantity(item);

    final unit = item['unit']?.toString().trim().isNotEmpty == true
        ? item['unit'].toString()
        : 'pcs';

    final lowStock = _isLowStock(item);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 7),
      decoration: BoxDecoration(
        color: lowStock
            ? Colors.red.withOpacity(0.07)
            : const Color(0xffF8FAFC),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: lowStock
              ? Colors.red.withOpacity(0.25)
              : const Color(0xffE5E7EB),
        ),
      ),
      child: Row(
        children: [
          Icon(
            lowStock ? Icons.warning_amber_rounded : Icons.inventory_2_outlined,
            size: 15,
            color: lowStock ? Colors.red : Colors.blueGrey,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              itemName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: lowStock ? Colors.red.shade700 : const Color(0xff334155),
              ),
            ),
          ),
          const SizedBox(width: 4),
          Text(
            '${_formatQuantity(quantity)} $unit',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: lowStock ? Colors.red.shade700 : Colors.blueGrey.shade700,
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------
// GRID PAINTER
// ------------------------------------------------------------

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const gridSize = 32.0;

    final paint = Paint()
      ..color = const Color(0xffE2E8F0)
      ..strokeWidth = 1;

    for (double x = 0; x <= size.width; x += gridSize) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }

    for (double y = 0; y <= size.height; y += gridSize) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return false;
  }
}
