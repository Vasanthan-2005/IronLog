import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/activity_analytics.dart';
import 'package:ironlog/domain/services/activity_calculator.dart';
import 'package:ironlog/domain/services/activity_validation.dart';
import 'package:ironlog/features/activities/activity_demo.dart';
import 'package:ironlog/features/activities/activity_picker_screen.dart';
import 'package:ironlog/features/activities/activity_visuals.dart';

/// Logs or edits one cardio or sports activity. It shows only what fits the
/// activity and works out what follows from the values typed (see
/// [ActivityCalculator]). There are no sets, reps or weights here.
class ActivityFormScreen extends ConsumerStatefulWidget {
  const ActivityFormScreen({super.key, required this.type, this.name = '', this.date, this.existing});

  ActivityFormScreen.edit(ActivityLogEntity activity, {super.key})
    : type = activity.type,
      name = '',
      date = null,
      existing = activity;

  final ActivityType type;

  /// The user's own name for an "Other" activity.
  final String name;

  /// The day to log for; today when null.
  final DateTime? date;
  final ActivityLogEntity? existing;

  @override
  ConsumerState<ActivityFormScreen> createState() => _ActivityFormScreenState();
}

/// The text and focus of one field.
class _Field {
  final controller = TextEditingController();
  final focus = FocusNode();

  String get text => controller.text.trim();
  int? get integer => int.tryParse(text);
  double? get number => double.tryParse(text.replaceAll(',', '.'));

  void selectAll() => controller.selection = TextSelection(baseOffset: 0, extentOffset: controller.text.length);

  void dispose() {
    controller.dispose();
    focus.dispose();
  }
}

class _ActivityFormScreenState extends ConsumerState<ActivityFormScreen> {
  static const _name = 'activity-name';
  static const _hours = 'activity-hours';
  static const _minutes = 'activity-minutes';
  static const _seconds = 'activity-seconds';
  static const _distance = 'activity-distance';
  static const _paceMinutes = 'activity-pace-minutes';
  static const _paceSeconds = 'activity-pace-seconds';
  static const _speed = 'activity-speed';
  static const _pool = 'activity-pool-length';
  static const _laps = 'activity-laps';
  static const _elevation = 'activity-elevation';
  static const _steps = 'activity-steps';
  static const _cadence = 'activity-cadence';
  static const _heartRate = 'activity-heart-rate';
  static const _maxHeartRate = 'activity-max-heart-rate';
  static const _calories = 'activity-calories';
  static const _notes = 'activity-notes';

  /// The pools most people swim in, in mm; other lengths are typed.
  static const _poolLengths = [25000, 50000, 22860];
  static const _maxWidth = 640.0;

  /// The frame of a text field adds another 4 on both sides.
  static const _fieldPadding = EdgeInsets.symmetric(horizontal: 8, vertical: AppSpacing.sm);

  final _fields = <String, _Field>{};
  final _rows = <ActivityPart, GlobalKey>{};

  /// The number fields on the screen, from top to bottom.
  final _order = <String>[];

  late ActivityType _type = widget.type;
  late final _calc = ActivityCalculator(widget.type);
  late DateTime _day;
  TimeOfDay? _start;
  LengthUnit? _chosenUnit;
  ActivityRate? _chosenRate;
  int? _poolMm;
  bool _isOtherPool = false;
  LengthUnit _poolUnit = LengthUnit.m;
  int? _elevationMm;

  /// Values the app wrote into their fields, because they were worked out or loaded.
  final _filled = <ActivityInput>{};
  ActivityInput? _editing;

  bool _showMore = false;
  bool _changed = false;
  bool _checked = false;
  bool _saving = false;
  Map<ActivityPart, String> _problems = const {};
  String? _failure;

  /// Whether labels stand beside their fields; set by the layout.
  bool _beside = true;

  DistanceUnit? get _setting => ref.read(userSettingsProvider).asData?.value.distanceUnit;
  LengthUnit get _unit => _chosenUnit ?? lengthUnitOf(_type, _setting, poolLengthMm: _poolMm);

  /// Pace or speed, whichever is shown; null when the activity has neither.
  ActivityRate? get _rate => _type.profile.rates.contains(_chosenRate) ? _chosenRate : _type.profile.rates.firstOrNull;
  LengthUnit _rateUnit(ActivityRate rate) => rateUnitOf(rate, _unit, _setting);

  _Field _field(String key) => _fields[key] ??= _Field();

