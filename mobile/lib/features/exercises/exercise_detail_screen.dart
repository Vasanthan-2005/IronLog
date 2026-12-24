import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/training_text.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/core/widgets/exercise_motion_player.dart';
import 'package:ironlog/domain/entities/exercise_models.dart';
import 'package:ironlog/domain/services/training_statistics.dart';
import 'package:ironlog/features/exercises/widgets/exercise_guide.dart';
import 'package:ironlog/features/exercises/widgets/exercise_history_list.dart';
import 'package:ironlog/features/exercises/widgets/exercise_progress_view.dart';

enum ExerciseSection {
  guide('How to'),
  progress('Progress'),
  history('History');

  const ExerciseSection(this.label);

  final String label;
}

/// An exercise: the 3D demonstration stays at the top, everything else scrolls below it.
///
/// Touches on the demonstration turn it, touches below it scroll the page, and the sections are
/// only changed with their buttons. So neither can happen by accident.
class ExerciseDetailScreen extends ConsumerStatefulWidget {
  const ExerciseDetailScreen({super.key, required this.exerciseId});

  final String exerciseId;

  @override
  ConsumerState<ExerciseDetailScreen> createState() => _ExerciseDetailScreenState();
}

class _ExerciseDetailScreenState extends ConsumerState<ExerciseDetailScreen> {
  final _scroll = ScrollController();
  ExerciseSection _section = ExerciseSection.guide;
  StatsRange _range = StatsRange.halfYear;

  /// How far the page scrolls until the demonstration is as small as it gets.
  double _foldDistance = 0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// A section begins at its start. The demonstration keeps the size it has.
  void _show(ExerciseSection section) {
    setState(() => _section = section);
    if (_scroll.hasClients && _scroll.offset > _foldDistance) _scroll.jumpTo(_foldDistance);
  }

  void _reload() => ref.invalidate(exerciseDetailProvider(widget.exerciseId));

  @override
  Widget build(BuildContext context) {
    final loaded = ref.watch(exerciseDetailProvider(widget.exerciseId));
    return AsyncContent<ExerciseDetailEntity>(
      value: loaded,
      loading: Scaffold(appBar: AppBar(), body: const AppLoadingIndicator()),
      builder: (context, detail) => _page(detail),
      errorBuilder: (context) => Scaffold(
        appBar: AppBar(),
        body: AppErrorView(message: 'This exercise could not be loaded.', onRetry: _reload),
      ),
    );
  }

  Widget _page(ExerciseDetailEntity detail) {
    final ex = detail.exercise;
    return Scaffold(
      appBar: AppBar(
        title: Text(ex.name),
        actions: [
          IconButton(
            tooltip: ex.isFavorite ? 'Remove from favorites' : 'Add to favorites',
            icon: Icon(
              ex.isFavorite ? Icons.star_rounded : Icons.star_border_rounded,
              color: ex.isFavorite ? AppColors.gold : null,
            ),
            onPressed: () async {
              await ref.read(exerciseRepositoryProvider).toggleFavorite(ex.id);
              _reload();
            },
          ),
          if (ex.isCustom)
            IconButton(
              tooltip: 'Edit',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () async {
                await context.push('/exercises/${ex.id}/edit');
                _reload();
              },
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, box) =>
              box.maxWidth >= 600 && box.maxWidth > box.maxHeight ? _wide(detail, box) : _tall(detail, box),
        ),
      ),
    );
  }

  Widget _demonstration(ExerciseDetailEntity detail, {required double height, required double collapse}) =>
      ExerciseAnimation(
        exerciseId: detail.exercise.id,
        assetPath: detail.mediaAssetPath,
        exercise: detail.exercise,
        secondaryMuscleSlugs: [for (final m in detail.secondaryMuscles) m.slug],
        height: height,
        collapse: collapse,
      );

