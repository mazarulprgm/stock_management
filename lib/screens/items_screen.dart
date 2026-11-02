// Pagination-ready ItemsScreen.
// Replace your existing lib/screens/items_screen.dart with this file.

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:store_management/screens/rack_map_screen.dart';

import '../main.dart';

class ItemsScreen extends StatefulWidget {
  final bool initialLowStockOnly;

  const ItemsScreen({super.key, this.initialLowStockOnly = false});

  @override
  State<ItemsScreen> createState() => ItemsScreenState();
}

class ItemsScreenState extends State<ItemsScreen> {

  bool showLowStockOnly = false;
  static const int _pageSize = 100;

  Timer? _refreshTimer;
  final ScrollController _scrollController = ScrollController();
  final TextEditingController searchController = TextEditingController();

  bool _isFetchingItems = false;
  bool _isLoadingMore = false;
  bool _hasMoreItems = true;

  int _currentPage = 0;

  List<Map<String, dynamic>> items = [];
  List<Map<String, dynamic>> racks = [];

  bool loading = true;
  String? errorMessage;
  String searchText = '';
  String selectedLocation = 'All Locations';



  @override
  void initState() {
    super.initState();

    fetchItems();
    fetchRacks();

    _scrollController.addListener(_onScroll);

    // Large item lists no longer refresh every 3 seconds.
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted || _isFetchingItems || _isLoadingMore) return;
      fetchItems(showLoader: false);
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _scrollController.dispose();
    searchController.dispose();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _fetchAllItemsForReport() async {
    const int reportPageSize = 500;
    int from = 0;

    final List<Map<String, dynamic>> allItems = [];

    while (true) {
      final to = from + reportPageSize - 1;

      final response = await supabase
          .from('items')
          .select('''
          id,
          name,
          imc,
          quantity,
          unit,
          low_stock_threshold,
          location,
          rack_id,
          racks (
            id,
            name
          )
        ''')
          .order('name')
          .range(from, to);

      final page = List<Map<String, dynamic>>.from(
        response.map(
              (row) => Map<String, dynamic>.from(row),
        ),
      );

      allItems.addAll(page);

      if (page.length < reportPageSize) {
        break;
      }

      from += reportPageSize;
    }

    return allItems;
  }

  bool _isLowStock(Map<String, dynamic> item) {
    final quantity =
        double.tryParse(item['quantity']?.toString() ?? '0') ?? 0;

    final threshold =
        double.tryParse(
          item['low_stock_threshold']?.toString() ?? '0',
        ) ??
            0;

    return quantity <= threshold;
  }

