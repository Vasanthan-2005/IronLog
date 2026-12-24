import 'package:flutter/material.dart';
import 'package:ironlog/core/theme/app_tokens.dart';

/// Gives each superset a number, in the order in which they come. [groupIds] holds the group of
/// each exercise, null for one that is on its own.
Map<String, int> supersetNumbers(Iterable<String?> groupIds) {
  final numbers = <String, int>{};
  for (final id in groupIds) {
    if (id != null) numbers.putIfAbsent(id, () => numbers.length);
  }
  return numbers;
}

/// Says which exercises are done in turns: they have the same number and color.
class SupersetMark extends StatelessWidget {
  const SupersetMark(this.number, {super.key});

  /// Counted from 0.
  final int number;

  static Color colorOf(int number) => AppColors.supersetColors[number % AppColors.supersetColors.length];

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: colorOf(number), shape: BoxShape.circle),
      ),
      const SizedBox(width: 6),
      Text('Superset ${number + 1}', style: Theme.of(context).textTheme.labelMedium),
    ],
  );
}