  @override
  void initState() {
    super.initState();
    final a = widget.existing;
    _day = a?.day ?? DateUtils.dateOnly(widget.date ?? DateTime.now());
    _field(_name).controller.text = widget.name;
    if (a == null) return;
    if (a.hasStartTime) _start = TimeOfDay.fromDateTime(a.startedLocal);
    if (a.type.isCustom || a.name != a.type.label) _field(_name).controller.text = a.name;
    _calc.enter(ActivityInput.duration, a.durationSeconds.toDouble());
    _setPool(a.poolLengthMm);
    _calc.enter(ActivityInput.laps, a.laps?.toDouble());
    // Lengths that make up the distance were counted, not the other way round.
    final fromLaps =
        a.laps != null &&
        a.poolLengthMm != null &&
        (a.laps! * a.poolLengthMm! / 1000 - (a.distanceMeters ?? 0)).abs() <= 0.5;
    if (!fromLaps) _calc.enter(ActivityInput.distance, a.distanceMeters?.toDouble());
    _elevationMm = a.elevationGainMm;
    _fillElevation();
    for (final (key, value) in [
      (_steps, a.steps),
      (_cadence, a.cadencePerMinute),
      (_heartRate, a.avgHeartRateBpm),
      (_maxHeartRate, a.maxHeartRateBpm),
      (_calories, a.caloriesKcal),
    ]) {
      if (value != null) _field(key).controller.text = '$value';
    }
    _field(_notes).controller.text = a.notes;
    _filled.addAll(ActivityInput.values);
    _showResults();
    _showMore = _moreFilled > 0;
  }

  @override
  void dispose() {
    for (final f in _fields.values) {
      f.dispose();
    }
    super.dispose();
  }

  // Values that depend on each other.

  /// What stands in the fields of [input], in seconds, metres, metres per second or
  /// pool lengths.
  double? _read(ActivityInput input) {
    double? time(int? hours, int? minutes, int? seconds) => hours == null && minutes == null && seconds == null
        ? null
        : (hours ?? 0) * 3600.0 + (minutes ?? 0) * 60 + (seconds ?? 0);
    switch (input) {
      case ActivityInput.duration:
        return time(_field(_hours).integer, _field(_minutes).integer, _field(_seconds).integer);
      case ActivityInput.distance:
        final value = _field(_distance).number;
        return value == null ? null : value * _unit.meters;
      case ActivityInput.rate:
        final rate = _rate;
        if (rate == null) return null;
        final meters = rateMeters(rate, _rateUnit(rate));
        if (rate == ActivityRate.speed) {
          final value = _field(_speed).number;
          return value == null ? null : value * meters / 3600;
        }
        final seconds = time(null, _field(_paceMinutes).integer, _field(_paceSeconds).integer) ?? 0;
        return seconds == 0 ? null : meters / seconds;
      case ActivityInput.laps:
        return _field(_laps).integer?.toDouble();
    }
  }

  /// Writes the value of [input] into its fields, or empties them.
  void _fill(ActivityInput input) {
    void set(String key, String text) {
      if (_field(key).controller.text != text) _field(key).controller.text = text;
    }

    void time(String minutesKey, String secondsKey, int? seconds) {
      set(minutesKey, seconds == null ? '' : '${seconds ~/ 60}');
      set(secondsKey, seconds == null ? '' : (seconds % 60).toString().padLeft(2, '0'));
    }

    switch (input) {
      case ActivityInput.duration:
        final seconds = _calc.seconds?.round();
        set(_hours, seconds == null || seconds < 3600 ? '' : '${seconds ~/ 3600}');
        time(_minutes, _seconds, seconds == null ? null : seconds % 3600);
      case ActivityInput.distance:
        final meters = _calc.meters;
        set(_distance, switch (_unit) {
          _ when meters == null => '',
          LengthUnit.m => '${meters.round()}',
          LengthUnit.yd => '${yardsOf(meters)}',
          _ => NumberFormat(_calc.isCalculated(input) ? '0.##' : '0.###', 'en_US').format(meters / _unit.meters),
        });
      case ActivityInput.rate:
        final speed = _calc.metersPerSecond;
        final rate = _rate;
        if (rate == null) return;
        final meters = rateMeters(rate, _rateUnit(rate));
        if (rate == ActivityRate.speed) {
          set(_speed, speed == null ? '' : NumberFormat('0.0', 'en_US').format(speed * 3600 / meters));
        } else {
          time(_paceMinutes, _paceSeconds, speed == null ? null : (meters / speed).round());
        }
      case ActivityInput.laps:
        set(_laps, _calc.laps == null ? '' : '${_calc.laps}');
    }
  }

  void _fillElevation() {
    final mm = _elevationMm;
    _field(_elevation).controller.text = mm == null ? '' : '${(usesMiles(_setting) ? mm / 304.8 : mm / 1000).round()}';
  }

  /// Shows worked-out values, but never in the field that is being typed in.
  void _showResults() {
    for (final input in ActivityInput.values) {
      if (input == _editing) continue;
      if (_calc.isCalculated(input)) _filled.add(input);
      if (_filled.contains(input)) _fill(input);
    }
  }

  void _typed(ActivityInput input) {
    _filled.remove(input);
    _calc.enter(input, _read(input));
    _showResults();
    _update();
  }

  void _focusChanged(ActivityInput input, bool hasFocus) {
    if (!mounted) return;
    setState(() {
      if (hasFocus) {
        _editing = input;
      } else if (_editing == input) {
        _editing = null;
      }
      _showResults();
    });
  }

