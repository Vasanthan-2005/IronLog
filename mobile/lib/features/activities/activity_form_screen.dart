import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/features/activities/activity_visuals.dart';

/// Logs or edits a cardio or sports activity. Which measurements are offered
/// depends on the activity; there are no sets, reps or weights here.
class ActivityFormScreen extends ConsumerStatefulWidget {
  const ActivityFormScreen({super.key, this.existing, this.initialKind = ActivityKind.cardio, this.initialDate});

  final ActivityLogEntity? existing;
  final ActivityKind initialKind;
  final DateTime? initialDate;

  @override
  ConsumerState<ActivityFormScreen> createState() => _ActivityFormScreenState();
}

class _ActivityFormScreenState extends ConsumerState<ActivityFormScreen> {
  late ActivityType _type;
  late DateTime _started;
  final _name = TextEditingController();
  final _hours = TextEditingController();
  final _minutes = TextEditingController();
  final _seconds = TextEditingController();
  final _distance = TextEditingController();
  final _calories = TextEditingController();
  final _heartRate = TextEditingController();
  final _steps = TextEditingController();
  final _notes = TextEditingController();
  bool _saving = false;
  String? _error;

  List<TextEditingController> get _controllers =>
      [_name, _hours, _minutes, _seconds, _distance, _calories, _heartRate, _steps, _notes];

  @override
  void initState() {
    super.initState();
    final a = widget.existing;
    _type = a?.type ?? ActivityType.ofKind(widget.initialKind).first;
    final now = DateTime.now();
    final day = widget.initialDate;
    _started = a?.startedLocal ??
        (day == null ? now : DateTime(day.year, day.month, day.day, now.hour, now.minute));
    if (a == null) return;
    String text(int? v) => v == null || v == 0 ? '' : '$v';
    if (a.type.isCustom || a.name != a.type.label) _name.text = a.name;
    _hours.text = text(a.durationSeconds ~/ 3600);
    _minutes.text = text(a.durationSeconds % 3600 ~/ 60);
    _seconds.text = text(a.durationSeconds % 60);
    if (a.distanceMeters != null) {
      final unit = ref.read(userSettingsProvider).asData?.value.distanceUnit;
      _distance.text = NumberFormat('0.###', 'en_US').format(a.distanceMeters! / metersPerUnit(unit));
    }
    _calories.text = text(a.caloriesKcal);
    _heartRate.text = text(a.avgHeartRateBpm);
    _steps.text = text(a.steps);
    _notes.text = a.notes;
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  int? _int(TextEditingController c) => int.tryParse(c.text.trim());

  ActivityLogEntity _draft() {
    final unit = ref.read(userSettingsProvider).asData?.value.distanceUnit;
    final distance = double.tryParse(_distance.text.trim().replaceAll(',', '.'));
    int? shown(ActivityField f, int? v) => _type.fields.contains(f) ? v : null;
    return ActivityLogEntity(
      id: widget.existing?.id ?? '',
      type: _type,
      name: _name.text,
      startedAtMs: _started.toUtc().millisecondsSinceEpoch,
      durationSeconds: (_int(_hours) ?? 0) * 3600 + (_int(_minutes) ?? 0) * 60 + (_int(_seconds) ?? 0),
      distanceMeters: shown(ActivityField.distance, distance == null ? null : (distance * metersPerUnit(unit)).round()),
      caloriesKcal: shown(ActivityField.calories, _int(_calories)),
      avgHeartRateBpm: shown(ActivityField.heartRate, _int(_heartRate)),
      steps: shown(ActivityField.steps, _int(_steps)),
      notes: _notes.text,
    );
  }

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _started,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (date == null || !mounted) return;
    setState(() => _started = DateTime(date.year, date.month, date.day, _started.hour, _started.minute));
  }

