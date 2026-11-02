import 'package:flutter/material.dart';

class MetalWeightCalculator extends StatefulWidget {
  final ValueChanged<double>? onWeightCalculated;

  const MetalWeightCalculator({super.key, this.onWeightCalculated});

  @override
  State<MetalWeightCalculator> createState() => _MetalWeightCalculatorState();
}

class _MetalWeightCalculatorState extends State<MetalWeightCalculator> {
  // ============================================================
  // METAL DENSITY
  // kg/m³
  // ============================================================

  final Map<String, double> metalDensity = {
    'Mild Steel': 7850,
    'Stainless Steel': 8000,
    'Aluminium': 2700,
    'Copper': 8960,
    'Brass': 8500,
    'Cast Iron': 7200,
    'GI / Galvanized Steel': 7850,
    'Titanium': 4500,
    'Zinc': 7140,
    'Lead': 11340,
  };

  // ============================================================
  // SHAPES
  // ============================================================

  final List<String> shapes = const [
    'Plate / Sheet',
    'Round Bar',
    'Square Bar',
    'Flat Bar',
    'Hexagonal Bar',
    'Angle',
    'Channel',
    'I Beam',
    'H Beam',
    'Pipe',
    'Round Tube',
    'Square Tube',
    'Rectangular Tube',
    'Round Rod',
    'Wire',
  ];

  // ============================================================
  // UNITS
  // ============================================================

  final List<String> units = const ['mm', 'cm', 'meter', 'inch', 'ft'];

  // ============================================================
  // WASTE
  // ============================================================

  final List<double> wastePercentages = const [
    0,
    5,
    10,
    15,
    20,
    25,
    30,
    35,
    40,
    45,
    50,
    55,
    60,
    65,
    70,
    75,
    80,
    85,
    90,
    95,
    100,
  ];

  String selectedMetal = 'Mild Steel';
  String selectedShape = 'Round Bar';

  double selectedWaste = 0;

  // ============================================================
  // SEPARATE UNIT FOR EACH DIMENSION
  // ============================================================

  String lengthUnit = 'mm';
  String widthUnit = 'mm';
  String thicknessUnit = 'mm';
  String diameterUnit = 'mm';
  String innerDiameterUnit = 'mm';
  String quantityUnit = 'pcs';

  // ============================================================
  // CONTROLLERS
  // ============================================================

  final lengthController = TextEditingController();
  final widthController = TextEditingController();
  final thicknessController = TextEditingController();
  final diameterController = TextEditingController();
  final innerDiameterController = TextEditingController();
  final quantityController = TextEditingController();

  // ============================================================
  // RESULT
  // ============================================================

  double netWeight = 0;
  double wasteWeight = 0;
  double totalWeight = 0;

  // ============================================================
  // DISPOSE
  // ============================================================

  @override
  void dispose() {
    lengthController.dispose();
    widthController.dispose();
    thicknessController.dispose();
    diameterController.dispose();
    innerDiameterController.dispose();
    quantityController.dispose();

    super.dispose();
  }

  // ============================================================
  // UNIT TO MM
  // ============================================================

  double convertToMm(double value, String unit) {
    switch (unit) {
      case 'mm':
        return value;

      case 'cm':
        return value * 10;

      case 'meter':
        return value * 1000;

      case 'inch':
        return value * 25.4;

      case 'ft':
        return value * 304.8;

      default:
        return value;
    }
  }

  // ============================================================
  // NUMBER
  // ============================================================

  double getNumber(TextEditingController controller) {
    return double.tryParse(controller.text.trim()) ?? 0;
  }

  // ============================================================
  // CALCULATE
  // ============================================================