  void _onScroll() {
    if (!_scrollController.hasClients ||
        _isFetchingItems ||
        _isLoadingMore ||
        !_hasMoreItems) {
      return;
    }

    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 500) {
      fetchItems(showLoader: false, loadMore: true);
    }
  }

  Future<void> fetchItems({
    bool showLoader = true,
    bool loadMore = false,
  }) async {
    if (_isFetchingItems || _isLoadingMore) return;
    if (loadMore && !_hasMoreItems) return;

    if (loadMore) {
      _isLoadingMore = true;
    } else {
      _isFetchingItems = true;
    }

    try {
      if (showLoader && mounted) {
        setState(() {
          loading = true;
          errorMessage = null;
        });
      }

      if (!loadMore) {
        _currentPage = 0;
        _hasMoreItems = true;
      }

      final from = _currentPage * _pageSize;
      final to = from + _pageSize - 1;

      final response = await supabase
          .from('items')
          .select('''
            id,
            name,
            imc,
            quantity,
            unit,
            low_stock_threshold,
            location,
            rack_id,
            racks (
              id,
              name
            )
          ''')
          .order('name')
          .range(from, to);

      final newItems = List<Map<String, dynamic>>.from(
        response.map((row) => Map<String, dynamic>.from(row)),
      );

      if (!mounted) return;

      setState(() {
        if (loadMore) {
          items.addAll(newItems);
        } else {
          items = newItems;
        }

        loading = false;
        errorMessage = null;

        if (newItems.length < _pageSize) {
          _hasMoreItems = false;
        } else {
          _currentPage++;
        }
      });
    } catch (e) {
      if (!mounted) return;

      if (!loadMore) {
        setState(() {
          loading = false;
          errorMessage = e.toString();
        });
      } else {
        debugPrint('Load more items failed: $e');
      }
    } finally {
      _isFetchingItems = false;
      _isLoadingMore = false;
    }
  }

  Future<void> refreshItems() async {
    await fetchRacks();
    await fetchItems(showLoader: false);
  }

  Future<void> fetchRacks() async {
    try {
      final response = await supabase
          .from('racks')
          .select('id, name')
          .order('name');

      if (!mounted) return;

      setState(() {
        racks = List<Map<String, dynamic>>.from(response);
      });
    } catch (e) {
      debugPrint('Rack load failed: $e');
    }
  }

  // Dashboard থেকে Low Stock Tap এর জন্য Public Method
  void setLowStockFilter(bool value) {
    if (!mounted) return;
    setState(() {
      showLowStockOnly = value;
    });
  }

  void clearLowStockFilter() {
    if (!mounted) return;
    setState(() {
      showLowStockOnly = false;
    });
  }

  List<String> get locations {
    final result = <String>{'All Locations'};

    for (final item in items) {
      final location = item['location']?.toString().trim();
      if (location != null && location.isNotEmpty) {
        result.add(location);
      }
    }

    return result.toList();
  }

  List<Map<String, dynamic>> get filteredItems {
    final query = searchController.text.trim().toLowerCase();
    return items.where((item) {
      final name = item['name']?.toString().toLowerCase() ?? '';
      final imc = item['imc']?.toString().toLowerCase() ?? '';
      final location = item['location']?.toString().toLowerCase() ?? '';
      final rackData = item['racks'];
      final rackName = rackData is Map ? rackData['name']?.toString().toLowerCase() ?? '' : '';
      final locationMatch = selectedLocation == 'All Locations' || location == selectedLocation.toLowerCase();

      // Low Stock Filter - Dashboard থেকে Tap করলে এটা কাজ করবে
      final lowStockMatch = !showLowStockOnly || _isLowStock(item);

      return lowStockMatch && locationMatch && (query.isEmpty || name.contains(query) || imc.contains(query) || location.contains(query) || rackName.contains(query));
    }).toList();
  }

  String _formatPdfNumber(double value) {
    if (value == value.roundToDouble()) return value.toInt().toString();
    return value.toStringAsFixed(2);
  }

  Future<void> showStockPreview({
    bool lowStockOnly = false,
  }) async {
    try {
      // IMPORTANT:
      // Do not use `items` here because `items` is paginated.
      final allItems = await _fetchAllItemsForReport();

      final previewItems = lowStockOnly
          ? allItems.where(_isLowStock).toList()
          : allItems;

      if (!mounted) return;

      if (previewItems.isEmpty) {
        _showMessage(
          lowStockOnly
              ? 'No low stock items found'
              : 'No items available',
          Colors.orange,
        );
        return;
      }

      await showDialog(
        context: context,
        builder: (dialogContext) {
          return Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            child: SizedBox(
              width: 1050,
              height: 680,
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 16,
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: lowStockOnly
                                ? Colors.red.withOpacity(.10)
                                : Colors.blue.withOpacity(.10),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            lowStockOnly
                                ? Icons.warning_amber_rounded
                                : Icons.inventory_2_rounded,
                            color: lowStockOnly
                                ? Colors.red
                                : Colors.blue,
                          ),
                        ),
                        const SizedBox(width: 12),

                        Expanded(
                          child: Column(
                            crossAxisAlignment:
                            CrossAxisAlignment.start,
                            children: [
                              Text(
                                lowStockOnly
                                    ? 'Low Stock Items'
                                    : 'Stock List Preview',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${previewItems.length} items found',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey,
                                ),
                              ),
                            ],
                          ),
                        ),

                        IconButton(
                          onPressed: () {
                            Navigator.pop(dialogContext);
                          },
                          icon: const Icon(
                            Icons.close_rounded,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const Divider(height: 1),

                  Expanded(
                    child: ListView.separated(
                      padding: const EdgeInsets.all(18),
                      itemCount: previewItems.length,
                      separatorBuilder: (_, __) =>
                      const SizedBox(height: 10),
                      itemBuilder: (_, index) {
                        final item = previewItems[index];

                        final name =
                            item['name']?.toString() ??
                                'Unnamed Item';

                        final imc =
                            item['imc']?.toString() ?? '-';

                        final location =
                            item['location']?.toString() ??
                                'Main Store';

                        final unit =
                            item['unit']?.toString() ?? 'pcs';

                        final quantity =
                            double.tryParse(
                              item['quantity']
                                  ?.toString() ??
                                  '0',
                            ) ??
                                0;

                        final threshold =
                            double.tryParse(
                              item['low_stock_threshold']
                                  ?.toString() ??
                                  '0',
                            ) ??
                                0;

                        final isLowStock =
                            quantity <= threshold;

                        final rackData = item['racks'];

                        final rackName =
                        rackData is Map
                            ? rackData['name']
                            ?.toString() ??
                            'No Rack Assigned'
                            : 'No Rack Assigned';

                        return Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: isLowStock
                                ? Colors.red.withOpacity(.035)
                                : Colors.white,
                            borderRadius:
                            BorderRadius.circular(12),
                            border: Border.all(
                              color: isLowStock
                                  ? Colors.red.withOpacity(.20)
                                  : const Color(
                                0xffe5e7eb,
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: isLowStock
                                      ? Colors.red
                                      .withOpacity(.10)
                                      : Colors.blue
                                      .withOpacity(.08),
                                  borderRadius:
                                  BorderRadius.circular(9),
                                ),
                                child: Text(
                                  '${index + 1}',
                                  style: TextStyle(
                                    fontWeight:
                                    FontWeight.w800,
                                    color: isLowStock
                                        ? Colors.red
                                        : Colors.blue,
                                  ),
                                ),
                              ),

                              const SizedBox(width: 12),

                              Expanded(
                                flex: 3,
                                child: Column(
                                  crossAxisAlignment:
                                  CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name,
                                      maxLines: 1,
                                      overflow:
                                      TextOverflow.ellipsis,
                                      style:
                                      const TextStyle(
                                        fontWeight:
                                        FontWeight.w800,
                                        fontSize: 14,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      'IMC: $imc',
                                      style:
                                      const TextStyle(
                                        fontSize: 11,
                                        color: Colors.grey,
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              Expanded(
                                flex: 2,
                                child: _previewInfo(
                                  Icons.location_on_outlined,
                                  location,
                                ),
                              ),

                              Expanded(
                                flex: 2,
                                child: _previewInfo(
                                  Icons.storage_rounded,
                                  rackName,
                                ),
                              ),

                              Expanded(
                                flex: 2,
                                child: Column(
                                  crossAxisAlignment:
                                  CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      '${_formatPdfNumber(quantity)} $unit',
                                      style: TextStyle(
                                        fontWeight:
                                        FontWeight.w800,
                                        color: isLowStock
                                            ? Colors.red
                                            : Colors.green,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      'Alert: ${_formatPdfNumber(threshold)}',
                                      style:
                                      const TextStyle(
                                        fontSize: 10,
                                        color: Colors.grey,
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(width: 12),

                              Container(
                                padding:
                                const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: isLowStock
                                      ? Colors.red
                                      .withOpacity(.10)
                                      : Colors.green
                                      .withOpacity(.10),
                                  borderRadius:
                                  BorderRadius.circular(8),
                                ),
                                child: Text(
                                  isLowStock
                                      ? 'LOW STOCK'
                                      : 'IN STOCK',
                                  style: TextStyle(
                                    fontSize: 9,
                                    fontWeight:
                                    FontWeight.w800,
                                    color: isLowStock
                                        ? Colors.red
                                        : Colors.green,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),

                  const Divider(height: 1),

                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      mainAxisAlignment:
                      MainAxisAlignment.end,
                      children: [
                        TextButton.icon(
                          onPressed: () {
                            Navigator.pop(dialogContext);
                          },
                          icon: const Icon(
                            Icons.close_rounded,
                          ),
                          label: const Text('Close'),
                        ),

                        const SizedBox(width: 10),

                        ElevatedButton.icon(
                          onPressed: () async {
                            Navigator.pop(dialogContext);

                            await generateStockPdf(
                              lowStockOnly: lowStockOnly,
                            );
                          },
                          icon: const Icon(
                            Icons.picture_as_pdf_rounded,
                          ),
                          label: Text(
                            lowStockOnly
                                ? 'Download Low Stock PDF'
                                : 'Download Stock PDF',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    } catch (e) {
      _showMessage(
        'Failed to load stock report: $e',
        Colors.red,
      );
    }
  }

  Widget _previewInfo(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.grey.shade600),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              color: Color(0xff475569),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Future<void> saveItem({Map<String, dynamic>? item}) async {
    Map<String, dynamic>? latestItem;
    final isEditing = item != null;

    if (isEditing) {
      try {
        final id = item?['id'];
        if (id == null) {
          _showMessage('Item ID not found', Colors.orange);
          return;
        }

        final response = await supabase
            .from('items')
            .select('*')
            .eq('id', id)
            .maybeSingle();

        if (response == null) {
          _showMessage('Item not found', Colors.orange);
          return;
        }

        latestItem = Map<String, dynamic>.from(response);
      } catch (e) {
        _showMessage('Item load failed: $e', Colors.red);
        return;
      }
    }

    final nameController = TextEditingController(
      text: latestItem?['name']?.toString() ?? '',
    );
    final imcController = TextEditingController(
      text: latestItem?['imc']?.toString() ?? '',
    );
    final qtyController = TextEditingController(
      text: latestItem?['quantity']?.toString() ?? '0',
    );
    final unitController = TextEditingController(
      text: latestItem?['unit']?.toString() ?? 'pcs',
    );
    final thresholdController = TextEditingController(
      text: latestItem?['low_stock_threshold']?.toString() ?? '5',
    );
    final locationController = TextEditingController(
      text: latestItem?['location']?.toString() ?? 'Main Store',
    );

    String selectedRackValue = latestItem?['rack_id']?.toString() ?? '';
    final formKey = GlobalKey<FormState>();

    try {
      await showDialog(
        context: context,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (context, dialogSetState) {
              final hasRack = selectedRackValue.isNotEmpty &&
                  racks.any(
                        (r) => r['id']?.toString() == selectedRackValue,
                  );

              return AlertDialog(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                title: Row(
                  children: [
                    Icon(
                      isEditing
                          ? Icons.edit_rounded
                          : Icons.add_box_rounded,
                      color: Colors.blue,
                    ),
                    const SizedBox(width: 10),
                    Text(isEditing ? 'Edit Item' : 'Add Item'),
                  ],
                ),
                content: SizedBox(
                  width: 430,
                  child: Form(
                    key: formKey,
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          _formField(
                            controller: nameController,
                            label: 'Item Name',
                            icon: Icons.inventory_2_outlined,
                            validator: (v) =>
                            v == null || v.trim().isEmpty
                                ? 'Enter item name'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          _formField(
                            controller: imcController,
                            label: 'IMC',
                            icon: Icons.qr_code_2_rounded,
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _formField(
                                  controller: unitController,
                                  label: 'Unit',
                                  icon: Icons.straighten_rounded,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _formField(
                                  controller: qtyController,
                                  label: 'Quantity',
                                  icon: Icons.numbers_rounded,
                                  keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  validator: (v) =>
                                  double.tryParse(v ?? '') == null
                                      ? 'Invalid'
                                      : null,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          _formField(
                            controller: thresholdController,
                            label: 'Low Stock Alert',
                            icon: Icons.warning_amber_rounded,
                            keyboardType:
                            const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            validator: (v) =>
                            double.tryParse(v ?? '') == null
                                ? 'Invalid threshold'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          _formField(
                            controller: locationController,
                            label: 'Item Location',
                            icon: Icons.location_on_rounded,
                            validator: (v) =>
                            v == null || v.trim().isEmpty
                                ? 'Enter item location'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            value: hasRack ? selectedRackValue : '',
                            isExpanded: true,
                            decoration: _inputDecoration(
                              label: 'Rack Location',
                              icon: Icons.storage_rounded,
                            ),
                            items: [
                              const DropdownMenuItem(
                                value: '',
                                child: Text('No Rack Assigned'),
                              ),
                              ...racks.map((rack) {
                                return DropdownMenuItem<String>(
                                  value: rack['id']?.toString() ?? '',
                                  child: Text(
                                    rack['name']?.toString() ??
                                        'Unnamed Rack',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }),
                            ],
                            onChanged: (value) {
                              dialogSetState(() {
                                selectedRackValue = value ?? '';
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: const Text('Cancel'),
                  ),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.save_rounded),
                    label: Text(isEditing ? 'Update' : 'Save'),
                    onPressed: () async {
                      if (!formKey.currentState!.validate()) return;

                      final data = {
                        'name': nameController.text.trim(),
                        'imc': imcController.text.trim(),
                        'unit': unitController.text.trim(),
                        'quantity':
                        double.tryParse(qtyController.text.trim()) ?? 0,
                        'low_stock_threshold':
                        double.tryParse(
                          thresholdController.text.trim(),
                        ) ??
                            5,
                        'location': locationController.text.trim(),
                        'rack_id': selectedRackValue.isEmpty
                            ? null
                            : selectedRackValue,
                      };

                      try {
                        if (isEditing) {
                          await supabase
                              .from('items')
                              .update(data)
                              .eq('id', latestItem?['id']);
                        } else {
                          await supabase.from('items').insert(data);
                        }

                        if (!mounted) return;
                        Navigator.pop(dialogContext);
                        await fetchItems(showLoader: false);

                        _showMessage(
                          isEditing
                              ? 'Item updated successfully'
                              : 'Item added successfully',
                          Colors.green,
                        );
                      } catch (e) {
                        _showMessage('Failed to save item: $e', Colors.red);
                      }
                    },
                  ),
                ],
              );
            },
          );
        },
      );
    } finally {
      nameController.dispose();
      imcController.dispose();
      qtyController.dispose();
      unitController.dispose();
      thresholdController.dispose();
      locationController.dispose();
    }
  }

  Future<void> restockItem(Map<String, dynamic> item) async {
    final voucherController = TextEditingController();
    final addQtyController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    await showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Row(
            children: [
              Icon(Icons.add_shopping_cart_rounded, color: Colors.green),
              SizedBox(width: 10),
              Text('Restock Item'),
            ],
          ),
          content: SizedBox(
            width: 430,
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: voucherController,
                    decoration: InputDecoration(
                      labelText: 'Voucher Number',
                      hintText: 'Example: GRN-2026-001',
                      prefixIcon:
                      const Icon(Icons.receipt_long_rounded),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    validator: (v) => v == null || v.trim().isEmpty
                        ? 'Enter voucher number'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: addQtyController,
                    autofocus: true,
                    keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: 'Add Quantity',
                      prefixIcon: const Icon(Icons.add_rounded),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    validator: (v) {
                      final q = double.tryParse(v ?? '');
                      return q == null || q <= 0
                          ? 'Enter a valid quantity'
                          : null;
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton.icon(
              icon: const Icon(Icons.save_rounded),
              label: const Text('Save Restock'),
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;

                final addQty =
                    double.tryParse(addQtyController.text.trim()) ?? 0;
                final currentQty =
                    double.tryParse(item['quantity'].toString()) ?? 0;

                try {
                  await supabase
                      .from('items')
                      .update({'quantity': currentQty + addQty})
                      .eq('id', item['id']);

                  await supabase.from('transactions').insert({
                    'item_id': item['id'],
                    'type': 'RESTOCK',
                    'qty': addQty,
                    'voucher_no': voucherController.text.trim(),
                    'transaction_date':
                    DateTime.now().toIso8601String(),
                  });

                  if (!mounted) return;

                  Navigator.pop(dialogContext);
                  await fetchItems(showLoader: false);

                  _showMessage(
                    'Stock added successfully',
                    Colors.green,
                  );
                } catch (e) {
                  _showMessage(
                    'Failed to restock item: $e',
                    Colors.red,
                  );
                }
              },
            ),
          ],
        );
      },
    );

    voucherController.dispose();
    addQtyController.dispose();
  }

  Future<void> deleteItem(Map<String, dynamic> item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Delete Item'),
          content:
          Text('Are you sure you want to delete "${item['name']}"?'),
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
      await supabase.from('items').delete().eq('id', item['id']);
      await fetchItems(showLoader: false);
      _showMessage('Item deleted successfully', Colors.green);
    } catch (e) {
      _showMessage('Failed to delete item: $e', Colors.red);
    }
  }

  Future<void> generateStockPdf({
    bool lowStockOnly = false,
  }) async {
    try {
      // Fetch ALL items, not only currently loaded page.
      final allItems = await _fetchAllItemsForReport();

      final reportItems = lowStockOnly
          ? allItems.where(_isLowStock).toList()
          : allItems;

      if (reportItems.isEmpty) {
        _showMessage(
          lowStockOnly
              ? 'No low stock items available'
              : 'No stock data available',
          Colors.orange,
        );
        return;
      }

      final pdf = pw.Document();

      final dateText =
      DateFormat(
        'dd-MM-yyyy hh:mm a',
      ).format(DateTime.now());

      double totalRemaining = 0;
      int lowStockCount = 0;

      for (final item in reportItems) {
        final quantity =
            double.tryParse(
              item['quantity']?.toString() ?? '0',
            ) ??
                0;

        totalRemaining += quantity;

        if (_isLowStock(item)) {
          lowStockCount++;
        }
      }

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4.landscape,
          margin: const pw.EdgeInsets.all(24),

          header: (_) {
            return pw.Column(
              crossAxisAlignment:
              pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  lowStockOnly
                      ? 'LOW STOCK REPORT'
                      : 'ITEMS STOCK REPORT',
                  style: pw.TextStyle(
                    fontSize: 22,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),

                pw.SizedBox(height: 5),

                pw.Text(
                  'Generated: $dateText',
                  style: const pw.TextStyle(
                    fontSize: 10,
                    color: PdfColors.grey700,
                  ),
                ),

                pw.SizedBox(height: 5),

                pw.Text(
                  'Total records: ${reportItems.length}',
                  style: const pw.TextStyle(
                    fontSize: 10,
                    color: PdfColors.grey700,
                  ),
                ),

                pw.SizedBox(height: 12),

                pw.Divider(),
              ],
            );
          },

          footer: (context) {
            return pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.Text(
                'Page ${context.pageNumber} '
                    'of ${context.pagesCount}',
                style: const pw.TextStyle(
                  fontSize: 9,
                  color: PdfColors.grey700,
                ),
              ),
            );
          },

          build: (_) {
            return [
              pw.Row(
                children: [
                  _pdfSummaryCard(
                    title: 'Total Items',
                    value: reportItems.length.toString(),
                  ),

                  pw.SizedBox(width: 12),

                  _pdfSummaryCard(
                    title: 'Total Remaining',
                    value: _formatPdfNumber(
                      totalRemaining,
                    ),
                  ),

                  pw.SizedBox(width: 12),

                  _pdfSummaryCard(
                    title: 'Low Stock Items',
                    value: lowStockCount.toString(),
                  ),
                ],
              ),

              pw.SizedBox(height: 22),

              pw.TableHelper.fromTextArray(
                headers: const [
                  'SL',
                  'Item Name',
                  'IMC',
                  'Location',
                  'Rack',
                  'Remaining Qty',
                  'Unit',
                  'Low Alert',
                  'Status',
                ],

                data: List.generate(
                  reportItems.length,
                      (index) {
                    final item = reportItems[index];

                    final quantity =
                        double.tryParse(
                          item['quantity']
                              ?.toString() ??
                              '0',
                        ) ??
                            0;

                    final threshold =
                        double.tryParse(
                          item['low_stock_threshold']
                              ?.toString() ??
                              '0',
                        ) ??
                            0;

                    final rackData =
                    item['racks'];

                    final rackName =
                    rackData is Map
                        ? rackData['name']
                        ?.toString() ??
                        'No Rack'
                        : 'No Rack';

                    final lowStock =
                        quantity <= threshold;

                    return [
                      '${index + 1}',

                      item['name']?.toString() ??
                          'Unnamed Item',

                      item['imc']?.toString() ?? '-',

                      item['location']?.toString() ??
                          'Main Store',

                      rackName,

                      _formatPdfNumber(quantity),

                      item['unit']?.toString() ??
                          'pcs',

                      _formatPdfNumber(
                        threshold,
                      ),

                      lowStock
                          ? 'LOW STOCK'
                          : 'IN STOCK',
                    ];
                  },
                ),

                headerDecoration:
                const pw.BoxDecoration(
                  color: PdfColors.blueGrey800,
                ),

                headerStyle: pw.TextStyle(
                  color: PdfColors.white,
                  fontSize: 9,
                  fontWeight:
                  pw.FontWeight.bold,
                ),

                cellStyle:
                const pw.TextStyle(
                  fontSize: 8,
                ),

                cellPadding:
                const pw.EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 7,
                ),

                border:
                pw.TableBorder.all(
                  color: PdfColors.grey400,
                  width: .5,
                ),
              ),

              pw.SizedBox(height: 18),

              pw.Align(
                alignment:
                pw.Alignment.centerRight,
                child: pw.Text(
                  'Total Remaining Quantity: '
                      '${_formatPdfNumber(totalRemaining)}',
                  style: pw.TextStyle(
                    fontSize: 12,
                    fontWeight:
                    pw.FontWeight.bold,
                  ),
                ),
              ),
            ];
          },
        ),
      );

      final bytes = await pdf.save();

      await Printing.sharePdf(
        bytes: bytes,
        filename: lowStockOnly
            ? 'low_stock_report.pdf'
            : 'items_stock_report.pdf',
      );
    } catch (e) {
      _showMessage(
        'PDF generation failed: $e',
        Colors.red,
      );
    }
  }

  pw.Widget _pdfSummaryCard({
    required String title,
    required String value,
  }) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.all(12),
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
              style: const pw.TextStyle(
                fontSize: 9,
                color: PdfColors.grey700,
              ),
            ),
            pw.SizedBox(height: 6),
            pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 16,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String label,
    required IconData icon,
  }) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, size: 20),
      filled: true,
      fillColor: const Color(0xfff7f9fc),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xffe2e7ef)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xffe2e7ef)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide:
        const BorderSide(color: Colors.blue, width: 1.5),
      ),
    );
  }

  Widget _formField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      validator: validator,
      decoration: _inputDecoration(
        label: label,
        icon: icon,
      ),
    );
  }

  void _showMessage(String message, Color color) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visibleItems = filteredItems;

    return Scaffold(
      backgroundColor: const Color(0xfff5f7fb),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
        child: Column(
          children: [
            _topHeader(),
            const SizedBox(height: 18),
            _searchBar(),
            const SizedBox(height: 18),
            Expanded(
              child: loading
                  ? const Center(child: CircularProgressIndicator())
                  : errorMessage != null
                  ? _errorView()
                  : visibleItems.isEmpty
                  ? _emptyView()
                  : RefreshIndicator(
                onRefresh: () =>
                    fetchItems(showLoader: false),
                child: GridView.builder(
                  controller: _scrollController,
                  physics:
                  const AlwaysScrollableScrollPhysics(),
                  padding:
                  const EdgeInsets.only(bottom: 90),
                  gridDelegate:
                  const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 420,
                    mainAxisExtent: 235,
                    crossAxisSpacing: 15,
                    mainAxisSpacing: 15,
                  ),
                  itemCount: visibleItems.length +
                      (_hasMoreItems ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (index >= visibleItems.length) {
                      return const Center(
                        child: Padding(
                          padding: EdgeInsets.all(20),
                          child:
                          CircularProgressIndicator(),
                        ),
                      );
                    }

                    final item = visibleItems[index];

                    return ItemCard(
                      item: item,
                      onTap: () {
                        final rackData = item['racks'];
                        final rackId = rackData is Map
                            ? rackData['id']?.toString()
                            : item['rack_id']?.toString();

                        if (rackId == null ||
                            rackId.isEmpty) {
                          _showMessage(
                            'No rack added this item',
                            Colors.orange,
                          );
                          return;
                        }

                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                RackMapScreen(
                                  rackId: rackId,
                                ),
                          ),
                        );
                      },
                      onRestock: () =>
                          restockItem(item),
                      onEdit: () => saveItem(
                        item: {'id': item['id']},
                      ),
                      onDelete: () =>
                          deleteItem(item),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => saveItem(),
        backgroundColor: Color(0xff00A6C7),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Item'),
      ),
    );
  }

  Widget _topHeader() {
    return Row(
      children: [
        OutlinedButton.icon(
          onPressed: items.isEmpty
              ? null
              : () => showStockPreview(),
          icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
          label: const Text('Stock PDF'),
        ),
        const SizedBox(width: 10),
        OutlinedButton.icon(
          onPressed: items.isEmpty
              ? null
              : () => showStockPreview(lowStockOnly: true),
          icon: const Icon(Icons.warning_amber_rounded, size: 18),
          label: const Text('Low Stock'),
        ),
        const SizedBox(width: 10),
        Tooltip(
          message: 'Refresh Items',
          child: IconButton(
            onPressed: _isFetchingItems
                ? null
                : () => refreshItems(),
            icon: _isFetchingItems
                ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
              ),
            )
                : const Icon(Icons.refresh_rounded),
            style: IconButton.styleFrom(
              foregroundColor: Colors.blue,
              backgroundColor: Colors.white,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Container(
          padding:
          const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border:
            Border.all(color: const Color(0xffe4e8ef)),
          ),
          child: Text(
            '${items.length}${_hasMoreItems ? '+' : ''} Loaded',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: Color(0xff4b5563),
              fontSize: 13,
            ),
          ),
        ),
      ],
    );
  }

  Widget _searchBar() {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: searchController,
            onChanged: (value) {
              setState(() => searchText = value);
            },
            decoration: InputDecoration(
              hintText:
              'Search by item name, IMC or rack...',
              prefixIcon:
              Icon(
                Icons.search_rounded,
                color: const Color(0xff00A6C7),
              ),
              suffixIcon: searchText.isNotEmpty
                  ? IconButton(
                onPressed: () {
                  searchController.clear();
                  setState(() => searchText = '');
                },
                icon: const Icon(Icons.clear_rounded),
              )
                  : null,
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderSide: BorderSide(color: Color(0xff00A6C7)),
                borderRadius: BorderRadius.circular(13),
              ),
              focusColor: Color(0xff00A6C7),

            ),
          ),
        ),
        const SizedBox(width: 10),
        Container(
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(13),
            border:
            Border.all(color: const Color(0xff00A6C7)),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: locations.contains(selectedLocation)
                  ? selectedLocation
                  : 'All Locations',
              items: locations.map((location) {
                return DropdownMenuItem(
                  value: location,
                  child: Text(
                    location,
                    style: const TextStyle(fontSize: 13),
                  ),
                );
              }).toList(),
              onChanged: (value) {
                if (value == null) return;
                setState(() => selectedLocation = value);
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _emptyView() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.inventory_2_outlined,
            size: 55,
            color: Colors.blue,
          ),
          const SizedBox(height: 15),
          Text(
            searchText.isEmpty
                ? 'No items available'
                : 'No matching items found',
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 7),
          const Text(
            'Add a new item to get started.',
            style: TextStyle(color: Colors.grey),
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
          const Icon(
            Icons.error_outline_rounded,
            color: Colors.red,
            size: 45,
          ),
          const SizedBox(height: 12),
          const Text(
            'Failed to load items',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: () => fetchItems(),
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

class ItemCard extends StatefulWidget {
  final Map<String, dynamic> item;
  final VoidCallback? onTap;
  final VoidCallback? onRestock;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const ItemCard({
    super.key,
    required this.item,
    this.onTap,
    this.onRestock,
    this.onEdit,
    this.onDelete,
  });

  @override
  State<ItemCard> createState() => _ItemCardState();
}

class _ItemCardState extends State<ItemCard> {
  bool hovered = false;

  String _formatNumber(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value
        .toStringAsFixed(2)
        .replaceFirst(RegExp(r'\.?0+$'), '');
  }

  Widget _infoBadge({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding:
      const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: color.withOpacity(.07),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withOpacity(.12)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    color: color.withOpacity(.85),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xff273142),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _locationBadge(String location) {
    return Container(
      width: double.infinity,
      padding:
      const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0xfff8fafc),
        borderRadius: BorderRadius.circular(10),
        border:
        Border.all(color: const Color(0xffe5e7eb)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.location_on_outlined,
            size: 17,
            color: Color(0xff64748b),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              location,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                color: Color(0xff475569),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;

    final name = item['name']?.toString() ?? 'Unnamed Item';
    final imc = item['imc']?.toString() ?? 'No IMC';


    final quantity =
        double.tryParse(item['quantity']?.toString() ?? '0') ?? 0;

    final unit =
    item['unit']?.toString().trim().isNotEmpty == true
        ? item['unit'].toString()
        : 'pcs';

    final threshold =
        double.tryParse(
          item['low_stock_threshold']?.toString() ?? '5',
        ) ??
            5;

    final isLowStock = quantity <= threshold;
    final statusColor = isLowStock ? Colors.red : Colors.green;

    final rackData = item['racks'];
    final rackName = rackData is Map &&
        rackData['name'] != null &&
        rackData['name'].toString().trim().isNotEmpty
        ? rackData['name'].toString()
        : 'No Rack Assigned';

    final location =
    item['location']?.toString().trim().isNotEmpty == true
        ? item['location'].toString()
        : 'Main Store';

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => hovered = true),
      onExit: (_) => setState(() => hovered = false),
      child: AnimatedScale(
        scale: hovered ? 1.015 : 1,
        duration: const Duration(milliseconds: 160),
        child: Card(
          margin: EdgeInsets.zero,
          elevation: hovered ? 4 : 1,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: hovered
                  ? statusColor.withOpacity(.35)
                  : const Color(0xffe6eaf0),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onTap,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 43,
                        height: 43,
                        decoration: BoxDecoration(
                          color: statusColor.withOpacity(.10),
                          borderRadius:
                          BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.inventory_2_rounded,
                          color: statusColor,
                          size: 23,
                        ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment:
                          CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              maxLines: 1,
                              overflow:
                              TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: Color(0xff273142),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'IMC: $imc',
                              maxLines: 1,
                              overflow:
                              TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ),
                      PopupMenuButton<String>(
                        onSelected: (value) {
                          if (value == 'restock') {
                            widget.onRestock?.call();
                          } else if (value == 'edit') {
                            widget.onEdit?.call();
                          } else if (value == 'delete') {
                            widget.onDelete?.call();
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: 'restock',
                            child: Text('Restock'),
                          ),
                          PopupMenuItem(
                            value: 'edit',
                            child: Text('Edit'),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text('Delete'),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _infoBadge(
                          icon: Icons.inventory_2_rounded,
                          label: 'Quantity',
                          value:
                          '${_formatNumber(quantity)} $unit',
                          color: Colors.blue,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _infoBadge(
                          icon: Icons.storage_rounded,
                          label: 'Rack',
                          value: rackName,
                          color: Colors.deepPurple,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _locationBadge(location),
                  const Spacer(),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          isLowStock
                              ? 'Stock needs attention'
                              : 'Stock level is healthy',
                          style: TextStyle(
                            fontSize: 11,
                            color: statusColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: widget.onRestock,
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.green.withOpacity(.10),
                            borderRadius:
                            BorderRadius.circular(8),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.add_rounded,
                                size: 15,
                                color: Colors.green,
                              ),
                              SizedBox(width: 3),
                              Text(
                                'Restock',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.green,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
