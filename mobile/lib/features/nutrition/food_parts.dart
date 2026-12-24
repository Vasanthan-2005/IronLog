import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';

/// "2", "1.5"
String amountText(double value) =>
    value == value.roundToDouble() ? '${value.round()}' : value.toStringAsFixed(1);

/// "Protein 10.6 g · Carbs 54 g · Fat 5.3 g"
String macroText({required double protein, required double carbs, required double fat}) =>
    'Protein ${amountText(protein)} g · Carbs ${amountText(carbs)} g · Fat ${amountText(fat)} g';

/// The same for a whole meal, in full grams: "Protein 32 g · Carbs 61 g · Fat 12 g"
String shortMacros({required double protein, required double carbs, required double fat}) =>
    'Protein ${protein.round()} g · Carbs ${carbs.round()} g · Fat ${fat.round()} g';

/// Which meal of the day something belongs to. A new one can be opened as well.
class MealPicker extends StatelessWidget {
  const MealPicker({super.key, required this.selected, required this.onChanged});

  final MealSlot selected;
  final ValueChanged<MealSlot> onChanged;

  @override
  Widget build(BuildContext context) {
    final count = math.max(MealSlot.usualCount, selected.number);
    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: [
        for (var n = 1; n <= count; n++)
          AppChip(
            label: MealSlot(n).label,
            selected: selected.number == n,
            onTap: () => onChanged(MealSlot(n)),
          ),
        AppChip(
          label: 'Add Meal',
          icon: Icons.add_rounded,
          onTap: () => onChanged(MealSlot(count + 1)),
        ),
      ],
    );
  }
}