  void calculate() {
    final density = metalDensity[selectedMetal] ?? 7850;

    final length = convertToMm(getNumber(lengthController), lengthUnit);

    final width = convertToMm(getNumber(widthController), widthUnit);

    final thickness = convertToMm(
      getNumber(thicknessController),
      thicknessUnit,
    );

    final diameter = convertToMm(getNumber(diameterController), diameterUnit);

    final innerDiameter = convertToMm(
      getNumber(innerDiameterController),
      innerDiameterUnit,
    );

    final quantity = getNumber(quantityController) > 0
        ? getNumber(quantityController)
        : 1;

    double volumeMm3 = 0;

    switch (selectedShape) {
      // ========================================================
      // PLATE / SHEET
      // ========================================================

      case 'Plate / Sheet':
        volumeMm3 = length * width * thickness * quantity;
        break;

      // ========================================================
      // ROUND BAR / ROD
      // ========================================================

      case 'Round Bar':
      case 'Round Rod':
      case 'Wire':
        volumeMm3 =
            3.14159265359 * (diameter / 2) * (diameter / 2) * length * quantity;
        break;

      // ========================================================
      // SQUARE BAR
      // ========================================================

      case 'Square Bar':
        volumeMm3 = width * width * length * quantity;
        break;

      // ========================================================
      // FLAT BAR
      // ========================================================

      case 'Flat Bar':
        volumeMm3 = length * width * thickness * quantity;
        break;

      // ========================================================
      // HEXAGONAL BAR
      // ========================================================

      case 'Hexagonal Bar':
        volumeMm3 =
            2.598076211 * (diameter / 2) * (diameter / 2) * length * quantity;
        break;

      // ========================================================
      // PIPE / ROUND TUBE
      // ========================================================

      case 'Pipe':
      case 'Round Tube':
        if (diameter > innerDiameter && innerDiameter >= 0) {
          volumeMm3 =
              3.14159265359 *
              ((diameter * diameter) - (innerDiameter * innerDiameter)) /
              4 *
              length *
              quantity;
        }
        break;

      // ========================================================
      // SQUARE TUBE
      // ========================================================

      case 'Square Tube':
        final outer = width;
        final wall = thickness;

        final inner = outer - (2 * wall);

        if (inner > 0) {
          volumeMm3 = (outer * outer - inner * inner) * length * quantity;
        }
        break;

      // ========================================================
      // RECTANGULAR TUBE
      // ========================================================

      case 'Rectangular Tube':
        final outerWidth = width;

        final outerHeight = thickness;

        final wallThickness = diameter;

        final innerWidth = outerWidth - (2 * wallThickness);

        final innerHeight = outerHeight - (2 * wallThickness);

        if (innerWidth > 0 && innerHeight > 0) {
          volumeMm3 =
              (outerWidth * outerHeight - innerWidth * innerHeight) *
              length *
              quantity;
        }
        break;

      // ========================================================
      // ANGLE
      // ========================================================

      case 'Angle':
        final leg = width;
        final angleThickness = thickness;

        volumeMm3 =
            ((leg * angleThickness) +
                ((leg - angleThickness) * angleThickness)) *
            length *
            quantity;
        break;

      // ========================================================
      // CHANNEL
      // ========================================================

      case 'Channel':
        final channelWidth = width;
        final channelThickness = thickness;

        volumeMm3 =
            ((channelWidth * channelThickness) +
                (2 * channelWidth * channelThickness)) *
            length *
            quantity;
        break;

      // ========================================================
      // I / H BEAM
      // ========================================================

      case 'I Beam':
      case 'H Beam':
        final beamWidth = width;
        final beamThickness = thickness;

        volumeMm3 =
            ((beamWidth * beamThickness) + (2 * beamWidth * beamThickness)) *
            length *
            quantity;
        break;

      default:
        volumeMm3 = 0;
    }

    // mm³ -> m³
    final volumeM3 = volumeMm3 / 1000000000;

    // Net weight
    final calculatedNetWeight = volumeM3 * density;

    // Waste
    final calculatedWasteWeight = calculatedNetWeight * (selectedWaste / 100);

    // Total
    final calculatedTotalWeight = calculatedNetWeight + calculatedWasteWeight;

    setState(() {
      netWeight = calculatedNetWeight;

      wasteWeight = calculatedWasteWeight;

      totalWeight = calculatedTotalWeight;
    });
  }

