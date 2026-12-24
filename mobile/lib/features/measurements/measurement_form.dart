import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/decimal_input.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/measurement_models.dart';
import 'package:ironlog/features/auth/auth_widgets.dart';
import 'package:ironlog/features/measurements/body_metric.dart';

/// Logs measurements, or changes [entry].
Future<void> showMeasurementForm(BuildContext context, {required BodyUnits units, BodyMeasurementEntity? entry}) =>
    AppBottomSheet.show<void>(
      context: context,
      title: entry == null ? 'Log Measurements' : 'Edit Measurements',
      builder: (_) => _MeasurementForm(units: units, entry: entry),
    );

class _MeasurementForm extends ConsumerStatefulWidget {
  const _MeasurementForm({required this.units, this.entry});

  final BodyUnits units;
  final BodyMeasurementEntity? entry;

  @override
  ConsumerState<_MeasurementForm> createState() => _MeasurementFormState();
}

class _MeasurementFormState extends ConsumerState<_MeasurementForm> {
  static const _groups = [
    (null, [BodyMetric.weight, BodyMetric.bodyFat]),
    (
      'Torso',
      [
        BodyMetric.chest,
        BodyMetric.waist,
        BodyMetric.shoulders,
        BodyMetric.abdomen,
        BodyMetric.hips,
        BodyMetric.neck,
      ],
    ),
    (
      'Arms',
      [BodyMetric.leftBiceps, BodyMetric.rightBiceps, BodyMetric.leftForearm, BodyMetric.rightForearm],
    ),
    ('Legs', [BodyMetric.leftThigh, BodyMetric.rightThigh, BodyMetric.leftCalf, BodyMetric.rightCalf]),
  ];

  final _form = GlobalKey<FormState>();
  late final _fields = {for (final metric in BodyMetric.values) metric: TextEditingController(text: _textOf(metric))};
  late final _notes = TextEditingController(text: widget.entry?.notes ?? '');
  late DateTime _date = widget.entry?.measuredLocal ?? DateTime.now();
  String? _error;
  bool _isSaving = false;

  String _textOf(BodyMetric metric) => switch (widget.entry) {
    final entry? => switch (metric.of(entry)) {
      final value? => widget.units.numberOf(metric, value),
      null => '',
    },
    null => '',
  };

  /// What is written, or what was saved if nobody changed it: showing a weight in pounds must not
  /// change it.
  int? _valueOf(BodyMetric metric) {
    final text = _fields[metric]!.text;
    if (widget.entry case final entry? when text == _textOf(metric)) return metric.of(entry);
    final number = parseDecimalInput(text);
    return number == null || number <= 0 ? null : widget.units.toSaved(metric, number);
  }

  @override
  void dispose() {
    for (final field in _fields.values) {
      field.dispose();
    }
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked == null || !mounted) return;
    // The time of day stays, so that two entries of a day keep their order.
    setState(() => _date = DateTime(picked.year, picked.month, picked.day, _date.hour, _date.minute));
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _isSaving = true;
      _error = null;
    });
    final entry = widget.entry;
    final now = DateTime.now();
    try {
      await ref
          .read(measurementRepositoryProvider)
          .saveMeasurement(
            BodyMeasurementEntity(
              id: entry?.id ?? '',
              measuredAtMs: (_date.isAfter(now) ? now : _date).toUtc().millisecondsSinceEpoch,
              bodyWeightGrams: _valueOf(BodyMetric.weight),
              bodyFatBasisPoints: _valueOf(BodyMetric.bodyFat),
              neckMm: _valueOf(BodyMetric.neck),
              shouldersMm: _valueOf(BodyMetric.shoulders),
              chestMm: _valueOf(BodyMetric.chest),
              leftBicepsMm: _valueOf(BodyMetric.leftBiceps),
              rightBicepsMm: _valueOf(BodyMetric.rightBiceps),
              leftForearmMm: _valueOf(BodyMetric.leftForearm),
              rightForearmMm: _valueOf(BodyMetric.rightForearm),
              waistMm: _valueOf(BodyMetric.waist),
              abdomenMm: _valueOf(BodyMetric.abdomen),
              hipsMm: _valueOf(BodyMetric.hips),
              leftThighMm: _valueOf(BodyMetric.leftThigh),
              rightThighMm: _valueOf(BodyMetric.rightThigh),
              leftCalfMm: _valueOf(BodyMetric.leftCalf),
              rightCalfMm: _valueOf(BodyMetric.rightCalf),
              notes: _notes.text.trim(),
              createdAtMs: entry?.createdAtMs ?? 0,
              updatedAtMs: 0,
            ),
          );
      if (mounted) Navigator.of(context).pop();
    } on AppFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'This could not be saved.');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Widget _field(BodyMetric metric) => AppTextField(
    controller: _fields[metric],
    label: '${metric.label} (${widget.units.unitOf(metric)})',
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    textInputAction: TextInputAction.next,
    validator: (text) {
      if (text == null || text.trim().isEmpty) return null;
      final number = parseDecimalInput(text);
      if (number == null || number <= 0) return 'Not a number';
      return metric == BodyMetric.bodyFat && number >= 100 ? 'Below 100%' : null;
    },
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Form(
      key: _form,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_today_outlined, size: 20),
              title: Text(DateFormat.yMMMMd().format(_date)),
              trailing: TextButton(onPressed: _pickDate, child: const Text('Change')),
              onTap: _pickDate,
            ),
            const SizedBox(height: AppSpacing.xs),
            for (final (title, metrics) in _groups) ...[
              if (title != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(title, style: theme.textTheme.titleSmall),
                const SizedBox(height: AppSpacing.xs),
              ],
              for (var i = 0; i < metrics.length; i += 2)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _field(metrics[i])),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(child: _field(metrics[i + 1])),
                    ],
                  ),
                ),
            ],
            AppTextField(controller: _notes, label: 'Notes', maxLines: 2),
            const SizedBox(height: AppSpacing.md),
            if (_error != null) ...[
              FormNotice(_error!, kind: NoticeKind.error),
              const SizedBox(height: AppSpacing.md),
            ],
            AppButton(label: 'Save', isLoading: _isSaving, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
