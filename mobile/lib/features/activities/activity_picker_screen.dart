import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/app_button.dart';
import 'package:ironlog/core/widgets/app_surfaces.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';
import 'package:ironlog/domain/services/activity_analytics.dart';
import 'package:ironlog/features/activities/activity_demo.dart';
import 'package:ironlog/features/activities/activity_visuals.dart';

/// Opens the logging screen of an activity. Returns the entry when it was saved.
Future<ActivityLogEntity?> logActivity(BuildContext context, ActivitySubject subject, {DateTime? date}) =>
    context.push<ActivityLogEntity>(
      Uri(
        path: '/activities/log/${subject.lead.dbValue}',
        queryParameters: {
          if (subject.name.isNotEmpty) 'name': subject.name,
          if (date != null) 'date': nutritionDateKey(date),
        },
      ).toString(),
    );

/// Below a button that opens the picker: the activities logged last, one tap away.
class RecentActivityChips extends ConsumerWidget {
  const RecentActivityChips({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recent = recentSubjects(ref.watch(activityLogsProvider).asData?.value ?? const []).take(4);
    if (recent.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Wrap(
        spacing: AppSpacing.xs,
        runSpacing: AppSpacing.xs,
        children: [
          for (final s in recent)
            Semantics(
              button: true,
              hint: 'Log it again',
              child: AppChip(
                label: s.label,
                icon: activityIcon(s.type!),
                onTap: () => unawaited(logActivity(context, s)),
              ),
            ),
        ],
      ),
    );
  }
}

/// The first step of logging cardio or sports: which activity was it?
class ActivityPickerScreen extends ConsumerStatefulWidget {
  const ActivityPickerScreen({super.key, this.initialDate, this.choosing = false});

  /// The day to log for; today when null.
  final DateTime? initialDate;

  /// Only return the chosen [ActivitySubject], for an entry that is being written.
  final bool choosing;

  @override
  ConsumerState<ActivityPickerScreen> createState() => _ActivityPickerScreenState();
}

class _ActivityPickerScreenState extends ConsumerState<ActivityPickerScreen> {
  static const _gap = AppSpacing.xs;
  static const _maxWidth = 960.0;

  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _pick(ActivitySubject subject) async {
    if (widget.choosing) return Navigator.of(context).pop(subject);
    final saved = await logActivity(context, subject, date: widget.initialDate);
    if (saved != null && mounted) Navigator.of(context).pop(saved);
  }