  /// The demonstration above, and smaller while the page scrolls.
  Widget _tall(ExerciseDetailEntity detail, BoxConstraints box) {
    final stage = (box.maxHeight * 0.46).clamp(200.0, 440.0);
    final folded = (box.maxHeight * 0.2).clamp(110.0, 180.0);
    final isDemonstrated = ExerciseAnimation.isDemonstrated(
      exerciseId: detail.exercise.id,
      assetPath: detail.mediaAssetPath,
    );
    final unfolded = stage + (isDemonstrated ? ExerciseMotionPlayer.pinnedControlsHeight : 0);
    _foldDistance = unfolded - folded;
    final side = max(AppSpacing.md, (box.maxWidth - 760) / 2);
    return CustomScrollView(
      controller: _scroll,
      slivers: [
        SliverPersistentHeader(
          pinned: true,
          delegate: _StageHeader(
            unfolded: unfolded,
            folded: folded,
            side: side,
            stage: (collapse) => _demonstration(detail, height: stage, collapse: collapse),
            sections: _sections(),
          ),
        ),
        ..._content(detail, side),
      ],
    );
  }

  /// On its side, or on a tablet, both fit next to each other.
  Widget _wide(ExerciseDetailEntity detail, BoxConstraints box) {
    final height = min(box.maxHeight - AppSpacing.md, box.maxWidth * 0.62);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 5,
          child: Padding(
            padding: const EdgeInsets.only(left: AppSpacing.md, bottom: AppSpacing.md),
            child: SizedBox(
              height: height,
              child: _demonstration(
                detail,
                height: height - ExerciseMotionPlayer.pinnedControlsHeight,
                collapse: 0,
              ),
            ),
          ),
        ),
        Expanded(
          flex: 6,
          child: CustomScrollView(
            controller: _scroll,
            slivers: [
              SliverPersistentHeader(
                pinned: true,
                delegate: _StageHeader(unfolded: 0, folded: 0, side: AppSpacing.md, sections: _sections()),
              ),
              ..._content(detail, AppSpacing.md),
            ],
          ),
        ),
      ],
    );
  }

  Widget _sections() => AppSegments<ExerciseSection>(
    options: [for (final s in ExerciseSection.values) (s, s.label)],
    selected: _section,
    onChanged: _show,
  );

  List<Widget> _content(ExerciseDetailEntity detail, double side) {
    final settings = ref.watch(userSettingsProvider).value;
    final units = ref.watch(trainingUnitsProvider);
    return [
      SliverPadding(
        padding: EdgeInsets.fromLTRB(side, AppSpacing.xs, side, AppSpacing.xl),
        sliver: switch (_section) {
          ExerciseSection.guide => ExerciseGuide(
            detail: detail,
            units: units,
            onShowHistory: () => _show(ExerciseSection.history),
          ),
          ExerciseSection.progress => SliverToBoxAdapter(child: _progress(detail, units, settings?.weekStartDay)),
          ExerciseSection.history => ExerciseHistoryList(detail: detail, units: units),
        },
      ),
    ];
  }

  Widget _progress(ExerciseDetailEntity detail, TrainingUnits units, int? weekStartDay) {
    final period = _range == StatsRange.all
        ? null
        : StatsPeriod.of(_range, now: DateTime.now(), weekStartDay: weekStartDay ?? DateTime.sunday);
    return ExerciseProgressView(
      detail: detail,
      units: units,
      start: period?.start,
      end: period?.end,
      header: AppSegments<StatsRange>(
        height: 38,
        options: const [
          (StatsRange.month, '1 M'),
          (StatsRange.quarter, '3 M'),
          (StatsRange.halfYear, '6 M'),
          (StatsRange.year, 'Year'),
          (StatsRange.all, 'All'),
        ],
        selected: _range,
        onChanged: (range) => setState(() => _range = range),
      ),
    );
  }
}

/// The demonstration with the buttons of the sections below it. It stays at the top.
class _StageHeader extends SliverPersistentHeaderDelegate {
  const _StageHeader({
    required this.unfolded,
    required this.folded,
    required this.side,
    required this.sections,
    this.stage,
  });

  final double unfolded;
  final double folded;
  final double side;
  final Widget sections;
  final Widget Function(double collapse)? stage;

  static const _sectionsHeight = 64.0;

  @override
  double get maxExtent => unfolded + _sectionsHeight;

  @override
  double get minExtent => folded + _sectionsHeight;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final collapse = unfolded == folded ? 0.0 : (shrinkOffset / (unfolded - folded)).clamp(0.0, 1.0);
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: side),
        child: Column(
          children: [
            if (stage != null) Expanded(child: stage!(collapse)) else const Spacer(),
            SizedBox(
              height: _sectionsHeight,
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.3,
                child: Center(child: sections),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(_StageHeader oldDelegate) => true;
}
