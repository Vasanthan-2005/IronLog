import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/training_text.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/measurement_models.dart';
import 'package:ironlog/domain/services/training_statistics.dart';
import 'package:ironlog/features/measurements/progress_camera_page.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// From which side a photo was taken.
enum PhotoPose {
  front('Front'),
  side('Side'),
  back('Back');

  const PhotoPose(this.label);

  final String label;

  static PhotoPose of(ProgressPhotoEntity photo) =>
      values.firstWhere((pose) => pose.name == photo.poseCategory, orElse: () => front);
}

DateTime _dayOfPhoto(ProgressPhotoEntity photo) => dayOf(DateTime.fromMillisecondsSinceEpoch(photo.takenAtMs));

/// Photos of the body, one pose at a time, and how the first compares with the latest.
class ProgressPhotosScreen extends ConsumerStatefulWidget {
  const ProgressPhotosScreen({super.key});

  @override
  ConsumerState<ProgressPhotosScreen> createState() => _ProgressPhotosScreenState();
}

class _ProgressPhotosScreenState extends ConsumerState<ProgressPhotosScreen> {
  final _picker = ImagePicker();
  var _pose = PhotoPose.front;
  String? _beforeId;
  String? _afterId;

  Future<String> _keep(XFile file) async {
    final documents = await getApplicationDocumentsDirectory();
    final folder = await Directory(p.join(documents.path, 'progress_photos')).create(recursive: true);
    final extension = p.extension(file.path);
    final path = p.join(folder.path, '${const Uuid().v4()}${extension.isEmpty ? '.jpg' : extension}');
    await File(file.path).copy(path);
    return path;
  }

