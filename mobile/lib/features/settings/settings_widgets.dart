import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/user_models.dart';

/// Changes the settings as they are now, not as they were when the page was built.
Future<void> changeSettings(WidgetRef ref, UserSettingsEntity Function(UserSettingsEntity settings) change) async {
  final repository = ref.read(settingsRepositoryProvider);
  final changed = change(await repository.getSettings());
  await repository.saveSettings(changed.copyWith(updatedAtMs: DateTime.now().toUtc().millisecondsSinceEpoch));
}

/// The first letters of a name, in a circle.
class NameAvatar extends StatelessWidget {
  const NameAvatar({super.key, required this.name, this.radius = 20});

  final String name;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final words = name.trim().split(RegExp(r'\s+')).where((word) => word.isNotEmpty).toList();
    final letters = [
      if (words.isNotEmpty) words.first,
      if (words.length > 1) words.last,
    ].map((word) => word.characters.first.toUpperCase()).join();
    return ExcludeSemantics(
      child: CircleAvatar(
        radius: radius,
        backgroundColor: scheme.primaryContainer,
        child: letters.isEmpty
            ? Icon(Icons.person_rounded, size: radius, color: scheme.onPrimaryContainer)
            : Text(
                letters,
                textScaler: TextScaler.noScaling,
                style: Theme.of(
                  context,
                ).textTheme.titleMedium!.copyWith(fontSize: radius * 0.72, color: scheme.onPrimaryContainer),
              ),
      ),
    );
  }
}

/// A setting that is on or off.
class SwitchSetting extends StatelessWidget {
  const SwitchSetting({super.key, required this.title, this.subtitle, required this.value, required this.onChanged});

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => SwitchListTile(
    title: Text(title),
    subtitle: subtitle == null ? null : Text(subtitle!),
    value: value,
    onChanged: onChanged,
  );
}

/// A setting with two to four options. They go below its name when both do not fit in a line.
class SegmentSetting<T> extends StatelessWidget {
  const SegmentSetting({
    super.key,
    required this.title,
    this.subtitle,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.optionWidth,
  });

  final String title;
  final String? subtitle;
  final List<(T value, String label)> options;
  final T selected;
  final ValueChanged<T> onChanged;

  /// Of one option, for short ones that fit beside the name. Otherwise they fill the row.
  final double? optionWidth;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final segments = AppSegments<T>(options: options, selected: selected, onChanged: onChanged, height: 40);
    final width = optionWidth == null ? null : MediaQuery.textScalerOf(context).scale(optionWidth!) * options.length;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (width == null) ...[
            Text(title, style: theme.textTheme.titleSmall),
            if (subtitle != null) ...[const SizedBox(height: 2), Text(subtitle!, style: theme.textTheme.bodySmall)],
            const SizedBox(height: AppSpacing.xs),
            segments,
          ] else ...[
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                Text(title, style: theme.textTheme.titleSmall),
                SizedBox(width: width, child: segments),
              ],
            ),
            if (subtitle != null) ...[
              const SizedBox(height: AppSpacing.xxs),
              Text(subtitle!, style: theme.textTheme.bodySmall),
            ],
          ],
        ],
      ),
    );
  }
}

/// A number on a scale. It is saved when the finger leaves it, not at every step on the way.
class SliderSetting extends StatefulWidget {
  const SliderSetting({
    super.key,
    required this.title,
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.textOf,
    required this.onChanged,
  });

  final String title;
  final int value;
  final int min;
  final int max;
  final int step;
  final String Function(int value) textOf;
  final ValueChanged<int> onChanged;

  @override
  State<SliderSetting> createState() => _SliderSettingState();
}

class _SliderSettingState extends State<SliderSetting> {
  int? _moving;

  @override
  void didUpdateWidget(SliderSetting old) {
    super.didUpdateWidget(old);
    if (widget.value != old.value) _moving = null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final value = (_moving ?? widget.value).clamp(widget.min, widget.max);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Row(
              children: [
                Expanded(child: Text(widget.title, style: theme.textTheme.titleSmall)),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  widget.textOf(value),
                  style: theme.textTheme.bodyMedium!.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Slider(
            value: value.toDouble(),
            min: widget.min.toDouble(),
            max: widget.max.toDouble(),
            divisions: (widget.max - widget.min) ~/ widget.step,
            semanticFormatterCallback: (value) => widget.textOf(value.round()),
            onChanged: (value) => setState(() => _moving = value.round()),
            onChangeEnd: (value) => widget.onChanged(value.round()),
          ),
        ],
      ),
    );
  }
}
