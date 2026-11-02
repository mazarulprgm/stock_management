import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:signature/signature.dart';

import '../main.dart';

class IssueItemScreen extends StatefulWidget {
  final Map<String, dynamic> item;
  final String? jobId;

  const IssueItemScreen({super.key, required this.item, this.jobId});

  @override
  State<IssueItemScreen> createState() => _IssueItemScreenState();
}

class _IssueItemScreenState extends State<IssueItemScreen> {
  // =========================================================
  // SHOP / WORKER
  // =========================================================

  List<Map<String, dynamic>> shops = [];
  List<Map<String, dynamic>> workers = [];

  // এখানে shop name রাখা হবে
  String? selectedShopId;

  // এখানে selected worker name রাখা হবে
  String? selectedWorkerId;

  // worker table-এর আসল database row ID
  String? selectedWorkerDbId;

  String selectedShopName = '';

  bool isLoading = false;
  bool isLoadingShops = false;
  bool isLoadingWorkers = false;

  // =========================================================
  // SIGNATURE / ISSUE
  // =========================================================

  final SignatureController _sigCtrl = SignatureController();

  final TextEditingController qtyCtrl = TextEditingController();
  final TextEditingController purposeCtrl = TextEditingController();

  // =========================================================
  // METAL CALCULATOR
  // =========================================================

  String selectedMetal = 'Mild Steel';
  String selectedShape = 'Plate / Sheet';

  double? singleWeight;
  double? totalWeight;

  final Map<String, double> metalDensity = {
    'Mild Steel': 7850,
    'Stainless Steel': 8000,
    'Aluminium': 2700,
    'Copper': 8960,
    'Brass': 8500,
    'Cast Iron': 7200,
  };

  final List<String> shapeList = [
    'Plate / Sheet',
    'Round Bar',
    'Square Bar',
    'Flat Bar',
    'Pipe / Tube',
  ];

  final TextEditingController lengthCtrl = TextEditingController();

  final TextEditingController widthCtrl = TextEditingController();

  final TextEditingController thicknessCtrl = TextEditingController();

  final TextEditingController diameterCtrl = TextEditingController();

  final TextEditingController outerDiameterCtrl = TextEditingController();

  final TextEditingController innerDiameterCtrl = TextEditingController();

  final TextEditingController calculatorQtyCtrl = TextEditingController(
    text: '1',
  );

  final TextEditingController sizeCtrl = TextEditingController();

  final TextEditingController calculatedWeightCtrl = TextEditingController();