  /// From now on these values are converted with the unit instead of keeping their
  /// number.
  void _keepMeaning(Iterable<ActivityInput> inputs) => _filled.addAll([
    for (final input in inputs)
      if (_read(input) != null) input,
  ]);

  /// After the unit changed: a number that was typed now counts in the new unit, one
  /// the app wrote is converted.
  void _unitChanged() {
    for (final input in [ActivityInput.distance, ActivityInput.rate]) {
      if (!_filled.contains(input) && _read(input) != null) _calc.enter(input, _read(input));
    }
    _showResults();
  }

  void _chooseUnit(LengthUnit unit) {
    _chosenUnit = unit;
    _unitChanged();
    _update();
  }

  void _chooseRate(ActivityRate rate) {
    _keepMeaning([ActivityInput.rate]);
    _chosenRate = rate;
    _fill(ActivityInput.rate);
    _update();
  }

  void _setPool(int? mm) {
    _poolMm = mm;
    _isOtherPool = mm != null && !_poolLengths.contains(mm);
    if (mm != null) _poolUnit = isYardPool(mm) ? LengthUnit.yd : LengthUnit.m;
    _field(_pool).controller.text = _isOtherPool
        ? NumberFormat('0.##', 'en_US').format(mm! / 1000 / _poolUnit.meters)
        : '';
    _calc.changePool(mm == null ? null : mm / 1000);
  }

  void _choosePool(int? mm) {
    // The distance is shown in yards for a pool in yards.
    _keepMeaning([ActivityInput.distance, ActivityInput.rate]);
    _setPool(mm);
    _showResults();
    _update();
  }