  // ============================================================
  // RESET
  // ============================================================

  void resetCalculator() {
    lengthController.clear();
    widthController.clear();
    thicknessController.clear();
    diameterController.clear();
    innerDiameterController.clear();
    quantityController.clear();

    setState(() {
      selectedMetal = 'Mild Steel';
      selectedShape = 'Round Bar';

      lengthUnit = 'mm';
      widthUnit = 'mm';
      thicknessUnit = 'mm';
      diameterUnit = 'mm';
      innerDiameterUnit = 'mm';

      selectedWaste = 0;

      netWeight = 0;
      wasteWeight = 0;
      totalWeight = 0;
    });

    widget.onWeightCalculated?.call(0);
  }

  // ============================================================
  // INPUT FIELD
  // ============================================================

  Widget inputField({
    required String label,
    required TextEditingController controller,
    required IconData icon,
    VoidCallback? onChanged,
  }) {
    return TextField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onChanged: (_) {
        calculate();
        onChanged?.call();
      },
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade200),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade200),
        ),
      ),
    );
  }

  // ============================================================
  // DIMENSION FIELD WITH UNIT
  // ============================================================

  Widget dimensionField({
    required String label,
    required TextEditingController controller,
    required String unit,
    required ValueChanged<String?> onUnitChanged,
    required IconData icon,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: inputField(label: label, controller: controller, icon: icon),
        ),

        const SizedBox(width: 8),

        SizedBox(
          width: 105,
          child: DropdownButtonFormField<String>(
            value: unit,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: 'Unit',
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 16,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.grey.shade200),
              ),
            ),
            items: units
                .map(
                  (item) => DropdownMenuItem<String>(
                    value: item,
                    child: Text(item, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
            onChanged: (value) {
              onUnitChanged(value);
              calculate();
            },
          ),
        ),
      ],
    );
  }

  // ============================================================
  // GENERIC DROPDOWN
  // ============================================================

  Widget dropdown<T>({
    required String label,
    required T value,
    required List<T> values,
    required ValueChanged<T?> onChanged,
    required IconData icon,
  }) {
    // IMPORTANT:
    // Remove duplicate values.
    final uniqueValues = values.toSet().toList();

    T? safeValue;

    final matching = uniqueValues.where((element) => element == value).length;

    if (matching == 1) {
      safeValue = value;
    } else if (uniqueValues.isNotEmpty) {
      safeValue = uniqueValues.first;
    }

    return DropdownButtonFormField<T>(
      value: safeValue,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade200),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade200),
        ),
      ),
      items: uniqueValues
          .map(
            (item) => DropdownMenuItem<T>(
              value: item,
              child: Text(item.toString(), overflow: TextOverflow.ellipsis),
            ),
          )
          .toList(),
      onChanged: onChanged,
    );
  }

  // ============================================================
  // DIMENSIONS
  // ============================================================

  Widget dimensionSection() {
    final shape = selectedShape;

    final isRound =
        shape == 'Round Bar' || shape == 'Round Rod' || shape == 'Wire';

    final isPipe = shape == 'Pipe' || shape == 'Round Tube';

    final isSquareBar = shape == 'Square Bar';

    final isFlat = shape == 'Flat Bar';

    final isPlate = shape == 'Plate / Sheet';

    final isHex = shape == 'Hexagonal Bar';

    final isSquareTube = shape == 'Square Tube';

    final isRectangularTube = shape == 'Rectangular Tube';

    final isAngle = shape == 'Angle';

    final isChannel = shape == 'Channel';

    final isBeam = shape == 'I Beam' || shape == 'H Beam';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 15),

        Row(
          children: [
            Icon(Icons.straighten, color: Colors.orange.shade700, size: 20),
            const SizedBox(width: 7),
            const Text(
              'Dimensions',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
          ],
        ),

        const SizedBox(height: 10),

        // ======================================================
        // ROUND BAR
        // ======================================================
        if (isRound)
          dimensionField(
            label: 'Diameter',
            controller: diameterController,
            unit: diameterUnit,
            icon: Icons.circle_outlined,
            onUnitChanged: (value) {
              if (value == null) return;

              setState(() {
                diameterUnit = value;
              });
            },
          ),

        // ======================================================
        // PIPE
        // ======================================================
        if (isPipe) ...[
          dimensionField(
            label: 'Outer Diameter',
            controller: diameterController,
            unit: diameterUnit,
            icon: Icons.circle_outlined,
            onUnitChanged: (value) {
              if (value == null) return;

              setState(() {
                diameterUnit = value;
              });
            },
          ),

          const SizedBox(height: 10),

          dimensionField(
            label: 'Inner Diameter',
            controller: innerDiameterController,
            unit: innerDiameterUnit,
            icon: Icons.circle_outlined,
            onUnitChanged: (value) {
              if (value == null) return;

              setState(() {
                innerDiameterUnit = value;
              });
            },
          ),

          const SizedBox(height: 10),

          dimensionField(
            label: 'Length',
            controller: lengthController,
            unit: lengthUnit,
            icon: Icons.straighten,
            onUnitChanged: (value) {
              if (value == null) return;

              setState(() {
                lengthUnit = value;
              });
            },
          ),
        ],

        // ======================================================
        // SQUARE BAR
        // ======================================================
        if (isSquareBar) ...[
          dimensionField(
            label: 'Side',
            controller: widthController,
            unit: widthUnit,
            icon: Icons.crop_square,
            onUnitChanged: (value) {
              if (value == null) return;

              setState(() {
                widthUnit = value;
              });
            },
          ),

          const SizedBox(height: 10),

          dimensionField(
            label: 'Length',
            controller: lengthController,
            unit: lengthUnit,
            icon: Icons.straighten,
            onUnitChanged: (value) {
              if (value == null) return;

              setState(() {
                lengthUnit = value;
              });
            },
          ),
        ],

        // ======================================================
        // PLATE / FLAT BAR
        // ======================================================
        if (isPlate || isFlat) ...[
          dimensionField(
            label: 'Width',
            controller: widthController,
            unit: widthUnit,
            icon: Icons.width_normal,
            onUnitChanged: (value) {
              if (value == null) return;

              setState(() {
                widthUnit = value;
              });
            },
          ),

          const SizedBox(height: 10),

          dimensionField(
            label: 'Thickness',
            controller: thicknessController,
            unit: thicknessUnit,
            icon: Icons.height,
            onUnitChanged: (value) {
              if (value == null) return;

              setState(() {
                thicknessUnit = value;
              });
            },
          ),

          const SizedBox(height: 10),

          dimensionField(
            label: 'Length',
            controller: lengthController,
            unit: lengthUnit,
            icon: Icons.straighten,
            onUnitChanged: (value) {
              if (value == null) return;

              setState(() {
                lengthUnit = value;
              });
            },
          ),
        ],

        // ======================================================
        // HEX BAR
        // ======================================================
        if (isHex) ...[
          dimensionField(
            label: 'Across Flats / Diameter',
            controller: diameterController,
            unit: diameterUnit,
            icon: Icons.hexagon_outlined,
            onUnitChanged: (value) {
              if (value == null) return;

              setState(() {
                diameterUnit = value;
              });
            },
          ),

          const SizedBox(height: 10),

          dimensionField(
            label: 'Length',
            controller: lengthController,
            unit: lengthUnit,
            icon: Icons.straighten,
            onUnitChanged: (value) {
              if (value == null) return;

              setState(() {
                lengthUnit = value;
              });
            },
          ),
        ],

        // ======================================================
        // SQUARE TUBE
        // ======================================================
        if (isSquareTube) ...[
          dimensionField(
            label: 'Outer Width',
            controller: widthController,
            unit: widthUnit,
            icon: Icons.crop_square,
            onUnitChanged: (value) {
              if (value == null) return;

              setState(() {
                widthUnit = value;
              });
            },
          ),

          const SizedBox(height: 10),

          dimensionField(
            label: 'Wall Thickness',
            controller: thicknessController,
            unit: thicknessUnit,
            icon: Icons.height,
            onUnitChanged: (value) {
              if (value == null) return;

              setState(() {
                thicknessUnit = value;
              });
            },
          ),

          const SizedBox(height: 10),

          dimensionField(
            label: 'Length',
            controller: lengthController,
            unit: lengthUnit,
            icon: Icons.straighten,
            onUnitChanged: (value) {
              if (value == null) return;

              setState(() {
                lengthUnit = value;
              });
            },
          ),
        ],

        // ======================================================
        // RECTANGULAR TUBE
        // ======================================================
        if (isRectangularTube) ...[
          dimensionField(
            label: 'Outer Width',
            controller: widthController,
            unit: widthUnit,
            icon: Icons.width_normal,
            onUnitChanged: (value) {
              if (value == null) return;

              setState(() {
                widthUnit = value;
              });
            },
          ),

          const SizedBox(height: 10),

          dimensionField(
            label: 'Outer Height',
            controller: thicknessController,
            unit: thicknessUnit,
            icon: Icons.height,
            onUnitChanged: (value) {
              if (value == null) return;

              setState(() {
                thicknessUnit = value;
              });
            },
          ),

          const SizedBox(height: 10),

          dimensionField(
            label: 'Wall Thickness',
            controller: diameterController,
            unit: diameterUnit,
            icon: Icons.border_outer,
            onUnitChanged: (value) {
              if (value == null) return;

              setState(() {
                diameterUnit = value;
              });
            },
          ),

          const SizedBox(height: 10),

          dimensionField(
            label: 'Length',
            controller: lengthController,
            unit: lengthUnit,
            icon: Icons.straighten,
            onUnitChanged: (value) {
              if (value == null) return;

              setState(() {
                lengthUnit = value;
              });
            },
          ),
        ],

        // ======================================================
        // ANGLE / CHANNEL / I BEAM / H BEAM
        // ======================================================
        if (isAngle || isChannel || isBeam) ...[
          dimensionField(
            label: 'Width / Flange',
            controller: widthController,
            unit: widthUnit,
            icon: Icons.width_normal,
            onUnitChanged: (value) {
              if (value == null) return;

              setState(() {
                widthUnit = value;
              });
            },
          ),

          const SizedBox(height: 10),

          dimensionField(
            label: 'Thickness',
            controller: thicknessController,
            unit: thicknessUnit,
            icon: Icons.height,
            onUnitChanged: (value) {
              if (value == null) return;

              setState(() {
                thicknessUnit = value;
              });
            },
          ),

          const SizedBox(height: 10),

          dimensionField(
            label: 'Length',
            controller: lengthController,
            unit: lengthUnit,
            icon: Icons.straighten,
            onUnitChanged: (value) {
              if (value == null) return;

              setState(() {
                lengthUnit = value;
              });
            },
          ),
        ],

        // ======================================================
        // WASTE
        // ======================================================
        const SizedBox(height: 15),

        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: Colors.amber.shade50,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.amber.shade200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.recycling_outlined,
                    color: Colors.orange.shade800,
                    size: 20,
                  ),
                  const SizedBox(width: 7),
                  const Expanded(
                    child: Text(
                      'Waste Material',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 9),

              DropdownButtonFormField<double>(
                value: selectedWaste,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Waste Percentage',
                  prefixIcon: Icon(
                    Icons.percent,
                    color: Colors.orange.shade700,
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.orange.shade100),
                  ),
                ),
                items: wastePercentages.map((percentage) {
                  return DropdownMenuItem<double>(
                    value: percentage,
                    child: Text(
                      percentage == 0
                          ? 'No Waste'
                          : '${percentage.toInt()}% Waste',
                    ),
                  );
                }).toList(),
                onChanged: (value) {
                  if (value == null) {
                    return;
                  }

                  setState(() {
                    selectedWaste = value;
                  });

                  calculate();
                },
              ),

              if (selectedWaste > 0) ...[
                const SizedBox(height: 10),

                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.add_circle_outline,
                        size: 18,
                        color: Colors.orange,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          '${selectedWaste.toInt()}% waste = '
                          '${wasteWeight.toStringAsFixed(3)} kg',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // ============================================================
  // RESULT CARD
  // ============================================================

  Widget resultCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.green.shade600, Colors.teal.shade600],
        ),
        borderRadius: BorderRadius.circular(17),
        boxShadow: [
          BoxShadow(
            color: Colors.green.withOpacity(0.18),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          const Row(
            children: [
              Icon(Icons.calculate_outlined, color: Colors.white),
              SizedBox(width: 8),
              Text(
                'Calculated Weight',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),

          const SizedBox(height: 13),

          Row(
            children: [
              Expanded(child: resultValue('Net Weight', netWeight)),
              Container(width: 1, height: 45, color: Colors.white24),
              Expanded(child: resultValue('Waste', wasteWeight)),
            ],
          ),

          const SizedBox(height: 12),

          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                const Text(
                  'TOTAL WEIGHT',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${totalWeight.toStringAsFixed(3)} kg',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 25,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: resetCalculator,
                  icon: const Icon(
                    Icons.refresh,
                    color: Colors.white,
                    size: 18,
                  ),
                  label: const Text(
                    'Reset',
                    style: TextStyle(color: Colors.white),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Colors.white54),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),

              const SizedBox(width: 8),

              Expanded(
                child: ElevatedButton.icon(
                  onPressed: totalWeight > 0
                      ? () {
                          widget.onWeightCalculated?.call(totalWeight);
                        }
                      : null,
                  icon: const Icon(Icons.check_circle_outline, size: 18),
                  label: const Text('Use This Weight'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.green.shade700,
                    disabledBackgroundColor: Colors.white38,
                    disabledForegroundColor: Colors.white70,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ============================================================
  // RESULT VALUE
  // ============================================================

  Widget resultValue(String title, double value) {
    return Column(
      children: [
        Text(
          title,
          style: const TextStyle(color: Colors.white70, fontSize: 11),
        ),
        const SizedBox(height: 3),
        Text(
          '${value.toStringAsFixed(3)} kg',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.orange.shade100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ======================================================
          // HEADER
          // ======================================================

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
                  'Universal Metal Weight Calculator',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // ======================================================
          // METAL
          // ======================================================
          dropdown<String>(
            label: 'Metal Type',
            value: selectedMetal,
            values: metalDensity.keys.toList(),
            icon: Icons.layers_outlined,
            onChanged: (value) {
              if (value == null) {
                return;
              }

              setState(() {
                selectedMetal = value;
              });

              calculate();
            },
          ),

          const SizedBox(height: 10),

          // ======================================================
          // SHAPE
          // ======================================================
          dropdown<String>(
            label: 'Material Shape',
            value: selectedShape,
            values: shapes,
            icon: Icons.category_outlined,
            onChanged: (value) {
              if (value == null) {
                return;
              }

              setState(() {
                selectedShape = value;

                lengthController.clear();
                widthController.clear();
                thicknessController.clear();
                diameterController.clear();
                innerDiameterController.clear();
              });

              calculate();
            },
          ),

          // ======================================================
          // DIMENSIONS
          // ======================================================
          dimensionSection(),

          const SizedBox(height: 14),

          // ======================================================
          // RESULT
          // ======================================================
          resultCard(),
        ],
      ),
    );
  }
}
