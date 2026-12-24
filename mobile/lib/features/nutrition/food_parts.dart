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

/// Which meal of the day something belongs to.
class MealPicker extends StatelessWidget {
  const MealPicker({super.key, required this.selected, required this.onChanged});

  final MealCategory selected;
  final ValueChanged<MealCategory> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: AppSpacing.xs,
    runSpacing: AppSpacing.xs,
    children: [
      for (final meal in MealCategory.values)
        AppChip(label: meal.label, selected: selected == meal, onTap: () => onChanged(meal)),
    ],
  );
}
