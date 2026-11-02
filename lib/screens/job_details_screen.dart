import 'package:flutter/material.dart';

import '../main.dart';
import '../widgets/metal_weight_calculator.dart';

class JobDetailsScreen extends StatefulWidget {
  final Map<String, dynamic> job;

  const JobDetailsScreen({super.key, required this.job});

  @override
  State<JobDetailsScreen> createState() => _JobDetailsScreenState();
}

class _JobDetailsScreenState extends State<JobDetailsScreen> {
  // =========================================================
  // DATA
  // =========================================================

  List<Map<String, dynamic>> transactions = [];

  // Worker Supabase
  List<Map<String, dynamic>> shops = [];
  List<Map<String, dynamic>> workers = [];

  // Main Supabase
  List<Map<String, dynamic>> items = [];

  String? selectedShop;

  bool loading = true;
  bool loadingShops = false;
  bool loadingWorkers = false;

  // =========================================================
  // INIT
  // =========================================================

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      loadData();
    });
  }

  // =========================================================
  // LOAD ALL DATA
  // =========================================================

  Future<void> loadData() async {
    if (!mounted) return;

    setState(() {
      loading = true;
    });

    try {
      await Future.wait([loadShops(), loadItems(), loadTransactions()]);
    } catch (e) {
      debugPrint('Load data error: $e');

      if (mounted) {
        showMessage('Data loading failed: $e', isError: true);
      }
    }

    if (!mounted) return;

    setState(() {
      loading = false;
    });
  }

  // =========================================================
  // LOAD SHOPS FROM SECOND SUPABASE
  // =========================================================

  Future<void> loadShops() async {
    try {
      setState(() {
        loadingShops = true;
      });

      final response = await workerSupabase
          .from('worker')
          .select('shop_name')
          .not('shop_name', 'is', null);

      final Set<String> uniqueShops = {};

      for (final row in response) {
        final shop = row['shop_name']?.toString().trim() ?? '';

        if (shop.isNotEmpty) {
          uniqueShops.add(shop);
        }
      }

      final shopList = uniqueShops.toList();

      shopList.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

      if (!mounted) return;

      setState(() {
        shops = shopList.map((name) => {'name': name}).toList();

        loadingShops = false;
      });

      debugPrint('Shops loaded: ${shopList.length}');
    } catch (e) {
      debugPrint('Load shops error: $e');

      if (!mounted) return;

      setState(() {
        loadingShops = false;
      });
    }
  }

  // =========================================================
  // LOAD WORKERS BY SHOP
  // =========================================================

  Future<void> loadWorkersByShop(String shopName) async {
    try {
      setState(() {
        loadingWorkers = true;
        workers = [];
      });

      final response = await workerSupabase
          .from('worker')
          .select('shop_name, worker_name')
          .eq('shop_name', shopName);

      final Map<String, String> uniqueWorkers = {};

      for (final row in response) {
        final rowShop = row['shop_name']?.toString().trim() ?? '';

        if (rowShop.toLowerCase() != shopName.trim().toLowerCase()) {
          continue;
        }

        final workerValue = row['worker_name']?.toString().trim() ?? '';

        if (workerValue.isEmpty) continue;

        // Support comma-separated worker names
        final names = workerValue.split(',');

        for (final name in names) {
          final cleanName = name.trim();

          if (cleanName.isEmpty) continue;

          final key = cleanName.toLowerCase();

          if (!uniqueWorkers.containsKey(key)) {
            uniqueWorkers[key] = cleanName;
          }
        }
      }

      final workerNames = uniqueWorkers.values.toList();

      workerNames.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

      final workerList = workerNames.map((name) {
        return <String, dynamic>{
          'id': name,
          'name': name,
          'worker_name': name,
          'shop_name': shopName,
          'designation': '',
        };
      }).toList();

      if (!mounted) return;

      setState(() {
        workers = workerList;
        loadingWorkers = false;
      });

      debugPrint('Workers for $shopName: ${workerList.length}');
    } catch (e) {
      debugPrint('Load workers error: $e');

      if (!mounted) return;

      setState(() {
        workers = [];
        loadingWorkers = false;
      });

      showMessage('Worker loading failed: $e', isError: true);
    }
  }

  // =========================================================
  // LOAD ITEMS FROM MAIN SUPABASE
  // =========================================================

  Future<void> loadItems() async {
    try {
      final response = await supabase.from('items').select().order('name');

      final itemList = List<Map<String, dynamic>>.from(response);

      if (!mounted) return;

      setState(() {
        items = itemList;
      });

      debugPrint('Items loaded: ${itemList.length}');
    } catch (e) {
      debugPrint('Load items error: $e');

      if (!mounted) return;

      setState(() {
        items = [];
      });
    }
  }

  // =========================================================
  // LOAD TRANSACTIONS
  // =========================================================

  Future<void> loadTransactions() async {
    try {
      final jobId = widget.job['id'];

      if (jobId == null) {
        transactions = [];
        return;
      }

      final response = await supabase
          .from('transactions')
          .select('''
            *,
            items (
              id,
              name,
              imc,
              unit
            )
          ''')
          .eq('job_id', jobId)
          .eq('type', 'ISSUE')
          .order('transaction_date', ascending: false);

      final transactionList = List<Map<String, dynamic>>.from(response);

      if (!mounted) return;

      setState(() {
        transactions = transactionList;
      });

      debugPrint('Transactions loaded: ${transactionList.length}');
    } catch (e) {
      debugPrint('Load transactions error: $e');

      if (!mounted) return;

      setState(() {
        transactions = [];
      });
    }
  }

  // =========================================================
  // ISSUE MATERIAL
  // =========================================================

  Future<void> issueMaterial() async {
    // -------------------------------------------------------
    // No shop
    // -------------------------------------------------------

    if (shops.isEmpty) {
      await loadShops();
    }

    if (shops.isEmpty) {
      showMessage('No shop found in worker database.', isError: true);
      return;
    }

    // -------------------------------------------------------
    // No items
    // -------------------------------------------------------

    if (items.isEmpty) {
      await loadItems();
    }

    if (items.isEmpty) {
      showMessage(
        'No material found. Please add material from Items screen first.',
        isError: true,
      );
      return;
    }

    final formKey = GlobalKey<FormState>();

    String? dialogSelectedShop;
    String? selectedWorkerId;
    String? selectedItemId;

    bool dialogSaving = false;

    final qtyController = TextEditingController();
    final voucherController = TextEditingController();
    final noteController = TextEditingController();

    final issued = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            // ------------------------------------------------
            // Selected worker
            // ------------------------------------------------

            Map<String, dynamic>? selectedWorker;

            if (selectedWorkerId != null) {
              for (final worker in workers) {
                if (worker['id'].toString() == selectedWorkerId) {
                  selectedWorker = worker;
                  break;
                }
              }
            }

            // ------------------------------------------------
            // Selected item
            // ------------------------------------------------

            Map<String, dynamic>? selectedItem;

            if (selectedItemId != null) {
              for (final item in items) {
                if (item['id'].toString() == selectedItemId) {
                  selectedItem = item;
                  break;
                }
              }
            }

            final bool selectedItemExists = selectedItem != null;

            final double availableQty = selectedItemExists
                ? double.tryParse(selectedItem!['quantity'].toString()) ?? 0
                : 0;

            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),

              titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 10),

              contentPadding: const EdgeInsets.fromLTRB(24, 10, 24, 10),

              actionsPadding: const EdgeInsets.fromLTRB(24, 10, 24, 20),

              title: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Colors.orange.shade600, Colors.red.shade500],
                      ),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: const Icon(
                      Icons.outbox_outlined,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Issue Material',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),

              content: SizedBox(
                width: 540,
                child: Form(
                  key: formKey,
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // =================================================
                        // METAL CALCULATOR
                        // =================================================

                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Colors.orange.shade50,
                                Colors.red.shade50,
                              ],
                            ),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.orange.shade100),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: Colors.orange.shade600,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Icon(
                                      Icons.calculate_outlined,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 9),
                                  const Expanded(
                                    child: Text(
                                      'Metal Weight Calculator',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 10),

                              MetalWeightCalculator(
                                onWeightCalculated: (weightKg) {
                                  setDialogState(() {
                                    qtyController.text = weightKg
                                        .toStringAsFixed(3);
                                  });
                                },
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 20),
                        // =================================================
                        // SHOP
                        // =================================================

                        const Text(
                          'Shop & Worker',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 8),

                        DropdownButtonFormField<String>(
                          value: dialogSelectedShop,
                          isExpanded: true,
                          decoration: inputDecoration(
                            label: 'Select Shop *',
                            icon: Icons.store_outlined,
                          ),
                          items: shops.map((shop) {
                            final name = shop['name']?.toString() ?? '';

                            return DropdownMenuItem<String>(
                              value: name,
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: Colors.purple.shade50,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(
                                      Icons.store_outlined,
                                      color: Colors.purple.shade700,
                                      size: 19,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      name,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Please select a shop';
                            }

                            return null;
                          },
                          onChanged: (value) async {
                            setDialogState(() {
                              dialogSelectedShop = value;
                              selectedWorkerId = null;
                              workers = [];
                            });

                            if (value != null) {
                              try {
                                final response = await workerSupabase
                                    .from('worker')
                                    .select('shop_name, worker_name')
                                    .eq('shop_name', value);

                                final Map<String, String> uniqueWorkers = {};

                                for (final row in response) {
                                  final names =
                                      row['worker_name']?.toString().split(
                                        ',',
                                      ) ??
                                      [];

                                  for (final name in names) {
                                    final clean = name.trim();

                                    if (clean.isEmpty) {
                                      continue;
                                    }

                                    uniqueWorkers[clean.toLowerCase()] = clean;
                                  }
                                }

                                final names = uniqueWorkers.values.toList();

                                names.sort(
                                  (a, b) => a.toLowerCase().compareTo(
                                    b.toLowerCase(),
                                  ),
                                );

                                final list = names.map((name) {
                                  return <String, dynamic>{
                                    'id': name,
                                    'name': name,
                                    'worker_name': name,
                                    'shop_name': value,
                                    'designation': '',
                                  };
                                }).toList();

                                if (!dialogContext.mounted) {
                                  return;
                                }

                                setDialogState(() {
                                  workers = list;
                                });
                              } catch (e) {
                                debugPrint('Worker loading error: $e');

                                if (!dialogContext.mounted) {
                                  return;
                                }

                                setDialogState(() {
                                  workers = [];
                                });

                                showMessage(
                                  'Worker loading failed: $e',
                                  isError: true,
                                );
                              }
                            }
                          },
                        ),

                        const SizedBox(height: 14),

                        // =================================================
                        // WORKER
                        // =================================================
                        DropdownButtonFormField<String>(
                          value: selectedWorkerId,
                          isExpanded: true,
                          decoration: inputDecoration(
                            label: dialogSelectedShop == null
                                ? 'Select Shop First'
                                : 'Select Worker *',
                            icon: Icons.person_outline,
                          ),
                          items: workers.map((worker) {
                            final workerId = worker['id'].toString();

                            final workerName =
                                worker['name']?.toString() ?? 'Unnamed Worker';

                            return DropdownMenuItem<String>(
                              value: workerId,
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 15,
                                    backgroundColor: Colors.indigo.shade50,
                                    child: Text(
                                      workerName.isEmpty
                                          ? '?'
                                          : workerName
                                                .substring(0, 1)
                                                .toUpperCase(),
                                      style: TextStyle(
                                        color: Colors.indigo.shade700,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      workerName,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                          validator: (value) {
                            if (dialogSelectedShop == null) {
                              return 'Please select a shop first';
                            }

                            if (value == null || value.isEmpty) {
                              return 'Please select a worker';
                            }

                            return null;
                          },
                          onChanged: workers.isEmpty
                              ? null
                              : (value) {
                                  setDialogState(() {
                                    selectedWorkerId = value;
                                  });
                                },
                        ),

                        if (dialogSelectedShop != null && workers.isEmpty) ...[
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.orange.shade50,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.orange.shade100),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.info_outline,
                                  size: 18,
                                  color: Colors.orange.shade700,
                                ),
                                const SizedBox(width: 8),
                                const Expanded(
                                  child: Text(
                                    'No worker found for this shop.',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        const SizedBox(height: 20),

                        // =================================================
                        // MATERIAL
                        // =================================================
                        const Text(
                          'Material Information',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 8),

                        DropdownButtonFormField<String>(
                          value: selectedItemId,
                          isExpanded: true,
                          decoration: inputDecoration(
                            label: 'Select Material *',
                            icon: Icons.inventory_2_outlined,
                          ),
                          items: items.map((item) {
                            final id = item['id'].toString();

                            final name =
                                item['name']?.toString() ?? 'Unnamed Item';

                            final imc = item['imc']?.toString().trim() ?? '';

                            final unit = item['unit']?.toString() ?? '';

                            final stock =
                                double.tryParse(item['quantity'].toString()) ??
                                0;

                            return DropdownMenuItem<String>(
                              value: id,
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: Colors.blue.shade50,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(
                                      Icons.inventory_2_outlined,
                                      size: 19,
                                      color: Colors.blue.shade700,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      '$name'
                                      '${imc.isEmpty ? '' : ' - $imc'}'
                                      ' | Stock: ${formatNumber(stock)} $unit',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Please select a material';
                            }

                            return null;
                          },
                          onChanged: (value) {
                            setDialogState(() {
                              selectedItemId = value;
                            });
                          },
                        ),

                        // =================================================
                        // STOCK
                        // =================================================
                        if (selectedItemExists) ...[
                          const SizedBox(height: 12),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.blue.shade50,
                                  Colors.indigo.shade50,
                                ],
                              ),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: Colors.blue.shade100),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(9),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    Icons.inventory,
                                    color: Colors.blue.shade700,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Available Stock',
                                        style: TextStyle(
                                          color: Colors.blue.shade700,
                                          fontSize: 12,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '${formatNumber(availableQty)} '
                                        '${selectedItem!['unit'] ?? ''}',
                                        style: TextStyle(
                                          color: Colors.blue.shade900,
                                          fontSize: 17,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        const SizedBox(height: 20),

                        // =================================================
                        // QUANTITY
                        // =================================================
                        TextFormField(
                          controller: qtyController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: inputDecoration(
                            label: 'Issue Quantity *',
                            icon: Icons.numbers_outlined,
                          ),
                          validator: (value) {
                            final text = value?.trim() ?? '';

                            if (text.isEmpty) {
                              return 'Please enter quantity';
                            }

                            final quantity = double.tryParse(text);

                            if (quantity == null || quantity <= 0) {
                              return 'Enter a valid quantity';
                            }

                            if (!selectedItemExists) {
                              return 'Please select material first';
                            }

                            if (quantity > availableQty) {
                              return 'Insufficient stock';
                            }

                            return null;
                          },
                        ),

                        const SizedBox(height: 14),

                        // =================================================
                        // VOUCHER
                        // =================================================
                        TextFormField(
                          controller: voucherController,
                          decoration: inputDecoration(
                            label: 'Issue Voucher / Reference',
                            icon: Icons.receipt_long_outlined,
                          ),
                        ),

                        const SizedBox(height: 14),

                        // =================================================
                        // NOTE
                        // =================================================
                        TextFormField(
                          controller: noteController,
                          maxLines: 3,
                          decoration: inputDecoration(
                            label: 'Note',
                            icon: Icons.notes_outlined,
                          ),
                        ),

                        if (selectedWorker != null) ...[
                          const SizedBox(height: 14),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.green.shade50,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.green.shade100),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.check_circle_outline,
                                  color: Colors.green.shade700,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Material will be issued to '
                                    '${selectedWorker!['name']}'
                                    '${dialogSelectedShop == null ? '' : ' • $dialogSelectedShop'}',
                                    style: TextStyle(
                                      color: Colors.green.shade800,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),

              // =========================================================
              // ACTIONS
              // =========================================================
              actions: [
                OutlinedButton(
                  onPressed: dialogSaving
                      ? null
                      : () {
                          Navigator.pop(dialogContext, false);
                        },
                  child: const Text('Cancel'),
                ),

                const SizedBox(width: 8),

                ElevatedButton.icon(
                  onPressed: dialogSaving
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) {
                            return;
                          }

                          if (dialogSelectedShop == null ||
                              selectedWorkerId == null ||
                              selectedItemId == null) {
                            return;
                          }

                          final quantity = double.tryParse(
                            qtyController.text.trim(),
                          );

                          if (quantity == null || quantity <= 0) {
                            return;
                          }

                          Map<String, dynamic>? selectedItemData;

                          for (final item in items) {
                            if (item['id'].toString() == selectedItemId) {
                              selectedItemData = item;
                              break;
                            }
                          }

                          if (selectedItemData == null) {
                            showMessage('Material not found.', isError: true);
                            return;
                          }

                          final currentStock =
                              double.tryParse(
                                selectedItemData['quantity'].toString(),
                              ) ??
                              0;

                          if (quantity > currentStock) {
                            showMessage(
                              'Insufficient stock. Available: ${formatNumber(currentStock)}',
                              isError: true,
                            );
                            return;
                          }

                          String workerName = '';

                          for (final worker in workers) {
                            if (worker['id'].toString() == selectedWorkerId) {
                              workerName = worker['name']?.toString() ?? '';
                              break;
                            }
                          }

                          if (workerName.isEmpty) {
                            showMessage(
                              'Please select a worker.',
                              isError: true,
                            );
                            return;
                          }

                          setDialogState(() {
                            dialogSaving = true;
                          });

                          try {
                            final newStock = currentStock - quantity;

                            // ---------------------------------------------
                            // UPDATE STOCK
                            // ---------------------------------------------

                            await supabase
                                .from('items')
                                .update({'quantity': newStock})
                                .eq('id', selectedItemId!);

                            // ---------------------------------------------
                            // INSERT TRANSACTION
                            // ---------------------------------------------

                            await supabase.from('transactions').insert({
                              'item_id': selectedItemId,
                              'worker_id': null,
                              'job_id': widget.job['id'],
                              'type': 'ISSUE',
                              'qty': quantity,
                              'issuer_name': workerName,
                              'voucher_no': voucherController.text.trim(),
                              'note':
                                  '${dialogSelectedShop ?? ''}'
                                  '${dialogSelectedShop == null || noteController.text.trim().isEmpty ? '' : ' | '}${noteController.text.trim()}',
                              'transaction_date': DateTime.now()
                                  .toIso8601String(),
                            });

                            if (!dialogContext.mounted) {
                              return;
                            }

                            Navigator.pop(dialogContext, true);
                          } catch (e) {
                            debugPrint('Issue material error: $e');

                            if (!dialogContext.mounted) {
                              return;
                            }

                            setDialogState(() {
                              dialogSaving = false;
                            });

                            showMessage(
                              'Material issue failed: $e',
                              isError: true,
                            );
                          }
                        },
                  icon: dialogSaving
                      ? const SizedBox(
                          width: 17,
                          height: 17,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.outbox_outlined),
                  label: Text(dialogSaving ? 'Saving...' : 'Issue Material'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange.shade600,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 13,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    qtyController.dispose();
    voucherController.dispose();
    noteController.dispose();

    if (issued == true) {
      await loadData();

      if (mounted) {
        showMessage('Material issued successfully');
      }
    }
  }

  // =========================================================
  // NUMBER FORMAT
  // =========================================================

  String formatNumber(dynamic value) {
    final number = double.tryParse(value.toString()) ?? 0;

    if (number == number.roundToDouble()) {
      return number.toInt().toString();
    }

    return number.toStringAsFixed(2);
  }

  // =========================================================
  // DATE FORMAT
  // =========================================================

  String formatDate(dynamic value) {
    if (value == null) return '-';

    try {
      final date = DateTime.parse(value.toString()).toLocal();

      String two(int n) => n.toString().padLeft(2, '0');

      return '${date.year}-'
          '${two(date.month)}-'
          '${two(date.day)} '
          '${two(date.hour)}:'
          '${two(date.minute)}';
    } catch (_) {
      return value.toString();
    }
  }

  // =========================================================
  // INPUT DECORATION
  // =========================================================

  InputDecoration inputDecoration({
    required String label,
    required IconData icon,
  }) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon),
      filled: true,
      fillColor: const Color(0xfff6f8fc),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide(color: Colors.indigo.shade400, width: 1.3),
      ),
    );
  }

  // =========================================================
  // MESSAGE
  // =========================================================

  void showMessage(String message, {bool isError = false}) {
    if (!mounted) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      final messenger = ScaffoldMessenger.maybeOf(context);

      if (messenger == null) return;

      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: isError
                ? Colors.red.shade700
                : Colors.green.shade700,
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.all(16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
    });
  }

  // =========================================================
  // INFO BADGE
  // =========================================================

  Widget infoBadge({
    required IconData icon,
    required String text,
    required MaterialColor color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: color.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.shade100),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color.shade700),
          const SizedBox(width: 4),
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
  // DETAIL ROW
  // =========================================================

  Widget detailRow({
    required IconData icon,
    required String label,
    required String value,
    required MaterialColor color,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 15, color: color.shade700),
        const SizedBox(width: 7),
        SizedBox(
          width: 75,
          child: Text(
            label,
            style: TextStyle(
              color: color.shade700,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const Text(
          ': ',
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
        ),
        Expanded(
          child: Text(
            value,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.grey.shade800,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  // =========================================================
  // TRANSACTION CARD
  // =========================================================

  Widget transactionCard(Map<String, dynamic> transaction, int index) {
    final item = transaction['items'] is Map
        ? Map<String, dynamic>.from(transaction['items'])
        : null;

    final itemName = item?['name']?.toString() ?? 'Unknown Item';

    final imc = item?['imc']?.toString().trim() ?? '-';

    final unit = item?['unit']?.toString().trim() ?? '';

    final workerName =
        transaction['issuer_name']?.toString().trim() ?? 'Unknown Worker';

    final qty = formatNumber(transaction['qty']);

    final voucher = transaction['voucher_no']?.toString().trim() ?? '';

    final note = transaction['note']?.toString().trim() ?? '';

    final issueDate = formatDate(transaction['transaction_date']);

    final jobNo = widget.job['job_no']?.toString() ?? '-';

    final jobTitle = widget.job['job_title']?.toString() ?? '-';

    final customerName = widget.job['customer_name']?.toString() ?? '-';

    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.orange.shade500, Colors.red.shade400],
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.outbox_outlined,
                  color: Colors.white,
                  size: 25,
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      itemName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'IMC: $imc',
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 10),

              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.orange.shade500, Colors.red.shade400],
                  ),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text(
                      'ISSUED',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '-$qty',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      unit,
                      style: const TextStyle(color: Colors.white, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // JOB INFO
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.indigo.shade50,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: Colors.indigo.shade100),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.work_outline,
                      size: 16,
                      color: Colors.indigo.shade700,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Job Information',
                      style: TextStyle(
                        color: Colors.indigo.shade800,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 8),

                detailRow(
                  icon: Icons.confirmation_number_outlined,
                  label: 'Job No.',
                  value: jobNo,
                  color: Colors.indigo,
                ),

                const SizedBox(height: 5),

                detailRow(
                  icon: Icons.title_outlined,
                  label: 'Job Title',
                  value: jobTitle,
                  color: Colors.indigo,
                ),

                const SizedBox(height: 5),

                detailRow(
                  icon: Icons.person_outline,
                  label: 'In-charge',
                  value: customerName,
                  color: Colors.indigo,
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              infoBadge(
                icon: Icons.person_outline,
                text: workerName,
                color: Colors.indigo,
              ),

              if (voucher.isNotEmpty)
                infoBadge(
                  icon: Icons.receipt_long_outlined,
                  text: 'Voucher: $voucher',
                  color: Colors.blue,
                ),

              infoBadge(
                icon: Icons.access_time,
                text: issueDate,
                color: Colors.green,
              ),
            ],
          ),

          if (note.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.amber.shade200),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.notes_outlined,
                    size: 18,
                    color: Colors.amber.shade800,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Issue Note',
                          style: TextStyle(
                            color: Colors.amber.shade900,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          note,
                          style: TextStyle(
                            color: Colors.grey.shade800,
                            fontSize: 12,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // =========================================================
  // JOB SUMMARY
  // =========================================================

  Widget jobSummary() {
    final jobNo = widget.job['job_no']?.toString() ?? '-';

    final customer = widget.job['customer_name']?.toString() ?? '-';

    final title = widget.job['job_title']?.toString() ?? '-';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Color(0Xff00A6C7),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.indigo.withOpacity(0.20),
            blurRadius: 15,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.work_outline, color: Colors.white, size: 28),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  jobNo,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 13),

          Text(
            title,
            style: TextStyle(
              color: Colors.white.withOpacity(0.95),
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 8),

          Row(
            children: [
              const Icon(Icons.person_outline, color: Colors.white70, size: 16),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  customer,
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // =========================================================
  // BUILD
  // =========================================================

  @override
  Widget build(BuildContext context) {
    final jobNo = widget.job['job_no']?.toString() ?? '-';

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,

      appBar: AppBar(
        automaticallyImplyLeading: false,
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,

        leading: IconButton(
          tooltip: 'Back',
          onPressed: () {
            Navigator.of(context).pop();
          },
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: Color(0xff00A6C7),
          ),
        ),

        title: Text(
          jobNo,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),

        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: loading ? null : loadData,
            icon: const Icon(
              Icons.refresh_rounded,
              color: Color(0xff00A6C7),
            ),
          ),
          const SizedBox(width: 8),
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
                  jobSummary(),

                  const SizedBox(height: 18),

                  Row(
                    children: [
                      Container(
                        width: 5,
                        height: 24,
                        decoration: BoxDecoration(
                          color: Color(0Xff00A6C7),

                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      const SizedBox(width: 9),
                      const Expanded(
                        child: Text(
                          'Issued Materials',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade50,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${transactions.length} Issues',
                          style: TextStyle(
                            color: Color(0Xff00A6C7),
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  if (transactions.isEmpty)
                    Container(
                      height: 230,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.outbox_outlined,
                              size: 60,
                              color: Color(0Xff00A6C7),
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'No material has been issued for this job yet.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    for (int i = 0; i < transactions.length; i++)
                      transactionCard(transactions[i], i),
                ],
              ),
            ),

      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: issueMaterial,
        backgroundColor:Color(0Xff00A6C7),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.outbox_outlined,),
        label: const Text('Issue Material'),
      ),
    );
  }
}