  void _chooseOtherPool() {
    if (_isOtherPool) return _choosePool(null);
    _choosePool(null);
    _isOtherPool = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _field(_pool).focus.requestFocus());
  }

  void _poolTyped() {
    _keepMeaning([ActivityInput.distance, ActivityInput.rate]);
    final value = _field(_pool).number;
    _poolMm = value == null || value <= 0 ? null : (value * _poolUnit.meters * 1000).round();
    _calc.changePool(_poolMm == null ? null : _poolMm! / 1000);
    _showResults();
    _update();
  }

  void _changeType(ActivitySubject subject) {
    // 1000 m swum are not 1000 km run.
    _keepMeaning(ActivityInput.values);
    final wasCustom = _type.isCustom;
    _type = subject.type!;
    _chosenUnit = null;
    _calc.changeType(_type);
    // The name of an "Other" activity says what it was; a title the user gave stays.
    if (wasCustom || subject.name.isNotEmpty) _field(_name).controller.text = subject.name;
    _showResults();
    _showMore = _showMore || _moreFilled > 0;
    _update();
  }

  // The entry.

  ActivityLogEntity get _draft {
    final a = widget.existing;
    final start = _start;
    // The exact start stays until the day or the time is changed.
    final isSameStart = a != null && a.hasStartTime && a.day == _day && start == TimeOfDay.fromDateTime(a.startedLocal);
    final started = DateTime(_day.year, _day.month, _day.day, start?.hour ?? 12, start?.minute ?? 0);
    return ActivityLogEntity(
      id: a?.id ?? '',
      type: _type,
      name: _field(_name).text,
      startedAtMs: isSameStart ? a.startedAtMs : started.millisecondsSinceEpoch,
      hasStartTime: start != null,
      dateKey: nutritionDateKey(_day),
      durationSeconds: _calc.seconds?.round() ?? 0,
      distanceMeters: _calc.meters?.round(),
      elevationGainMm: _elevationMm,
      poolLengthMm: _poolMm,
      laps: _calc.laps,
      steps: _field(_steps).integer,
      cadencePerMinute: _field(_cadence).integer,
      caloriesKcal: _field(_calories).integer,
      avgHeartRateBpm: _field(_heartRate).integer,
      maxHeartRateBpm: _field(_maxHeartRate).integer,
      notes: _field(_notes).text,
      createdAtMs: a?.createdAtMs ?? 0,
    );
  }

  bool get _hasTitle => !_type.isCustom && _field(_name).text.isNotEmpty;

  /// How many of the optional details are filled in.
  int get _moreFilled {
    final draft = _draft.fitted;
    return [
      if (_hasTitle) 1,
      for (final field in _type.profile.more)
        ?switch (field) {
          ActivityField.distance => draft.distanceMeters,
          ActivityField.elevation => draft.elevationGainMm,
          ActivityField.steps => draft.steps,
          ActivityField.cadence => draft.cadencePerMinute,
          ActivityField.heartRate => draft.avgHeartRateBpm,
          ActivityField.maxHeartRate => draft.maxHeartRateBpm,
          ActivityField.calories => draft.caloriesKcal,
          ActivityField.poolLength => draft.poolLengthMm,
          ActivityField.laps => draft.laps,
        },
    ].length;
  }

  bool _isUnderMore(ActivityPart part) =>
      part == ActivityPart.name ? !_type.isCustom : _type.profile.more.any((field) => _partOf(field) == part);

  static ActivityPart _partOf(ActivityField field) => switch (field) {
    ActivityField.distance => ActivityPart.distance,
    ActivityField.poolLength => ActivityPart.poolLength,
    ActivityField.laps => ActivityPart.laps,
    ActivityField.elevation => ActivityPart.elevation,
    ActivityField.steps => ActivityPart.steps,
    ActivityField.cadence => ActivityPart.cadence,
    ActivityField.heartRate => ActivityPart.heartRate,
    ActivityField.maxHeartRate => ActivityPart.maxHeartRate,
    ActivityField.calories => ActivityPart.calories,
  };

  /// After every change the user makes.
  void _update() => setState(() {
    _changed = true;
    _failure = null;
    _check();
  });

  void _check() {
    final now = DateTime.now();
    final problems = activityProblems(_draft, now: now);
    if (!_checked) {
      // Until the first try to save, only a start that is still to come is pointed out.
      final isToCome = _draft.startedLocal.isAfter(now);
      problems.removeWhere((part, _) => !isToCome || (part != ActivityPart.day && part != ActivityPart.startTime));
    }
    _problems = problems;
  }

  Future<void> _save() async {
    // A second tap must not log it twice.
    if (_saving) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _checked = true;
      _failure = null;
      _check();
      _showMore = _showMore || _problems.keys.any(_isUnderMore);
    });
    if (_problems.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showFirstProblem());
      return;
    }
    setState(() => _saving = true);
    String failure;
    try {
      final saved = await ref.read(activityRepositoryProvider).saveActivity(_draft);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_savedMessage(saved))));
      return Navigator.of(context).pop(saved);
    } on AppFailure catch (e) {
      failure = e.message;
    } catch (e) {
      failure = 'Could not save the activity: $e';
    }
    if (!mounted) return;
    setState(() {
      _saving = false;
      _failure = failure;
    });
  }

  String _savedMessage(ActivityLogEntity saved) {
    final logs = ref.read(activityLogsProvider).asData?.value ?? const <ActivityLogEntity>[];
    final records = widget.existing == null
        ? recordsHeldBy(saved, [...logs.where((a) => a.id != saved.id), saved])
        : const <ActivityRecord>[];
    return [
      '${saved.name} saved.',
      if (records.isNotEmpty) 'New record: ${recordLabel(records.first, saved.type.profile).toLowerCase()}.',
    ].join(' ');
  }

  void _showFirstProblem() {
    BuildContext? first;
    var top = double.infinity;
    for (final part in _problems.keys) {
      final row = _rows[part]?.currentContext;
      final box = row?.findRenderObject();
      if (box is! RenderBox || !box.attached) continue;
      final y = box.localToGlobal(Offset.zero).dy;
      if (y < top) {
        top = y;
        first = row;
      }
    }
    if (first == null) return;
    unawaited(Scrollable.ensureVisible(first, alignment: 0.1, duration: const Duration(milliseconds: 250)));
  }

  Future<void> _confirmLeaving() async {
    final leave = await AppDialog.confirm(
      context: context,
      title: widget.existing == null ? 'Discard this activity?' : 'Discard your changes?',
      message: 'What you entered has not been saved.',
      confirmLabel: 'Discard',
      cancelLabel: 'Keep Editing',
      destructive: true,
    );
    if (leave && mounted) Navigator.of(context).pop();
  }

  Future<void> _pickType() async {
    final subject = await Navigator.of(context)
        .push<ActivitySubject>(MaterialPageRoute(builder: (_) => const ActivityPickerScreen(choosing: true)));
    if (subject != null && mounted) _changeType(subject);
  }

  Future<void> _pickDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final date = await showDatePicker(
      context: context,
      initialDate: _day.isAfter(today) ? today : (_day.isBefore(firstActivityDay) ? firstActivityDay : _day),
      firstDate: firstActivityDay,
      lastDate: today,
      helpText: 'When did you do it?',
    );
    if (date != null && mounted) _setDay(date);
  }

  void _setDay(DateTime day) {
    _day = DateUtils.dateOnly(day);
    _update();
  }

  Future<void> _pickTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: _start ?? TimeOfDay.now(),
      helpText: 'When did you start?',
    );
    if (time != null && mounted) _setStart(time);
  }

  void _setStart(TimeOfDay? time) {
    _start = time;
    _update();
  }

  void _next(String key) {
    final i = _order.indexOf(key) + 1;
    if (i == _order.length) return FocusScope.of(context).unfocus();
    _field(_order[i])
      ..focus.requestFocus()
      ..selectAll();
  }

  // Building blocks.

  /// A number and its unit in one box.
  Widget _number(
    String key, {
    required String label,
    required Widget unit,
    required VoidCallback onChanged,
    int digits = 3,
    int decimals = 0,
    ActivityInput? input,
  }) {
    _order.add(key);
    final field = _field(key);
    final fits = RegExp(decimals == 0 ? '^\\d{0,$digits}\$' : '^\\d{0,$digits}([.,]\\d{0,$decimals})?\$');
    return Semantics(
      label: label,
      child: TextField(
        key: ValueKey(key),
        controller: field.controller,
        focusNode: field.focus,
        keyboardType: TextInputType.numberWithOptions(decimal: decimals > 0),
        textInputAction: TextInputAction.next,
        inputFormatters: [
          // Deleting always works, also in a number that does not fit a new unit.
          TextInputFormatter.withFunction(
            (old, now) => fits.hasMatch(now.text) || now.text.length < old.text.length ? now : old,
          ),
        ],
        onChanged: (_) => onChanged(),
        // Typing replaces a value the app filled in.
        onTap: _filled.contains(input) ? field.selectAll : null,
        onEditingComplete: () => _next(key),
        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontFeatures: AppTypography.tabular),
        decoration: InputDecoration(
          hintText: '0',
          contentPadding: _fieldPadding.copyWith(right: 0),
          suffixIconConstraints: const BoxConstraints(),
          suffixIcon: unit,
        ),
      ),
    );
  }

  Widget _unitText(String text) => Padding(
    padding: const EdgeInsets.only(right: AppSpacing.sm),
    child: Text(text, style: Theme.of(context).textTheme.bodySmall),
  );

  Widget _unitMenu<T extends Object>(
    String key, {
    required String text,
    required String tooltip,
    required Map<T, String> choices,
    required T selected,
    required ValueChanged<T> onSelected,
  }) {
    if (choices.length < 2) return _unitText(text);
    return PopupMenuButton<T>(
      key: ValueKey(key),
      tooltip: tooltip,
      initialValue: selected,
      onSelected: onSelected,
      itemBuilder: (_) => [
        for (final MapEntry(key: value, value: label) in choices.entries)
          PopupMenuItem(value: value, child: Text(label)),
      ],
      child: Padding(
        padding: const EdgeInsets.only(left: AppSpacing.xs, right: 4, top: 14, bottom: 14),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(text, style: Theme.of(context).textTheme.labelLarge?.copyWith(letterSpacing: 0)),
            const Icon(Icons.arrow_drop_down_rounded, size: 20),
          ],
        ),
      ),
    );
  }

  /// A box that opens a picker.
  Widget _opener(String key, String text, {required IconData icon, required VoidCallback onTap, bool isEmpty = false}) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Material(
      color: theme.inputDecorationTheme.fillColor,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        side: BorderSide(color: theme.colorScheme.outline),
      ),
      child: InkWell(
        key: ValueKey(key),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
          child: Row(
            children: [
              Expanded(
                child: Text(text, style: theme.textTheme.titleMedium?.copyWith(color: isEmpty ? muted : null)),
              ),
              Icon(icon, size: 20, color: muted),
            ],
          ),
        ),
      ),
    );
  }

  /// One line of the form: what it is, its fields, and what there is to say about it.
  Widget _row(
    String label, {
    required IconData icon,
    required Widget child,
    ActivityPart? part,
    bool isOptional = false,
    String? note,
    bool isCalculated = false,
  }) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final problem = _problems[part];
    final title = Row(
      children: [
        Icon(icon, size: 18, color: muted),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text.rich(
            TextSpan(
              text: label,
              children: [
                if (isOptional)
                  TextSpan(text: _beside ? '\n(optional)' : ' (optional)', style: theme.textTheme.bodySmall),
              ],
            ),
            style: theme.textTheme.titleSmall,
          ),
        ),
        // Long labels wrap before they touch the field.
        if (_beside) const SizedBox(width: 6),
      ],
    );
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        child,
        if (problem != null || note != null) const SizedBox(height: 6),
        if (problem != null)
          Semantics(
            liveRegion: true,
            child: Text(
              problem,
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error, fontWeight: FontWeight.w600),
            ),
          )
        else if (note != null)
          Text.rich(
            TextSpan(
              children: [
                if (isCalculated) ...[
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: Icon(Icons.calculate_outlined, size: 14, color: muted),
                  ),
                  const TextSpan(text: ' '),
                ],
                TextSpan(text: note),
              ],
            ),
            style: theme.textTheme.bodySmall,
          ),
      ],
    );
    return Padding(
      key: part == null ? null : _rows[part] ??= GlobalKey(),
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: _beside
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints.tightFor(width: 128).copyWith(minHeight: 48),
                  child: title,
                ),
                Expanded(child: body),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                title,
                const SizedBox(height: AppSpacing.xs),
                body,
              ],
            ),
    );
  }

  /// A plain number that nothing else depends on.
  Widget _detail(ActivityPart part, String key, String label, String unit, IconData icon, {int digits = 3}) => _row(
    label,
    part: part,
    icon: icon,
    child: _number(key, label: '$label, $unit', digits: digits, unit: _unitText(unit), onChanged: _update),
  );

  Widget _watched(ActivityInput input, Widget child) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onFocusChange: (hasFocus) => _focusChanged(input, hasFocus),
    child: child,
  );

  String? _calculated(ActivityInput input, String from) {
    if (!_calc.isCalculated(input)) return null;
    if (input != _editing || _read(input) != null) return 'Calculated from $from';
    // The field was just emptied: it stays empty until the user leaves it.
    final value = switch (input) {
      ActivityInput.duration => formatMinutes(_calc.seconds!),
      ActivityInput.distance => formatLength(_calc.meters!, _unit),
      ActivityInput.rate => formatRate(_rate!, _calc.metersPerSecond!, _rateUnit(_rate!)),
      ActivityInput.laps => '${_calc.laps}',
    };
    return 'If left empty: $value, from $from';
  }

  String get _rateWord => _rate == ActivityRate.speed ? 'speed' : 'pace';

  Widget _durationRow() => _row(
    'Duration',
    part: ActivityPart.duration,
    icon: Icons.schedule_rounded,
    isCalculated: _calc.isCalculated(ActivityInput.duration),
    note: _calculated(ActivityInput.duration, 'distance and $_rateWord'),
    child: _watched(
      ActivityInput.duration,
      Row(
        children: [
          for (final (key, label, unit, flex) in const [
            (_hours, 'Hours', 'h', 5),
            (_minutes, 'Minutes', 'min', 7),
            (_seconds, 'Seconds', 's', 5),
          ]) ...[
            if (key != _hours) const SizedBox(width: AppSpacing.xs),
            Expanded(
              flex: flex,
              child: _number(
                key,
                label: label,
                unit: _unitText(unit),
                digits: key == _hours ? 2 : 4,
                input: ActivityInput.duration,
                onChanged: () => _typed(ActivityInput.duration),
              ),
            ),
          ],
        ],
      ),
    ),
  );

  Widget _distanceRow() => _row(
    'Distance',
    part: ActivityPart.distance,
    icon: Icons.place_outlined,
    isCalculated: _calc.isCalculated(ActivityInput.distance),
    note: _calculated(
      ActivityInput.distance,
      _calc.isDistanceFromLaps ? 'laps and pool length' : 'duration and $_rateWord',
    ),
    child: _watched(
      ActivityInput.distance,
      _number(
        _distance,
        label: 'Distance in ${_unit.label}',
        digits: _unit.isWhole ? 6 : 4,
        decimals: _unit.isWhole ? 0 : 3,
        input: ActivityInput.distance,
        onChanged: () => _typed(ActivityInput.distance),
        unit: _unitMenu(
          'activity-distance-unit',
          text: _unit.label,
          tooltip: 'Change unit',
          choices: {
            if (_type.group == ActivityGroup.swimming || _type == ActivityType.rowing) LengthUnit.m: 'Metres (m)',
            if (_type.group == ActivityGroup.swimming) LengthUnit.yd: 'Yards (yd)',
            LengthUnit.km: 'Kilometers (km)',
            LengthUnit.mi: 'Miles (mi)',
          },
          selected: _unit,
          onSelected: _chooseUnit,
        ),
      ),
    ),
  );

  Widget _rateRow(ActivityRate rate) {
    final speed = _calc.metersPerSecond;
    final from = _calculated(ActivityInput.rate, 'duration and distance');
    final note = [
      if (speed != null)
        for (final other in _type.profile.rates)
          if (other != rate) formatRate(other, speed, _rateUnit(other)),
      ?from,
    ].join(' · ');
    final unit = rateLabel(rate, _rateUnit(rate));
    Widget menu(String text) => _unitMenu(
      'activity-rate-mode',
      text: text,
      tooltip: 'Pace or speed',
      choices: {
        for (final r in _type.profile.rates)
          r: '${r == ActivityRate.speed ? 'Speed' : 'Pace'} (${rateLabel(r, _rateUnit(r))})',
      },
      selected: rate,
      onSelected: _chooseRate,
    );
    Widget field(String key, String label, Widget unit, {required int digits, int decimals = 0}) => _number(
      key,
      label: label,
      unit: unit,
      digits: digits,
      decimals: decimals,
      input: ActivityInput.rate,
      onChanged: () => _typed(ActivityInput.rate),
    );
    return _row(
      rateName(rate),
      icon: rate == ActivityRate.speed ? Icons.speed_rounded : Icons.timer_outlined,
      isCalculated: from != null,
      note: note.isEmpty ? null : note,
      child: _watched(
        ActivityInput.rate,
        rate == ActivityRate.speed
            ? field(_speed, 'Average speed in $unit', menu(unit), digits: 3, decimals: 2)
            : Row(
                children: [
                  Expanded(flex: 7, child: field(_paceMinutes, 'Pace, minutes', _unitText('min'), digits: 4)),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(flex: 5, child: field(_paceSeconds, 'Pace, seconds', _unitText('s'), digits: 2)),
                  if (_type.profile.rates.length < 2) const SizedBox(width: AppSpacing.xs),
                  menu(unit.replaceFirst('min', '')),
                ],
              ),
      ),
    );
  }

  Widget _poolRow() => _row(
    'Pool length',
    part: ActivityPart.poolLength,
    icon: Icons.straighten_rounded,
    isOptional: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: _beside ? 48 : 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final mm in _poolLengths)
                  AppChip(
                    label: formatPoolLength(mm),
                    selected: !_isOtherPool && _poolMm == mm,
                    onTap: () => _choosePool(!_isOtherPool && _poolMm == mm ? null : mm),
                  ),
                AppChip(label: 'Other', selected: _isOtherPool, onTap: _chooseOtherPool),
              ],
            ),
          ),
        ),
        if (_isOtherPool) ...[
          const SizedBox(height: AppSpacing.xs),
          _number(
            _pool,
            label: 'Pool length in ${_poolUnit.label}',
            digits: 3,
            decimals: 2,
            onChanged: _poolTyped,
            unit: _unitMenu(
              'activity-pool-unit',
              text: _poolUnit.label,
              tooltip: 'Change unit',
              choices: const {LengthUnit.m: 'Metres (m)', LengthUnit.yd: 'Yards (yd)'},
              selected: _poolUnit,
              onSelected: (unit) {
                _poolUnit = unit;
                _poolTyped();
              },
            ),
          ),
        ],
      ],
    ),
  );

  Widget _lapsRow() {
    final from = _calculated(ActivityInput.laps, 'distance and pool length');
    return _row(
      'Laps',
      part: ActivityPart.laps,
      icon: Icons.repeat_rounded,
      isOptional: true,
      isCalculated: from != null,
      note:
          from ??
          (_calc.laps != null && _poolMm == null
              ? 'Choose the pool length to get the distance.'
              : 'One lap is one length of the pool.'),
      child: _watched(
        ActivityInput.laps,
        _number(
          _laps,
          label: 'Laps',
          digits: 5,
          unit: _unitText('laps'),
          input: ActivityInput.laps,
          onChanged: () => _typed(ActivityInput.laps),
        ),
      ),
    );
  }

  Widget _fieldRow(ActivityField field) => switch (field) {
    ActivityField.distance => _distanceRow(),
    ActivityField.poolLength => _poolRow(),
    ActivityField.laps => _lapsRow(),
    ActivityField.elevation => _row(
      'Elevation gain',
      part: ActivityPart.elevation,
      icon: Icons.terrain_rounded,
      child: _number(
        _elevation,
        label: 'Elevation gain in ${usesMiles(_setting) ? 'feet' : 'metres'}',
        digits: 6,
        unit: _unitText(usesMiles(_setting) ? 'ft' : 'm'),
        onChanged: () {
          final value = _field(_elevation).integer;
          _elevationMm = value == null ? null : (value * (usesMiles(_setting) ? 304.8 : 1000)).round();
          _update();
        },
      ),
    ),
    ActivityField.steps => _detail(
      ActivityPart.steps,
      _steps,
      'Steps',
      'steps',
      Icons.directions_walk_rounded,
      digits: 7,
    ),
    ActivityField.cadence => _detail(
      ActivityPart.cadence,
      _cadence,
      'Average cadence',
      _type.profile.cadenceUnit,
      Icons.sync_rounded,
    ),
    ActivityField.heartRate => _detail(
      ActivityPart.heartRate,
      _heartRate,
      'Average heart rate',
      'bpm',
      Icons.favorite_border_rounded,
    ),
    ActivityField.maxHeartRate => _detail(
      ActivityPart.maxHeartRate,
      _maxHeartRate,
      'Maximum heart rate',
      'bpm',
      Icons.favorite_rounded,
    ),
    ActivityField.calories => _detail(
      ActivityPart.calories,
      _calories,
      'Calories burned',
      'kcal',
      Icons.local_fire_department_outlined,
      digits: 5,
    ),
  };

  Widget _nameRow() => _row(
    _type.isCustom ? 'Activity' : 'Title',
    part: ActivityPart.name,
    icon: Icons.label_outline_rounded,
    child: TextField(
      key: const ValueKey(_name),
      controller: _field(_name).controller,
      textCapitalization: TextCapitalization.sentences,
      textInputAction: TextInputAction.done,
      onChanged: (_) => _update(),
      decoration: InputDecoration(
        contentPadding: _fieldPadding,
        hintText: _type.isCustom ? 'For example ${_type == ActivityType.otherSport ? 'Squash' : 'Yoga'}' : _type.label,
      ),
    ),
  );

  Widget _dateRow() {
    final today = DateUtils.dateOnly(DateTime.now());
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    return _row(
      'Date',
      part: ActivityPart.day,
      icon: Icons.event_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _opener(
            'activity-date',
            DateFormat.yMMMd().format(_day),
            icon: Icons.calendar_month_rounded,
            onTap: _pickDate,
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final (label, day) in [('Today', today), ('Yesterday', yesterday)])
                AppChip(label: label, selected: _day == day, onTap: () => _setDay(day)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _startRow() => _row(
    'Start time',
    part: ActivityPart.startTime,
    icon: Icons.access_time_rounded,
    isOptional: true,
    child: Row(
      children: [
        Expanded(
          child: _opener(
            'activity-start-time',
            _start == null ? 'Not set' : DateFormat.jm().format(DateTime(2000, 1, 1, _start!.hour, _start!.minute)),
            isEmpty: _start == null,
            icon: Icons.schedule_rounded,
            onTap: _pickTime,
          ),
        ),
        if (_start != null)
          IconButton(
            tooltip: 'Remove start time',
            icon: const Icon(Icons.close_rounded),
            onPressed: () => _setStart(null),
          ),
      ],
    ),
  );

  Widget _notesRow() => _row(
    'Notes',
    part: ActivityPart.notes,
    icon: Icons.notes_rounded,
    isOptional: true,
    child: TextField(
      key: const ValueKey(_notes),
      controller: _field(_notes).controller,
      textCapitalization: TextCapitalization.sentences,
      minLines: 2,
      maxLines: 6,
      onChanged: (_) => _update(),
      decoration: const InputDecoration(contentPadding: _fieldPadding, hintText: 'How did it go?'),
    ),
  );

  Widget _moreButton() {
    final theme = Theme.of(context);
    final names = [
      for (final field in _type.profile.more)
        ?switch (field) {
          ActivityField.distance => 'distance',
          ActivityField.elevation => 'elevation',
          ActivityField.steps => 'steps',
          ActivityField.cadence => 'cadence',
          ActivityField.heartRate => 'heart rate',
          ActivityField.calories => 'calories',
          ActivityField.maxHeartRate || ActivityField.poolLength || ActivityField.laps => null,
        },
      if (!_type.isCustom) 'title',
    ].join(', ');
    final filled = _moreFilled;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: AppCard(
        key: const ValueKey('activity-more'),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
        onTap: () => setState(() => _showMore = !_showMore),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('More details (optional)', style: theme.textTheme.titleSmall),
                  Text(
                    filled > 0 && !_showMore ? '$filled filled in' : '${names[0].toUpperCase()}${names.substring(1)}',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            Icon(_showMore ? Icons.expand_less_rounded : Icons.expand_more_rounded),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    final theme = Theme.of(context);
    final kind = TrainingKind.of(_type.kind);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ActivityDemo(_type),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: kind.color,
              foregroundColor: Colors.white,
              child: Icon(activityIcon(_type)),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_type.label, style: theme.textTheme.headlineSmall),
                  Text(kind.label, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            TextButton(key: const ValueKey('activity-change'), onPressed: _pickType, child: const Text('Change')),
          ],
        ),
      ],
    );
  }

  Widget _saveButton() => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (_failure != null)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: Semantics(
            liveRegion: true,
            child: Text(
              _failure!,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ),
      AppButton(
        label: 'Save Activity',
        icon: Icons.check_rounded,
        isLoading: _saving,
        onPressed: _saving ? null : _save,
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    ref
      // Keeps the entries loaded, to tell whether the new one is a record.
      ..watch(activityLogsProvider)
      ..watch(userSettingsProvider)
      ..listen(userSettingsProvider.select((s) => s.asData?.value.distanceUnit), (_, _) {
        setState(() {
          _unitChanged();
          _fillElevation();
        });
      });

    return PopScope(
      canPop: !_changed || _saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_confirmLeaving());
      },
      child: Scaffold(
        appBar: AppBar(title: Text(widget.existing == null ? 'Log Activity' : 'Edit Activity')),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, box) {
              // The picture stands beside the form where there is room.
              final wide = box.maxWidth >= 720;
              // A low screen (landscape, or with the keyboard open) scrolls everything.
              final pinned = box.maxHeight >= 420;
              final formWidth = min(wide ? box.maxWidth * 0.6 : box.maxWidth, _maxWidth) - 2 * AppSpacing.md;
              _beside = formWidth >= 320 * MediaQuery.textScalerOf(context).scale(14) / 14;
              _order.clear();
              const padding = EdgeInsets.all(AppSpacing.md);

              final form = SingleChildScrollView(
                key: const ValueKey('activity-form'),
                padding: padding.copyWith(bottom: AppSpacing.xl),
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                child: Center(
                  child: SizedBox(
                    width: formWidth,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!wide) ...[_header(), const SizedBox(height: AppSpacing.xs)],
                        if (_type.isCustom) _nameRow(),
                        _durationRow(),
                        for (final field in _type.profile.essential) ...[
                          _fieldRow(field),
                          if (field == ActivityField.distance)
                            if (_rate case final rate?) _rateRow(rate),
                        ],
                        _dateRow(),
                        _startRow(),
                        _notesRow(),
                        _moreButton(),
                        if (_showMore) ...[
                          for (final field in _type.profile.more) _fieldRow(field),
                          if (!_type.isCustom) _nameRow(),
                        ],
                        if (!pinned) ...[const SizedBox(height: AppSpacing.lg), _saveButton()],
                      ],
                    ),
                  ),
                ),
              );
              return Column(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        if (wide)
                          Expanded(
                            flex: 2,
                            child: SingleChildScrollView(padding: padding, child: _header()),
                          ),
                        Expanded(flex: 3, child: form),
                      ],
                    ),
                  ),
                  if (pinned)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border(top: BorderSide(color: Theme.of(context).colorScheme.outline)),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                        child: Center(
                          heightFactor: 1,
                          child: SizedBox(width: _maxWidth, child: _saveButton()),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
