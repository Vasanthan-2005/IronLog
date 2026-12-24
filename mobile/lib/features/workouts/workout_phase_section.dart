import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/activity_models.dart';

/// How long the warm-up or the warm-down of a workout took. Read-only without [onChanged].
class WorkoutPhaseMinutes extends StatefulWidget {
  const WorkoutPhaseMinutes({super.key, required this.phase, required this.activities, this.onChanged});

  final WorkoutPhase phase;

  /// One entry with the time. Older workouts can hold several with names of their own.
  final List<WorkoutPhaseActivityEntity> activities;
  final ValueChanged<int>? onChanged;

  @override
  State<WorkoutPhaseMinutes> createState() => _WorkoutPhaseMinutesState();
}

class _WorkoutPhaseMinutesState extends State<WorkoutPhaseMinutes> {
  static const _step = 5;
  static const _most = 180;

  final _focus = FocusNode();
  late final _field = TextEditingController(text: _text);

  int get _minutes => WorkoutPhaseActivityEntity.minutesOf(widget.activities);
  String get _text => _minutes == 0 ? '' : '$_minutes';

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _set(int.tryParse(_field.text) ?? 0);
    });
  }

  @override
  void didUpdateWidget(WorkoutPhaseMinutes old) {
    super.didUpdateWidget(old);
    if (!_focus.hasFocus && _field.text != _text) _field.text = _text;
  }

  @override
  void dispose() {
    _focus.dispose();
    _field.dispose();
    super.dispose();
  }

  void _set(int minutes) {
    final value = minutes.clamp(0, _most);
    if (value != _minutes) widget.onChanged?.call(value);
  }

  /// To the next full five minutes.
  void _move(int by) {
    final now = int.tryParse(_field.text) ?? 0;
    final next = (by > 0 ? (now ~/ _step + 1) * _step : ((now - 1) ~/ _step) * _step).clamp(0, _most);
    _field.text = next == 0 ? '' : '$next';
    _set(next);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = widget.phase.label;
    final editable = widget.onChanged != null;
    final earlier = WorkoutPhaseActivityEntity.namesOf(widget.activities);
    return AppCard(
      key: ValueKey('phase-${widget.phase.dbValue}'),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.sm,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  widget.phase == WorkoutPhase.warmup ? Icons.whatshot_outlined : Icons.self_improvement_rounded,
                  size: 22,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: AppSpacing.sm),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(label, style: theme.textTheme.titleSmall),
                      if (earlier.isNotEmpty) Text(earlier, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
            if (!editable)
              Text('$_minutes min', style: AppTypography.metric(context, size: 16))
            else
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: '$label: less time',
                    onPressed: _minutes == 0 ? null : () => _move(-1),
                    icon: const Icon(Icons.remove_rounded),
                  ),
                  SizedBox(
                    width: MediaQuery.textScalerOf(context).scale(38) + 6,
                    child: TextField(
                      key: ValueKey('minutes-${widget.phase.dbValue}'),
                      controller: _field,
                      focusNode: _focus,
                      textAlign: TextAlign.center,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
                      style: AppTypography.metric(context, size: 18),
                      decoration: InputDecoration(
                        isDense: true,
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: UnderlineInputBorder(
                          borderSide: BorderSide(color: theme.colorScheme.primary, width: 2),
                        ),
                        contentPadding: const EdgeInsets.symmetric(vertical: 6),
                        hintText: '0',
                        semanticCounterText: '$label in minutes',
                      ),
                      onTapOutside: (_) => _focus.unfocus(),
                      onSubmitted: (_) => _focus.unfocus(),
                      // Saved while typing, so that finishing the workout at once loses nothing.
                      onChanged: (text) {
                        if ((int.tryParse(text) ?? 0) > 0) _set(int.parse(text));
                      },
                    ),
                  ),
                  Text('min', style: theme.textTheme.bodySmall),
                  IconButton(
                    tooltip: '$label: more time',
                    onPressed: _minutes >= _most ? null : () => _move(1),
                    icon: const Icon(Icons.add_rounded),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