  // =========================================================
  // INIT
  // =========================================================

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      fetchShops();
    });
  }

  // =========================================================
  // DISPOSE
  // =========================================================

  @override
  void dispose() {
    _sigCtrl.dispose();

    qtyCtrl.dispose();
    purposeCtrl.dispose();

    sizeCtrl.dispose();
    calculatedWeightCtrl.dispose();

    lengthCtrl.dispose();
    widthCtrl.dispose();
    thicknessCtrl.dispose();

    diameterCtrl.dispose();

    outerDiameterCtrl.dispose();
    innerDiameterCtrl.dispose();

    calculatorQtyCtrl.dispose();

    super.dispose();
  }

  // =========================================================
  // LOAD SHOPS
  //
  // Same system as WorkersScreen
  //
  // worker table:
  // shop_name
  // =========================================================

  Future<void> fetchShops() async {
    if (!mounted) return;

    setState(() {
      isLoadingShops = true;
    });

    try {
      debugPrint('Loading shops from worker table...');

      final response = await workerSupabase
          .from('worker')
          .select('shop_name')
          .not('shop_name', 'is', null)
          .order('shop_name', ascending: true);

      final rows = List<Map<String, dynamic>>.from(response);

      final Set<String> shopNames = {};

      final List<Map<String, dynamic>> uniqueShops = [];

      for (final row in rows) {
        final shopName = row['shop_name']?.toString().trim() ?? '';

        if (shopName.isEmpty) {
          continue;
        }

        final key = shopName.toLowerCase();

        if (shopNames.add(key)) {
          uniqueShops.add({'name': shopName});
        }
      }

      uniqueShops.sort(
        (a, b) => a['name'].toString().toLowerCase().compareTo(
          b['name'].toString().toLowerCase(),
        ),
      );

      if (!mounted) return;

      setState(() {
        shops = uniqueShops;
        isLoadingShops = false;
      });

      debugPrint('SHOPS: $shops');
    } catch (e, stackTrace) {
      debugPrint('SHOP ERROR: $e');

      debugPrint('$stackTrace');

      if (!mounted) return;

      setState(() {
        isLoadingShops = false;
      });

      showMessage('Shop load failed: $e', isError: true);
    }
  }

  // =========================================================
  // LOAD WORKERS BY SHOP
  //
  // Same system as WorkersScreen
  //
  // worker_name:
  // Rahim,Karim,Abdul
  //
  // will become:
  // Rahim
  // Karim
  // Abdul
  // =========================================================

  Future<void> fetchWorkersByShop(String shopName) async {
    if (!mounted) return;

    setState(() {
      isLoadingWorkers = true;
      workers = [];
      selectedWorkerId = null;
      selectedWorkerDbId = null;
    });

    try {
      debugPrint('Loading workers for shop: $shopName');

      final response = await workerSupabase
          .from('worker')
          .select('id, shop_name, worker_name, designation, phone')
          .not('worker_name', 'is', null)
          .order('worker_name', ascending: true);

      final List<Map<String, dynamic>> workerList = [];

      for (final row in response) {
        final rowShopName = row['shop_name']?.toString().trim() ?? '';

        if (rowShopName.isEmpty) {
          continue;
        }

        // ===================================================
        // SHOP MATCH
        // ===================================================

        if (rowShopName.toLowerCase() != shopName.trim().toLowerCase()) {
          continue;
        }

        final workerNameValue = row['worker_name']?.toString().trim() ?? '';

        if (workerNameValue.isEmpty) {
          continue;
        }

        // ===================================================
        // COMMA SEPARATED WORKERS
        // ===================================================

        final names = workerNameValue
            .split(',')
            .map((name) => name.trim())
            .where((name) => name.isNotEmpty)
            .toList();

        for (final name in names) {
          workerList.add({
            'id': row['id'],
            'shop_name': rowShopName,
            'worker_name': name,
            'designation': row['designation']?.toString().trim() ?? '',
            'phone': row['phone']?.toString().trim() ?? '',
          });
        }
      }

      // =====================================================
      // REMOVE DUPLICATE WORKERS
      // =====================================================

      final Map<String, Map<String, dynamic>> uniqueWorkers = {};

      for (final worker in workerList) {
        final name = worker['worker_name']?.toString().trim() ?? '';

        if (name.isEmpty) {
          continue;
        }

        final key = name.toLowerCase();

        if (!uniqueWorkers.containsKey(key)) {
          uniqueWorkers[key] = worker;
        }
      }

      final finalWorkers = uniqueWorkers.values.toList();

      // =====================================================
      // SORT ALPHABETICALLY
      // =====================================================

      finalWorkers.sort(
        (a, b) => a['worker_name'].toString().toLowerCase().compareTo(
          b['worker_name'].toString().toLowerCase(),
        ),
      );

      if (!mounted) return;

      setState(() {
        workers = finalWorkers;
        isLoadingWorkers = false;
      });

      debugPrint('Workers for $shopName:');

      debugPrint('$finalWorkers');

      debugPrint('Worker count: ${finalWorkers.length}');

      if (finalWorkers.isEmpty) {
        showMessage('No workers found for this shop.', isError: true);
      }
    } catch (e, stackTrace) {
      debugPrint('WORKER BY SHOP ERROR: $e');

      debugPrint('$stackTrace');

      if (!mounted) return;

      setState(() {
        workers = [];
        selectedWorkerId = null;
        selectedWorkerDbId = null;
        isLoadingWorkers = false;
      });

      showMessage('Worker load failed: $e', isError: true);
    }
  }

  // =========================================================
  // WORKER NAME
  // =========================================================

  String getWorkerName(Map<String, dynamic> worker) {
    final workerName = worker['worker_name']?.toString().trim() ?? '';

    if (workerName.isNotEmpty) {
      return workerName;
    }

    final name = worker['name']?.toString().trim() ?? '';

    if (name.isNotEmpty) {
      return name;
    }

    return 'Unknown Worker';
  }

  // =========================================================
  // WORKER DESIGNATION
  // =========================================================

  String getWorkerDesignation(Map<String, dynamic> worker) {
    return worker['designation']?.toString().trim() ?? '';
  }

  // =========================================================
  // MESSAGE
  // =========================================================

  void showMessage(String message, {bool isError = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 2),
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
  }

  // =========================================================
  // NUMBER FORMAT
  // =========================================================

  String formatNumber(double value) {
    if (value == 0) {
      return '0';
    }

    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }

    return value.toStringAsFixed(3);
  }

  // =========================================================
  // FORMAT SIZE
  // =========================================================

  String formatSize() {
    switch (selectedShape) {
      case 'Plate / Sheet':
        return '${lengthCtrl.text} × '
            '${widthCtrl.text} × '
            '${thicknessCtrl.text} mm';

      case 'Round Bar':
        return 'Length: ${lengthCtrl.text} mm, '
            'Diameter: ${diameterCtrl.text} mm';

      case 'Square Bar':
        return 'Length: ${lengthCtrl.text} mm, '
            'Side: ${widthCtrl.text} mm';

      case 'Flat Bar':
        return 'Length: ${lengthCtrl.text} × '
            '${widthCtrl.text} × '
            '${thicknessCtrl.text} mm';

      case 'Pipe / Tube':
        return 'Length: ${lengthCtrl.text} mm, '
            'OD: ${outerDiameterCtrl.text} mm, '
            'ID: ${innerDiameterCtrl.text} mm';

      default:
        return '';
    }
  }

  // =========================================================
  // CALCULATE METAL WEIGHT
  // =========================================================

  void calculateWeight() {
    FocusScope.of(context).unfocus();

    final density = metalDensity[selectedMetal] ?? 7850;

    final length = double.tryParse(lengthCtrl.text.trim()) ?? 0;

    final width = double.tryParse(widthCtrl.text.trim()) ?? 0;

    final thickness = double.tryParse(thicknessCtrl.text.trim()) ?? 0;

    final diameter = double.tryParse(diameterCtrl.text.trim()) ?? 0;

    final outerDiameter = double.tryParse(outerDiameterCtrl.text.trim()) ?? 0;

    final innerDiameter = double.tryParse(innerDiameterCtrl.text.trim()) ?? 0;

    final quantity = double.tryParse(calculatorQtyCtrl.text.trim()) ?? 0;

    if (length <= 0) {
      showMessage('Please enter a valid Length.', isError: true);
      return;
    }

    if (quantity <= 0) {
      showMessage('Please enter a valid Calculator Quantity.', isError: true);
      return;
    }

    double volumeMm3 = 0;

    switch (selectedShape) {
      case 'Plate / Sheet':
        if (width <= 0 || thickness <= 0) {
          showMessage('Please enter Width and Thickness.', isError: true);
          return;
        }

        volumeMm3 = length * width * thickness;

        break;

      case 'Round Bar':
        if (diameter <= 0) {
          showMessage('Please enter Diameter.', isError: true);
          return;
        }

        volumeMm3 = (math.pi * diameter * diameter / 4) * length;

        break;

      case 'Square Bar':
        if (width <= 0) {
          showMessage('Please enter Square Side / Width.', isError: true);
          return;
        }

        volumeMm3 = width * width * length;

        break;

      case 'Flat Bar':
        if (width <= 0 || thickness <= 0) {
          showMessage('Please enter Width and Thickness.', isError: true);
          return;
        }

        volumeMm3 = length * width * thickness;

        break;

      case 'Pipe / Tube':
        if (outerDiameter <= 0 || innerDiameter <= 0) {
          showMessage('Please enter Outer and Inner Diameter.', isError: true);
          return;
        }

        if (outerDiameter <= innerDiameter) {
          showMessage(
            'Outer Diameter must be greater than Inner Diameter.',
            isError: true,
          );
          return;
        }

        volumeMm3 =
            (math.pi / 4) *
            ((outerDiameter * outerDiameter) -
                (innerDiameter * innerDiameter)) *
            length;

        break;
    }

    final volumeM3 = volumeMm3 / 1000000000;

    final calculatedSingleWeight = volumeM3 * density;

    final calculatedTotalWeight = calculatedSingleWeight * quantity;

    if (!mounted) return;

    setState(() {
      singleWeight = calculatedSingleWeight;

      totalWeight = calculatedTotalWeight;
    });
  }

  // =========================================================
  // USE CALCULATED WEIGHT
  // =========================================================

  void useCalculatedWeight() {
    if (totalWeight == null || totalWeight! <= 0) {
      showMessage('Please calculate the weight first.', isError: true);
      return;
    }

    setState(() {
      qtyCtrl.text = formatNumber(totalWeight!);

      calculatedWeightCtrl.text = formatNumber(totalWeight!);

      sizeCtrl.text = formatSize();
    });

    showMessage('Calculated weight added to Issue Quantity.');
  }

  // =========================================================
  // CLEAR CALCULATOR
  // =========================================================

  void clearCalculator() {
    lengthCtrl.clear();
    widthCtrl.clear();
    thicknessCtrl.clear();

    diameterCtrl.clear();

    outerDiameterCtrl.clear();
    innerDiameterCtrl.clear();

    calculatorQtyCtrl.text = '1';

    if (!mounted) return;

    setState(() {
      singleWeight = null;
      totalWeight = null;
    });
  }

  // =========================================================
  // METAL CALCULATOR
  // =========================================================

  Widget _buildMetalCalculator() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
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
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ===================================================
          // HEADER
          // ===================================================

          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.calculate_outlined,
                  color: Colors.blue.shade700,
                ),
              ),

              const SizedBox(width: 10),

              const Expanded(
                child: Text(
                  'Metal Weight Calculator',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          // ===================================================
          // SHOP
          // ===================================================
          DropdownButtonFormField<String>(
            value: selectedShopId,
            isExpanded: true,

            decoration: _inputDecoration(
              label: 'Select Shop *',
              icon: Icons.store_outlined,
            ),

            hint: Text(isLoadingShops ? 'Loading Shops...' : 'Select Shop'),

            items: shops.map((shop) {
              final shopName = shop['name']?.toString().trim() ?? '';

              return DropdownMenuItem<String>(
                value: shopName,

                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 15,
                      backgroundColor: Colors.blue.shade50,

                      child: Icon(
                        Icons.store_outlined,
                        size: 17,
                        color: Colors.blue.shade700,
                      ),
                    ),

                    const SizedBox(width: 10),

                    Expanded(
                      child: Text(
                        shopName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),

            onChanged: isLoading || isLoadingShops
                ? null
                : (value) {
                    if (value == null) {
                      return;
                    }

                    setState(() {
                      selectedShopId = value;

                      selectedShopName = value;

                      selectedWorkerId = null;

                      selectedWorkerDbId = null;

                      workers = [];
                    });

                    fetchWorkersByShop(value);
                  },
          ),

          const SizedBox(height: 14),

          // ===================================================
          // WORKER
          // ===================================================
          DropdownButtonFormField<String>(
            value: selectedWorkerId,
            isExpanded: true,

            decoration: _inputDecoration(
              label: 'Select Worker *',
              icon: Icons.person_outline,
            ),

            hint: Text(
              selectedShopId == null
                  ? 'First Select Shop'
                  : isLoadingWorkers
                  ? 'Loading Workers...'
                  : workers.isEmpty
                  ? 'No Workers Found'
                  : 'Select Worker',
            ),

            items: workers.map((worker) {
              final workerName = getWorkerName(worker);

              final designation = getWorkerDesignation(worker);

              return DropdownMenuItem<String>(
                value: workerName,

                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 15,
                      backgroundColor: Colors.indigo.shade50,

                      child: Text(
                        workerName.isEmpty
                            ? '?'
                            : workerName.substring(0, 1).toUpperCase(),

                        style: TextStyle(
                          color: Colors.indigo.shade700,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),

                    const SizedBox(width: 10),

                    Expanded(
                      child: Text(
                        designation.isEmpty
                            ? workerName
                            : '$workerName - $designation',

                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),

            onChanged:
                selectedShopId == null ||
                    isLoading ||
                    isLoadingWorkers ||
                    workers.isEmpty
                ? null
                : (value) {
                    if (value == null) {
                      return;
                    }

                    Map<String, dynamic>? selectedWorker;

                    for (final worker in workers) {
                      final name = getWorkerName(worker);

                      if (name.toLowerCase() == value.toLowerCase()) {
                        selectedWorker = worker;
                        break;
                      }
                    }

                    setState(() {
                      selectedWorkerId = value;

                      selectedWorkerDbId = selectedWorker?['id']?.toString();
                    });

                    debugPrint('Selected Worker: $value');

                    debugPrint(
                      'Worker DB ID: '
                      '$selectedWorkerDbId',
                    );
                  },
          ),

          // ===================================================
          // SELECTED SHOP / WORKER
          // ===================================================
          if (selectedShopId != null && selectedWorkerId != null) ...[
            const SizedBox(height: 10),

            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),

              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.green.shade100),
              ),

              child: Row(
                children: [
                  Icon(
                    Icons.check_circle_outline,
                    size: 18,
                    color: Colors.green.shade700,
                  ),

                  const SizedBox(width: 7),

                  Expanded(
                    child: Text(
                      '$selectedWorkerId'
                      ' • '
                      '$selectedShopName',

                      style: TextStyle(
                        color: Colors.green.shade800,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 18),

          // ===================================================
          // METAL
          // ===================================================
          DropdownButtonFormField<String>(
            value: selectedMetal,

            decoration: _inputDecoration(
              label: 'Metal Type',
              icon: Icons.precision_manufacturing_outlined,
            ),

            items: metalDensity.keys.map((metal) {
              return DropdownMenuItem<String>(value: metal, child: Text(metal));
            }).toList(),

            onChanged: isLoading
                ? null
                : (value) {
                    if (value == null) {
                      return;
                    }

                    setState(() {
                      selectedMetal = value;

                      singleWeight = null;
                      totalWeight = null;
                    });
                  },
          ),

          const SizedBox(height: 14),

          // ===================================================
          // SHAPE
          // ===================================================
          DropdownButtonFormField<String>(
            value: selectedShape,

            decoration: _inputDecoration(
              label: 'Metal Shape',
              icon: Icons.category_outlined,
            ),

            items: shapeList.map((shape) {
              return DropdownMenuItem<String>(value: shape, child: Text(shape));
            }).toList(),

            onChanged: isLoading
                ? null
                : (value) {
                    if (value == null) {
                      return;
                    }

                    setState(() {
                      selectedShape = value;

                      singleWeight = null;
                      totalWeight = null;
                    });
                  },
          ),

          const SizedBox(height: 16),

          // ===================================================
          // DIMENSIONS
          // ===================================================
          _buildDimensionFields(),

          const SizedBox(height: 2),

          // ===================================================
          // CALCULATOR QUANTITY
          // ===================================================
          TextField(
            controller: calculatorQtyCtrl,

            enabled: !isLoading,

            keyboardType: const TextInputType.numberWithOptions(decimal: true),

            decoration: _inputDecoration(
              label: 'Calculator Quantity',
              icon: Icons.numbers_outlined,
              hint: 'Example: 4',
            ),
          ),

          const SizedBox(height: 16),

          // ===================================================
          // BUTTONS
          // ===================================================
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: isLoading ? null : calculateWeight,

                  icon: const Icon(Icons.calculate_outlined),

                  label: const Text('Calculate'),

                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue.shade600,
                    foregroundColor: Colors.white,

                    padding: const EdgeInsets.symmetric(vertical: 13),

                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                ),
              ),

              const SizedBox(width: 10),

              Expanded(
                child: OutlinedButton.icon(
                  onPressed: isLoading ? null : clearCalculator,

                  icon: const Icon(Icons.clear),

                  label: const Text('Clear'),

                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 13),

                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                ),
              ),
            ],
          ),

          // ===================================================
          // RESULT
          // ===================================================
          if (singleWeight != null && totalWeight != null) ...[
            const SizedBox(height: 16),

            Container(
              padding: const EdgeInsets.all(14),

              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: Colors.green.shade200),
              ),

              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Text(
                    '1 Piece Weight',

                    style: TextStyle(
                      color: Colors.green.shade800,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),

                  const SizedBox(height: 3),

                  Text(
                    '${formatNumber(singleWeight!)} kg',

                    style: TextStyle(
                      color: Colors.green.shade900,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 9),

                  Text(
                    'Total Weight',

                    style: TextStyle(
                      color: Colors.green.shade800,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),

                  const SizedBox(height: 3),

                  Text(
                    '${formatNumber(totalWeight!)} kg',

                    style: TextStyle(
                      color: Colors.green.shade900,
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 12),

                  SizedBox(
                    width: double.infinity,

                    child: ElevatedButton.icon(
                      onPressed: isLoading ? null : useCalculatedWeight,

                      icon: const Icon(Icons.arrow_downward),

                      label: const Text('Use This Weight'),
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
  // DIMENSION FIELDS
  // =========================================================

  Widget _buildDimensionFields() {
    switch (selectedShape) {
      case 'Plate / Sheet':
        return Column(
          children: [
            _numberField(
              label: 'Length',
              controller: lengthCtrl,
              hint: 'Example: 2500',
            ),
            _numberField(
              label: 'Width',
              controller: widthCtrl,
              hint: 'Example: 1250',
            ),
            _numberField(
              label: 'Thickness',
              controller: thicknessCtrl,
              hint: 'Example: 6',
            ),
          ],
        );

      case 'Round Bar':
        return Column(
          children: [
            _numberField(
              label: 'Length',
              controller: lengthCtrl,
              hint: 'Example: 3000',
            ),
            _numberField(
              label: 'Diameter',
              controller: diameterCtrl,
              hint: 'Example: 25',
            ),
          ],
        );

      case 'Square Bar':
        return Column(
          children: [
            _numberField(
              label: 'Length',
              controller: lengthCtrl,
              hint: 'Example: 3000',
            ),
            _numberField(
              label: 'Square Width',
              controller: widthCtrl,
              hint: 'Example: 20',
            ),
          ],
        );

      case 'Flat Bar':
        return Column(
          children: [
            _numberField(
              label: 'Length',
              controller: lengthCtrl,
              hint: 'Example: 3000',
            ),
            _numberField(
              label: 'Width',
              controller: widthCtrl,
              hint: 'Example: 50',
            ),
            _numberField(
              label: 'Thickness',
              controller: thicknessCtrl,
              hint: 'Example: 6',
            ),
          ],
        );

      case 'Pipe / Tube':
        return Column(
          children: [
            _numberField(
              label: 'Length',
              controller: lengthCtrl,
              hint: 'Example: 6000',
            ),
            _numberField(
              label: 'Outer Diameter',
              controller: outerDiameterCtrl,
              hint: 'Example: 60',
            ),
            _numberField(
              label: 'Inner Diameter',
              controller: innerDiameterCtrl,
              hint: 'Example: 54',
            ),
          ],
        );

      default:
        return const SizedBox();
    }
  }

  // =========================================================
  // NUMBER FIELD
  // =========================================================

  Widget _numberField({
    required String label,
    required TextEditingController controller,
    String? hint,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),

      child: TextField(
        controller: controller,

        enabled: !isLoading,

        keyboardType: const TextInputType.numberWithOptions(decimal: true),

        decoration: _inputDecoration(
          label: label,
          icon: Icons.straighten_outlined,
          hint: hint,
          suffix: 'mm',
        ),
      ),
    );
  }

  // =========================================================
  // INPUT DECORATION
  // =========================================================

  InputDecoration _inputDecoration({
    required String label,
    required IconData icon,
    String? hint,
    String? suffix,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      suffixText: suffix,
      prefixIcon: Icon(icon),

      filled: true,

      fillColor: const Color(0xfff8f9fc),

      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),

      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide.none,
      ),

      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide(color: Colors.grey.shade200),
      ),

      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide(color: Colors.indigo.shade500, width: 1.4),
      ),
    );
  }

  // =========================================================
  // ISSUE MATERIAL
  // =========================================================

  Future<void> issueItem() async {
    FocusScope.of(context).unfocus();

    // =======================================================
    // SHOP
    // =======================================================

    if (selectedShopId == null || selectedShopId!.isEmpty) {
      showMessage('Please select a shop first.', isError: true);
      return;
    }

    // =======================================================
    // WORKER
    // =======================================================

    if (selectedWorkerId == null || selectedWorkerId!.isEmpty) {
      showMessage('Please select a worker.', isError: true);
      return;
    }

    // =======================================================
    // WORKER DATABASE ID
    // =======================================================

    if (selectedWorkerDbId == null || selectedWorkerDbId!.isEmpty) {
      showMessage('Selected worker ID was not found.', isError: true);
      return;
    }

    // =======================================================
    // QUANTITY
    // =======================================================

    final qty = double.tryParse(qtyCtrl.text.trim());

    if (qty == null || qty <= 0) {
      showMessage('Please enter a valid issue quantity.', isError: true);
      return;
    }

    // =======================================================
    // STOCK
    // =======================================================

    final currentQty = double.tryParse(widget.item['quantity'].toString()) ?? 0;

    if (currentQty <= 0) {
      showMessage('This item has no available stock.', isError: true);
      return;
    }

    if (qty > currentQty) {
      showMessage(
        'Insufficient stock. Available: '
        '${formatNumber(currentQty)}',
        isError: true,
      );
      return;
    }

    // =======================================================
    // SIGNATURE
    // =======================================================

    if (_sigCtrl.isEmpty) {
      showMessage('Please provide a worker signature.', isError: true);
      return;
    }

    // =======================================================
    // FIND SELECTED WORKER
    // =======================================================

    Map<String, dynamic>? worker;

    for (final w in workers) {
      final name = getWorkerName(w);

      if (name.toLowerCase() == selectedWorkerId!.toLowerCase()) {
        worker = w;
        break;
      }
    }

    if (worker == null) {
      showMessage('Selected worker was not found.', isError: true);
      return;
    }

    // =======================================================
    // WORKER NAME
    // =======================================================

    final workerName = getWorkerName(worker);

    if (!mounted) return;

    setState(() {
      isLoading = true;
    });

    try {
      // =====================================================
      // SIGNATURE PNG
      // =====================================================

      final sigBytes = await _sigCtrl.toPngBytes();

      if (sigBytes == null || sigBytes.isEmpty) {
        throw Exception('Signature could not be generated.');
      }

      // =====================================================
      // FILE NAME
      // =====================================================

      final fileName = 'sig_${DateTime.now().millisecondsSinceEpoch}.png';

      // =====================================================
      // UPLOAD SIGNATURE
      // =====================================================

      await supabase.storage
          .from('signatures')
          .uploadBinary(fileName, sigBytes);

      final sigUrl = supabase.storage.from('signatures').getPublicUrl(fileName);

      debugPrint('SIGNATURE URL: $sigUrl');

      // =====================================================
      // TRANSACTION DATA
      // =====================================================

      final transactionData = <String, dynamic>{
        'item_id': widget.item['id'],

        'job_id': widget.jobId,

        'type': 'ISSUE',

        'qty': qty,

        // আসল worker database ID
        'worker_id': selectedWorkerDbId,

        // selected worker name
        'issuer_name': workerName,

        'purpose': purposeCtrl.text.trim(),

        'signature_url': sigUrl,

        'voucher_no': null,

        'note': sizeCtrl.text.trim(),
      };

      debugPrint('TRANSACTION DATA: $transactionData');

      // =====================================================
      // INSERT TRANSACTION
      // =====================================================

      await supabase.from('transactions').insert(transactionData);

      // =====================================================
      // UPDATE STOCK
      // =====================================================

      final newQty = currentQty - qty;

      await supabase
          .from('items')
          .update({'quantity': newQty})
          .eq('id', widget.item['id']);

      // =====================================================
      // SUCCESS
      // =====================================================

      if (!mounted) return;

      showMessage('Material issued successfully.');

      await Future.delayed(const Duration(milliseconds: 500));

      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e, stackTrace) {
      debugPrint('ISSUE ERROR: $e');

      debugPrint('$stackTrace');

      if (!mounted) return;

      showMessage('Issue failed: $e', isError: true);
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  // =========================================================
  // BUILD
  // =========================================================

  @override
  Widget build(BuildContext context) {
    final itemName = widget.item['name']?.toString() ?? 'Material';

    final stock = double.tryParse(widget.item['quantity'].toString()) ?? 0;

    final unit = widget.item['unit']?.toString() ?? '';

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,

      // =====================================================
      // APP BAR
      // =====================================================
      appBar: AppBar(
        elevation: 0,

        backgroundColor: const Color(0xff00A6C7),

        foregroundColor: Colors.black87,

        title: Text(
          'Issue: $itemName',

          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),

      // =====================================================
      // BODY
      // =====================================================
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),

          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),

            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,

              children: [
                // =============================================
                // ITEM INFORMATION
                // =============================================

                Container(
                  padding: const EdgeInsets.all(15),

                  decoration: BoxDecoration(
                    color: Colors.white,

                    borderRadius: BorderRadius.circular(16),

                    border: Border.all(color: Colors.grey.shade200),
                  ),

                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,

                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.indigo.shade600,
                              Colors.blue.shade500,
                            ],
                          ),

                          borderRadius: BorderRadius.circular(13),
                        ),

                        child: const Icon(
                          Icons.inventory_2_outlined,
                          color: Colors.white,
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
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),

                            const SizedBox(height: 4),

                            Text(
                              'Available Stock: '
                              '${formatNumber(stock)} $unit',

                              style: TextStyle(
                                color: Colors.green.shade700,

                                fontSize: 12,

                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // =============================================
                // SHOP → WORKER → CALCULATOR
                // =============================================
                _buildMetalCalculator(),

                const SizedBox(height: 20),

                // =============================================
                // ISSUE QUANTITY
                // =============================================
                TextField(
                  controller: qtyCtrl,

                  enabled: !isLoading,

                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),

                  decoration: _inputDecoration(
                    label: 'Issue Quantity *',

                    icon: Icons.inventory_2_outlined,

                    hint: 'Enter quantity',

                    suffix: unit.isEmpty ? null : unit,
                  ),
                ),

                const SizedBox(height: 16),

                // =============================================
                // PURPOSE
                // =============================================
                TextField(
                  controller: purposeCtrl,

                  enabled: !isLoading,

                  maxLines: 3,

                  decoration: _inputDecoration(
                    label: 'Purpose',

                    icon: Icons.description_outlined,

                    hint: 'Why is this material being issued?',
                  ),
                ),

                const SizedBox(height: 20),

                // =============================================
                // SIGNATURE
                // =============================================
                Container(
                  padding: const EdgeInsets.all(14),

                  decoration: BoxDecoration(
                    color: Colors.white,

                    borderRadius: BorderRadius.circular(16),

                    border: Border.all(color: Colors.grey.shade300),

                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.03),

                        blurRadius: 10,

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
                            width: 38,
                            height: 38,

                            decoration: BoxDecoration(
                              color: Colors.indigo.shade50,

                              borderRadius: BorderRadius.circular(10),
                            ),

                            child: Icon(
                              Icons.draw_outlined,

                              color: Colors.indigo.shade600,

                              size: 21,
                            ),
                          ),

                          const SizedBox(width: 10),

                          const Expanded(
                            child: Text(
                              'Worker Signature',

                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),

                          TextButton(
                            onPressed: isLoading
                                ? null
                                : () {
                                    _sigCtrl.clear();

                                    setState(() {});
                                  },

                            child: const Text('Clear'),
                          ),
                        ],
                      ),

                      const SizedBox(height: 12),

                      Container(
                        height: 160,

                        decoration: BoxDecoration(
                          color: const Color(0xfffafafa),

                          borderRadius: BorderRadius.circular(12),

                          border: Border.all(color: Colors.grey.shade300),
                        ),

                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),

                          child: Signature(
                            controller: _sigCtrl,

                            backgroundColor: Colors.white,
                          ),
                        ),
                      ),

                      const SizedBox(height: 8),

                      Text(
                        'Please sign inside the box above.',

                        style: TextStyle(
                          color: Colors.grey.shade600,

                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // =============================================
                // ISSUE BUTTON
                // =============================================
                SizedBox(
                  height: 52,

                  child: ElevatedButton.icon(
                    onPressed: isLoading ? null : issueItem,

                    icon: isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,

                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.output_rounded),

                    label: Text(isLoading ? 'Issuing...' : 'Issue Material'),

                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.indigo.shade600,

                      foregroundColor: Colors.white,

                      disabledBackgroundColor: Colors.grey.shade400,

                      elevation: 2,

                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),

                      textStyle: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