  /// Every word has to be found somewhere, so "indoor bike" finds Indoor Cycling.
  static bool _matches(ActivitySubject subject, List<String> words) {
    final type = subject.type!;
    final text = '${subject.label} ${type.label} ${type.group.label} ${type.keywords}'.toLowerCase();
    return words.every(text.contains);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Only a shortcut: while it loads, or if it fails, the full list is still there.
    final used = recentSubjects(ref.watch(activityLogsProvider).asData?.value ?? const []);
    final query = _search.text.trim();
    final words = query.toLowerCase().split(RegExp(r'\s+'));
    final found = [
      if (query.isNotEmpty) ...[
        for (final s in used)
          if (s.name.isNotEmpty && _matches(s, words)) s,
        for (final t in ActivityType.values)
          if (_matches(ActivitySubject.type(t), words)) ActivitySubject.type(t),
      ],
    ];

    return Scaffold(
      appBar: AppBar(title: Text(widget.choosing ? 'Change Activity' : 'Log Activity')),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final width = min(box.maxWidth, _maxWidth) - 2 * AppSpacing.md;
            final side = (box.maxWidth - width) / 2;
            // Larger text needs wider tiles.
            final scale = (MediaQuery.textScalerOf(context).scale(12) / 12).clamp(1.0, 3.0);
            final columns = max(2, ((width + _gap) / (100 * min(scale, 1.5) + _gap)).floor());
            final tile = (width - (columns - 1) * _gap) / columns;

            Widget title(String text) => SliverPadding(
              padding: EdgeInsets.fromLTRB(side, AppSpacing.md, side, AppSpacing.xs),
              sliver: SliverToBoxAdapter(
                child: Semantics(header: true, child: Text(text, style: theme.textTheme.titleMedium)),
              ),
            );
            Widget grid(List<ActivitySubject> subjects) => SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: side),
              sliver: SliverList.separated(
                itemCount: (subjects.length / columns).ceil(),
                separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
                // Rows instead of a grid: they are as high as their longest label.
                itemBuilder: (_, row) => Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (i, s) in subjects.skip(row * columns).take(columns).indexed) ...[
                      if (i > 0) const SizedBox(width: _gap),
                      _Tile(subject: s, size: tile, onTap: () => _pick(s)),
                    ],
                  ],
                ),
              ),
            );

            return CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(side, AppSpacing.xs, side, 0),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextField(
                          key: const ValueKey('activity-search'),
                          controller: _search,
                          textInputAction: TextInputAction.search,
                          onChanged: (_) => setState(() {}),
                          onSubmitted: (_) => found.length == 1 ? _pick(found.single) : null,
                          decoration: InputDecoration(
                            hintText: 'Search activities',
                            prefixIcon: const Icon(Icons.search, size: 20),
                            suffixIcon: query.isEmpty
                                ? null
                                : IconButton(
                                    tooltip: 'Clear search',
                                    icon: const Icon(Icons.clear),
                                    onPressed: () => setState(_search.clear),
                                  ),
                          ),
                        ),
                        if (widget.initialDate case final date?)
                          Padding(
                            padding: const EdgeInsets.only(top: AppSpacing.xs),
                            child: Text(
                              'For ${DateFormat.yMMMMEEEEd().format(date)}',
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (query.isEmpty) ...[
                  if (used.isNotEmpty) ...[
                    title('Recently used'),
                    grid(used.take(columns < 5 ? 2 * columns : columns).toList()),
                  ],
                  for (final group in ActivityGroup.values) ...[
                    title(group.label),
                    grid([for (final t in ActivityType.ofGroup(group)) ActivitySubject.type(t)]),
                  ],
                ] else ...[
                  if (found.isNotEmpty) ...[
                    title(found.length == 1 ? '1 activity' : '${found.length} activities'),
                    grid(found),
                  ],
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(side, AppSpacing.lg, side, 0),
                    sliver: SliverToBoxAdapter(
                      child: _OwnActivity(name: query, isOnly: found.isEmpty, onPick: _pick),
                    ),
                  ),
                ],
                const SliverPadding(padding: EdgeInsets.only(bottom: AppSpacing.xl)),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.subject, required this.size, required this.onTap});

  final ActivitySubject subject;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: SizedBox(
        width: size,
        child: Column(
          children: [
            ActivityPicture(subject.type!, size: size),
            const SizedBox(height: 6),
            Text(
              subject.label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(color: Theme.of(context).colorScheme.onSurface, letterSpacing: 0),
            ),
          ],
        ),
      ),
    ),
  );
}

/// For everything that is not in the list: logged under the name that was typed.
class _OwnActivity extends StatelessWidget {
  const _OwnActivity({required this.name, required this.isOnly, required this.onPick});

  final String name;
  final bool isOnly;
  final ValueChanged<ActivitySubject> onPick;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // As people write a name: "yoga" becomes "Yoga".
    final label = name[0].toUpperCase() + name.substring(1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(isOnly ? 'No activity called "$name"' : 'Something else?', style: theme.textTheme.titleMedium),
        const SizedBox(height: 2),
        Text('Log it under your own name:', style: theme.textTheme.bodySmall),
        const SizedBox(height: AppSpacing.sm),
        for (final (type, kind) in [(ActivityType.otherCardio, 'cardio'), (ActivityType.otherSport, 'sport')]) ...[
          AppButton(
            label: '"$label" as $kind',
            icon: Icons.add_rounded,
            variant: AppButtonVariant.secondary,
            onPressed: () => onPick(ActivitySubject.type(type, label)),
          ),
          const SizedBox(height: AppSpacing.xs),
        ],
      ],
    );
  }
}