  Future<void> _pickTime() async {
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_started));
    if (time == null || !mounted) return;
    setState(() => _started = DateTime(_started.year, _started.month, _started.day, time.hour, time.minute));
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await ref.read(activityRepositoryProvider).saveActivity(_draft());
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${saved.name} saved.')));
      Navigator.of(context).pop(saved);
    } on AppFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not save the activity: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _number(String key, TextEditingController c, String label, {bool decimal = false}) => TextField(
    key: ValueKey(key),
    controller: c,
    keyboardType: TextInputType.numberWithOptions(decimal: decimal),
    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(decimal ? r'[0-9.,]' : r'[0-9]'))],
    decoration: InputDecoration(labelText: label),
    onChanged: (_) => setState(() {}),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final unit = ref.watch(userSettingsProvider).asData?.value.distanceUnit;
    final draft = _draft();
    final fields = _type.fields;
    final derived = [
      if (fields.contains(ActivityField.pace)) ('Average pace', formatPace(draft, unit)),
      if (fields.contains(ActivityField.speed)) ('Average speed', formatSpeed(draft, unit)),
    ].where((d) => d.$2 != null).toList();
    const gap = SizedBox(height: AppSpacing.md);

    return Scaffold(
      appBar: AppBar(title: Text(widget.existing == null ? 'Log Activity' : 'Edit Activity')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            SegmentedButton<ActivityKind>(
              segments: [
                for (final k in ActivityKind.values)
                  ButtonSegment(value: k, label: Text(k.label), icon: Icon(TrainingKind.of(k).icon)),
              ],
              selected: {_type.kind},
              onSelectionChanged: (s) => setState(() => _type = ActivityType.ofKind(s.first).first),
            ),
            gap,
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final t in ActivityType.ofKind(_type.kind))
                  AppChip(
                    label: t.label,
                    icon: activityIcon(t),
                    selected: t == _type,
                    accentColor: TrainingKind.of(t.kind).color,
                    onTap: () => setState(() => _type = t),
                  ),
              ],
            ),
            gap,
            TextField(
              key: const ValueKey('activity-name'),
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: _type.isCustom ? 'Activity name' : 'Name (optional)',
                hintText: _type.isCustom ? 'For example Yoga or Squash' : _type.label,
              ),
            ),
            gap,
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.event_rounded, size: 18),
                    label: Text(DateFormat.yMMMd().format(_started)),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickTime,
                    icon: const Icon(Icons.schedule_rounded, size: 18),
                    label: Text(DateFormat.jm().format(_started)),
                  ),
                ),
              ],
            ),
            gap,
            Text('Duration', style: theme.textTheme.labelLarge),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Expanded(child: _number('activity-hours', _hours, 'Hours')),
                const SizedBox(width: AppSpacing.xs),
                Expanded(child: _number('activity-minutes', _minutes, 'Minutes')),
                const SizedBox(width: AppSpacing.xs),
                Expanded(child: _number('activity-seconds', _seconds, 'Seconds')),
              ],
            ),
            if (fields.contains(ActivityField.distance)) ...[
              gap,
              _number('activity-distance', _distance, 'Distance (${distanceLabel(unit)})', decimal: true),
            ],
            for (final (label, value) in derived) ...[
              const SizedBox(height: AppSpacing.xs),
              Text('$label: $value', style: theme.textTheme.bodyMedium),
            ],
            if (fields.contains(ActivityField.steps)) ...[gap, _number('activity-steps', _steps, 'Steps')],
            if (fields.contains(ActivityField.calories)) ...[
              gap,
              _number('activity-calories', _calories, 'Calories burned (kcal)'),
            ],
            if (fields.contains(ActivityField.heartRate)) ...[
              gap,
              _number('activity-heart-rate', _heartRate, 'Average heart rate (bpm)'),
            ],
            gap,
            AppTextField(controller: _notes, label: 'Notes', maxLines: 3),
            if (_error != null) ...[
              gap,
              Text(_error!, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.error)),
            ],
            gap,
            AppButton(
              label: 'Save Activity',
              icon: Icons.check_rounded,
              isLoading: _saving,
              onPressed: _saving ? null : _save,
            ),
          ],
        ),
      ),
    );
  }
}
