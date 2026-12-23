import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/activity_models.dart';

/// The warm-up or the cool-down of a workout, as its own section. Read-only when
/// no callbacks are given (details and summary).
class WorkoutPhaseSection extends StatelessWidget {
  const WorkoutPhaseSection({
    super.key,
    required this.phase,
    required this.activities,
    this.onSave,
    this.onDelete,
    this.onDeleteSection,
  });

  final WorkoutPhase phase;
  final List<WorkoutPhaseActivityEntity> activities;
  final ValueChanged<WorkoutPhaseActivityEntity>? onSave;
  final ValueChanged<WorkoutPhaseActivityEntity>? onDelete;
  final VoidCallback? onDeleteSection;

  Future<void> _edit(BuildContext context, [WorkoutPhaseActivityEntity? existing]) async {
    final saved = await AppBottomSheet.show<WorkoutPhaseActivityEntity>(
      context: context,
      title: existing == null ? 'Add ${phase.label} Activity' : 'Edit ${phase.label} Activity',
      builder: (_) => _PhaseActivityForm(phase: phase, existing: existing),
    );
    if (saved != null) onSave!(saved);
  }

  Future<void> _deleteSection(BuildContext context) async {
    final confirmed = await AppDialog.confirm(
      context: context,
      title: 'Delete ${phase.label}?',
      message: activities.length == 1
          ? 'This removes its activity from this workout.'
          : 'This removes all ${activities.length} activities from this workout.',
      confirmLabel: 'Delete ${phase.label}',
      destructive: true,
    );
    if (confirmed) onDeleteSection!();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final editable = onSave != null;
    final tint = phase == WorkoutPhase.warmup ? AppColors.warning : AppColors.cyan;
    final total = activities.fold(0, (sum, a) => sum + (a.durationSeconds ?? 0));
    return AppCard(
      key: ValueKey('phase-${phase.dbValue}'),
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(phase == WorkoutPhase.warmup ? Icons.whatshot_outlined : Icons.self_improvement_rounded, color: tint),
              const SizedBox(width: AppSpacing.xs),
              Expanded(child: Text(phase.label, style: theme.textTheme.titleMedium)),
              if (total > 0) Text(UnitConverter.formatDuration(total), style: theme.textTheme.labelLarge),
              if (editable && activities.isNotEmpty)
                IconButton(
                  tooltip: 'Delete ${phase.label} section',
                  icon: const Icon(Icons.delete_sweep_outlined),
                  onPressed: () => _deleteSection(context),
                ),
            ],
          ),
          for (final a in activities)
            InkWell(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              onTap: editable ? () => _edit(context, a) : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(a.name, style: theme.textTheme.bodyLarge),
                          if (_subtitle(a) case final s when s.isNotEmpty) Text(s, style: theme.textTheme.bodySmall),
                        ],
                      ),
                    ),
                    if (editable) ...[
                      IconButton(
                        tooltip: 'Edit ${a.name}',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.edit_outlined, size: 20),
                        onPressed: () => _edit(context, a),
                      ),
                      IconButton(
                        tooltip: 'Delete ${a.name}',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.close_rounded, size: 20),
                        onPressed: () => onDelete!(a),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          if (editable)
            TextButton.icon(
              key: ValueKey('add-${phase.dbValue}'),
              onPressed: () => _edit(context),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text('Add ${phase.label} Activity'),
            ),
        ],
      ),
    );
  }

  static String _subtitle(WorkoutPhaseActivityEntity a) => [
    if ((a.durationSeconds ?? 0) > 0) UnitConverter.formatDuration(a.durationSeconds!),
    if ((a.distanceMeters ?? 0) > 0) '${a.distanceMeters} m',
    if (a.notes.isNotEmpty) a.notes,
  ].join(' · ');
}

class _PhaseActivityForm extends StatefulWidget {
  const _PhaseActivityForm({required this.phase, this.existing});

  final WorkoutPhase phase;
  final WorkoutPhaseActivityEntity? existing;

  @override
  State<_PhaseActivityForm> createState() => _PhaseActivityFormState();
}

class _PhaseActivityFormState extends State<_PhaseActivityForm> {
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _minutes = TextEditingController(text: _text(widget.existing?.durationSeconds, (s) => s ~/ 60));
  late final _seconds = TextEditingController(text: _text(widget.existing?.durationSeconds, (s) => s % 60));
  late final _distance = TextEditingController(text: _text(widget.existing?.distanceMeters, (m) => m));
  late final _notes = TextEditingController(text: widget.existing?.notes);
  String? _error;

  static String _text(int? value, int Function(int) part) {
    final v = value == null ? 0 : part(value);
    return v == 0 ? '' : '$v';
  }

  @override
  void dispose() {
    for (final c in [_name, _minutes, _seconds, _distance, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (_name.text.trim().isEmpty) {
      setState(() => _error = 'Enter a name');
      return;
    }
    int number(TextEditingController c) => int.tryParse(c.text.trim()) ?? 0;
    final duration = number(_minutes) * 60 + number(_seconds);
    final distance = number(_distance);
    Navigator.of(context).pop(
      WorkoutPhaseActivityEntity(
        id: widget.existing?.id ?? '',
        workoutId: widget.existing?.workoutId ?? '',
        phase: widget.phase,
        name: _name.text.trim(),
        durationSeconds: duration == 0 ? null : duration,
        distanceMeters: distance == 0 ? null : distance,
        notes: _notes.text.trim(),
        sortOrder: widget.existing?.sortOrder ?? 0,
      ),
    );
  }

  Widget _number(String key, TextEditingController c, String label) => Expanded(
    child: TextField(
      key: ValueKey(key),
      controller: c,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
      decoration: InputDecoration(labelText: label),
    ),
  );

  @override
  Widget build(BuildContext context) => ListView(
    shrinkWrap: true,
    padding: const EdgeInsets.all(AppSpacing.md),
    children: [
      TextField(
        key: const ValueKey('phase-activity-name'),
        controller: _name,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(labelText: 'Activity', errorText: _error),
      ),
      const SizedBox(height: AppSpacing.xs),
      SizedBox(
        height: 40,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            for (final s in widget.phase.suggestions)
              Padding(
                padding: const EdgeInsets.only(right: AppSpacing.xs),
                child: ActionChip(label: Text(s), onPressed: () => setState(() => _name.text = s)),
              ),
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.sm),
      Row(
        children: [
          _number('phase-activity-minutes', _minutes, 'Minutes'),
          const SizedBox(width: AppSpacing.xs),
          _number('phase-activity-seconds', _seconds, 'Seconds'),
          const SizedBox(width: AppSpacing.xs),
          _number('phase-activity-distance', _distance, 'Distance (m)'),
        ],
      ),
      const SizedBox(height: AppSpacing.sm),
      AppTextField(controller: _notes, label: 'Notes'),
      const SizedBox(height: AppSpacing.md),
      AppButton(label: 'Save', icon: Icons.check_rounded, onPressed: _save),
    ],
  );
}