  Future<void> _save(XFile? file, {String? replacedId}) async {
    if (file == null) return;
    final photos = ref.read(measurementRepositoryProvider);
    final pose = _pose;
    final path = await _keep(file);
    if (replacedId != null) {
      // The picture under the old path may still be in memory.
      return photos.replacePhotoFile(photoId: replacedId, newFilePath: path);
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    await photos.savePhoto(
      ProgressPhotoEntity(
        id: '',
        takenAtMs: now,
        poseCategory: pose.name,
        filePath: path,
        createdAtMs: now,
        updatedAtMs: now,
      ),
    );
  }

  Future<XFile?> _pick(ImageSource source) =>
      _picker.pickImage(source: source, imageQuality: 88, maxWidth: 2048, maxHeight: 2048);

  /// The camera with the last photo of this pose in the background, or the camera app of the
  /// phone if that is not possible.
  Future<XFile?> _takePhoto(ProgressPhotoEntity? last) async {
    try {
      final cameras = await availableCameras();
      if (!mounted) return null;
      if (cameras.isNotEmpty) {
        final result = await Navigator.of(context).push<CameraResult>(
          MaterialPageRoute(
            builder: (_) => ProgressCameraPage(camera: cameras.first, ghostPath: last?.filePath),
          ),
        );
        if (result == null || result.photo != null) return result?.photo;
      }
    } on CameraException {
      // The camera app is opened below.
    }
    return _pick(ImageSource.camera);
  }

  Future<void> _add(Future<XFile?> Function() source, {String? replacedId}) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _save(await source(), replacedId: replacedId);
    } catch (e, stack) {
      FlutterError.reportError(FlutterErrorDetails(exception: e, stack: stack, library: 'photos'));
      messenger.showSnackBar(
        const SnackBar(
          content: Text('The photo could not be added. Check that IronLog may use the camera and photos.'),
        ),
      );
    }
  }

  Future<void> _delete(ProgressPhotoEntity photo) async {
    final confirmed = await AppDialog.confirm(
      context: context,
      title: 'Delete Photo?',
      message: 'The photo of ${formatDay(_dayOfPhoto(photo))} is removed from IronLog for good.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (confirmed) await ref.read(measurementRepositoryProvider).deletePhoto(photo.id);
  }

  @override
  Widget build(BuildContext context) {
    final loaded = ref.watch(progressPhotosProvider);
    final photos = [
      for (final photo in loaded.value ?? const <ProgressPhotoEntity>[])
        if (PhotoPose.of(photo) == _pose) photo,
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Progress Photos')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.sm),
          child: Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Take Photo',
                  icon: Icons.photo_camera_outlined,
                  onPressed: () => _add(() => _takePhoto(photos.firstOrNull)),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: AppButton(
                  label: 'From Gallery',
                  icon: Icons.photo_library_outlined,
                  variant: AppButtonVariant.secondary,
                  onPressed: () => _add(() => _pick(ImageSource.gallery)),
                ),
              ),
            ],
          ),
        ),
      ),
      body: SafeArea(
        child: AsyncContent(
          value: loaded,
          onRetry: () => ref.invalidate(progressPhotosProvider),
          builder: (context, _) => _page(context, photos),
        ),
      ),
    );
  }

  Widget _page(BuildContext context, List<ProgressPhotoEntity> photos) {
    final theme = Theme.of(context);
    final after = photos.where((photo) => photo.id == _afterId).firstOrNull ?? photos.firstOrNull;
    final before = photos.where((photo) => photo.id == _beforeId).firstOrNull ?? photos.lastOrNull;
    return CustomScrollView(
      key: ValueKey(_pose),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, 0),
          sliver: SliverList.list(
            children: [
              AppSegments(
                options: [for (final pose in PhotoPose.values) (pose, pose.label)],
                selected: _pose,
                onChanged: (pose) => setState(() => _pose = pose),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text('Your photos are only on this phone.', style: theme.textTheme.bodySmall),
              if (before != null && after != null && before != after) ...[
                const SizedBox(height: AppSpacing.md),
                _Comparison(before: before, after: after),
              ],
              const SizedBox(height: AppSpacing.lg),
            ],
          ),
        ),
        if (photos.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: AppEmptyState(
              icon: Icons.photo_camera_outlined,
              title: 'No ${_pose.label} Photos Yet',
              message:
                  'Take one every few weeks, in the same place and light. From the second one on you can compare them.',
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.md),
            sliver: SliverGrid.builder(
              itemCount: photos.length,
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 220,
                mainAxisSpacing: AppSpacing.sm,
                crossAxisSpacing: AppSpacing.sm,
                childAspectRatio: 0.66,
              ),
              itemBuilder: (context, i) => _Tile(
                photo: photos[i],
                onOpen: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => _Viewer(photos: photos, first: i),
                  ),
                ),
                actions: [
                  if (photos.length > 1) ...[
                    ('Use as Before', () => setState(() => _beforeId = photos[i].id)),
                    ('Use as After', () => setState(() => _afterId = photos[i].id)),
                  ],
                  ('Replace', () => unawaited(_add(() => _pick(ImageSource.gallery), replacedId: photos[i].id))),
                ],
                onDelete: () => unawaited(_delete(photos[i])),
              ),
            ),
          ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.photo, required this.onOpen, required this.actions, required this.onDelete});

  final ProgressPhotoEntity photo;
  final VoidCallback onOpen;
  final List<(String, VoidCallback)> actions;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final day = formatDay(_dayOfPhoto(photo));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Semantics(
            button: true,
            label: 'Photo of $day',
            child: GestureDetector(onTap: onOpen, child: _Photo(photo.filePath)),
          ),
        ),
        Row(
          children: [
            Expanded(child: Text(day, style: theme.textTheme.titleSmall)),
            PopupMenuButton<VoidCallback>(
              tooltip: 'Photo menu',
              onSelected: (action) => action(),
              itemBuilder: (_) => [
                for (final (label, action) in actions) PopupMenuItem(value: action, child: Text(label)),
                PopupMenuItem(
                  value: onDelete,
                  child: Text('Delete', style: TextStyle(color: theme.colorScheme.error)),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

/// Two photos next to each other, or one over the other.
class _Comparison extends StatefulWidget {
  const _Comparison({required this.before, required this.after});

  final ProgressPhotoEntity before;
  final ProgressPhotoEntity after;

  @override
  State<_Comparison> createState() => _ComparisonState();
}

class _ComparisonState extends State<_Comparison> {
  bool _isOverlay = false;
  double _share = 0.5;

  Widget _side(String name, ProgressPhotoEntity photo) => Expanded(
    child: Column(
      children: [
        AspectRatio(aspectRatio: 3 / 4, child: _Photo(photo.filePath)),
        const SizedBox(height: AppSpacing.xxs),
        Text('$name · ${formatDay(_dayOfPhoto(photo))}', textAlign: TextAlign.center),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Counted in UTC, where every day has 24 hours.
    DateTime utc(ProgressPhotoEntity photo) {
      final day = _dayOfPhoto(photo);
      return DateTime.utc(day.year, day.month, day.day);
    }

    final days = utc(widget.after).difference(utc(widget.before)).inDays.abs();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(days == 0 ? 'Before and After' : '${countOf(days, 'Day')} Apart', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          AppSegments(
            options: const [(false, 'Side by Side'), (true, 'Overlay')],
            selected: _isOverlay,
            onChanged: (value) => setState(() => _isOverlay = value),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (_isOverlay) ...[
            AspectRatio(
              aspectRatio: 3 / 4,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _Photo(widget.before.filePath),
                  _Photo(widget.after.filePath, opacity: _share),
                ],
              ),
            ),
            Slider(value: _share, semanticFormatterCallback: _percent, onChanged: (v) => setState(() => _share = v)),
            Row(
              children: [
                Expanded(child: Text(formatDay(_dayOfPhoto(widget.before)))),
                Text(formatDay(_dayOfPhoto(widget.after))),
              ],
            ),
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _side('Before', widget.before),
                const SizedBox(width: AppSpacing.sm),
                _side('After', widget.after),
              ],
            ),
        ],
      ),
    );
  }

  static String _percent(double share) => '${(share * 100).round()} percent after';
}

/// A photo, read from the phone only as large as it is shown.
class _Photo extends StatelessWidget {
  const _Photo(this.path, {this.opacity = 1});

  final String path;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: LayoutBuilder(
        builder: (context, constraints) => Image.file(
          File(path),
          width: constraints.maxWidth,
          height: constraints.maxHeight,
          cacheWidth: (constraints.maxWidth * MediaQuery.devicePixelRatioOf(context)).ceil(),
          fit: BoxFit.cover,
          opacity: opacity == 1 ? null : AlwaysStoppedAnimation(opacity),
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => ColoredBox(
            color: scheme.surfaceContainerHighest,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xs),
                child: Text(
                  'This photo is no longer on the phone.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One photo on the whole page; swipe for the next one, pinch to zoom.
class _Viewer extends StatefulWidget {
  const _Viewer({required this.photos, required this.first});

  final List<ProgressPhotoEntity> photos;
  final int first;

  @override
  State<_Viewer> createState() => _ViewerState();
}

class _ViewerState extends State<_Viewer> {
  late final _pages = PageController(initialPage: widget.first);
  late int _index = widget.first;
  bool _isZoomed = false;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(formatDay(_dayOfPhoto(widget.photos[_index])))),
    body: SafeArea(
      child: PageView.builder(
        controller: _pages,
        // Zoomed in, a finger moves the photo.
        physics: _isZoomed ? const NeverScrollableScrollPhysics() : null,
        itemCount: widget.photos.length,
        onPageChanged: (index) => setState(() => _index = index),
        itemBuilder: (_, i) => _ZoomablePhoto(
          path: widget.photos[i].filePath,
          onZoom: (isZoomed) {
            if (isZoomed != _isZoomed) setState(() => _isZoomed = isZoomed);
          },
        ),
      ),
    ),
  );
}

class _ZoomablePhoto extends StatefulWidget {
  const _ZoomablePhoto({required this.path, required this.onZoom});

  final String path;
  final ValueChanged<bool> onZoom;

  @override
  State<_ZoomablePhoto> createState() => _ZoomablePhotoState();
}

class _ZoomablePhotoState extends State<_ZoomablePhoto> {
  final _zoom = TransformationController();

  @override
  void dispose() {
    _zoom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => InteractiveViewer(
    transformationController: _zoom,
    maxScale: 5,
    onInteractionEnd: (_) => widget.onZoom(_zoom.value.getMaxScaleOnAxis() > 1.01),
    child: Center(
      child: Image.file(
        File(widget.path),
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => const Text('This photo is no longer on the phone.'),
      ),
    ),
  );
}
