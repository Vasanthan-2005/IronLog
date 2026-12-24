import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/analytics_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/features/statistics/monthly_yearly_reports_view.dart';

/// The report of a month or a year.
class StatisticsReports extends ConsumerStatefulWidget {
  const StatisticsReports({super.key});

  @override
  ConsumerState<StatisticsReports> createState() => _StatisticsReportsState();
}

class _StatisticsReportsState extends ConsumerState<StatisticsReports> with AutomaticKeepAliveClientMixin {
  bool _yearly = false;
  late DateTime _month = _thisMonth;
  late int _year = _month.year;

  static DateTime get _thisMonth => DateTime(DateTime.now().year, DateTime.now().month);

  @override
  bool get wantKeepAlive => true;

  void _stepMonth(int by) => setState(() => _month = DateTime(_month.year, _month.month + by));

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final settings = ref.watch(userSettingsProvider).value;
    final unit = settings?.weightUnit ?? WeightUnit.kg;
    final bodyModel =
        ref.watch(userProfileProvider.select((p) => p.value?.gender.dbValue)) ??
        settings?.bodyModel.dbValue ??
        'male';
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, 0),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: AppSegments(
              options: const [(false, 'Monthly'), (true, 'Yearly')],
              selected: _yearly,
              onChanged: (yearly) => setState(() => _yearly = yearly),
            ),
          ),
        ),
        Expanded(
          child: _yearly
              ? AsyncContent<YearlyReportSummary>(
                  key: const ValueKey('yearly'),
                  value: ref.watch(yearlyReportProvider(_year)),
                  onRetry: () => ref.invalidate(yearlyReportProvider(_year)),
                  errorMessage: 'The report could not be worked out.',
                  builder: (context, report) => YearlyReportDashboardView(
                    yearly: report,
                    weightUnit: unit,
                    distanceUnit: settings?.distanceUnit ?? DistanceUnit.km,
                    bodyModel: bodyModel,
                    onPrevYear: () => setState(() => _year--),
                    onNextYear: () => setState(() => _year++),
                  ),
                )
              : AsyncContent<MonthlyReportSummary>(
                  key: const ValueKey('monthly'),
                  value: ref.watch(monthlyReportProvider((year: _month.year, month: _month.month))),
                  onRetry: () =>
                      ref.invalidate(monthlyReportProvider((year: _month.year, month: _month.month))),
                  errorMessage: 'The report could not be worked out.',
                  builder: (context, report) => MonthlyReportDashboardView(
                    report: report,
                    weightUnit: unit,
                    distanceUnit: settings?.distanceUnit ?? DistanceUnit.km,
                    weekStartDay: settings?.weekStartDay ?? DateTime.sunday,
                    bodyModel: bodyModel,
                    onPrevMonth: () => _stepMonth(-1),
                    onNextMonth: () => _stepMonth(1),
                    onJumpToday: () => setState(() => _month = _thisMonth),
                  ),
                ),
        ),
      ],
    );
  }
}
