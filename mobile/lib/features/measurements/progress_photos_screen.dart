import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/measurement_models.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

class ProgressPhotosScreen extends ConsumerStatefulWidget {
  const ProgressPhotosScreen({super.key});

  @override
  ConsumerState<ProgressPhotosScreen> createState() =>
      _ProgressPhotosScreenState();
}

class _ProgressPhotosScreenState extends ConsumerState<ProgressPhotosScreen> {
  final _picker = ImagePicker();
  String _pose = 'front';
  ProgressPhotoEntity? _beforePhoto;
  ProgressPhotoEntity? _afterPhoto;
  bool _overlayCompare = false;
  double _overlayOpacity = 0.5;

  Future<String> _saveIntoPrivateStorage(XFile file) async {
    final appDir = await getApplicationDocumentsDirectory();
    final photosDir = Directory(p.join(appDir.path, 'progress_photos'));
    if (!await photosDir.exists()) {
      await photosDir.create(recursive: true);
    }
    final ext = p.extension(file.path).isEmpty
        ? '.jpg'
        : p.extension(file.path);
    final destPath = p.join(photosDir.path, '${const Uuid().v4()}$ext');
    await File(file.path).copy(destPath);
    return destPath;
  }

  Future<void> _pickPhoto(ImageSource source, {String? replacePhotoId}) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 88,
        maxWidth: 2048,
        maxHeight: 2048,
      );
      if (picked == null) return;
      final storedPath = await _saveIntoPrivateStorage(picked);
      final repo = ref.read(measurementRepositoryProvider);

      if (replacePhotoId != null) {
        await repo.replacePhotoFile(
          photoId: replacePhotoId,
          newFilePath: storedPath,
        );
      } else {
        final now = DateTime.now().toUtc().millisecondsSinceEpoch;
        await repo.savePhoto(
          ProgressPhotoEntity(
            id: '',
            takenAtMs: now,
            poseCategory: _pose,
            filePath: storedPath,
            createdAtMs: now,
            updatedAtMs: now,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not capture/select photo: $e')),
      );
    }
  }

  Future<void> _openOverlayCamera({String? ghostFilePath}) async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        await _pickPhoto(ImageSource.camera);
        return;
      }
      if (!mounted) return;
      final captured = await Navigator.of(context).push<XFile?>(
        MaterialPageRoute(
          builder: (_) => _OverlayCameraPage(
            camera: cameras.first,
            ghostFilePath: ghostFilePath,
          ),
        ),
      );
      if (captured == null) return;
      final storedPath = await _saveIntoPrivateStorage(captured);
      final now = DateTime.now().toUtc().millisecondsSinceEpoch;
      await ref
          .read(measurementRepositoryProvider)
          .savePhoto(
            ProgressPhotoEntity(
              id: '',
              takenAtMs: now,
              poseCategory: _pose,
              filePath: storedPath,
              createdAtMs: now,
              updatedAtMs: now,
            ),
          );
    } catch (_) {
      await _pickPhoto(ImageSource.camera);
    }
  }

  @override
  Widget build(BuildContext context) {
    final photosAsync = ref.watch(progressPhotosProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Progress Photos')),
      body: SafeArea(
        child: photosAsync.when(
          loading: () => const AppLoadingIndicator(),
          error: (e, _) => AppErrorView(message: e.toString()),
          data: (photos) {
            return ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                Text(
                  'Stored privately on device only — never uploaded.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.xs,
                  children: ['front', 'side', 'back'].map((pose) {
                    return AppChip(
                      label: pose[0].toUpperCase() + pose.substring(1),
                      selected: _pose == pose,
                      onTap: () => setState(() => _pose = pose),
                    );
                  }).toList(),
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        label: 'Camera',
                        icon: Icons.camera_alt_outlined,
                        onPressed: () => _openOverlayCamera(
                          ghostFilePath: photos.isNotEmpty
                              ? photos.first.filePath
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: AppButton(
                        label: 'Gallery',
                        icon: Icons.photo_outlined,
                        variant: AppButtonVariant.secondary,
                        onPressed: () => _pickPhoto(ImageSource.gallery),
                      ),
                    ),
                  ],
                ),
                if (photos.length >= 2) ...[
                  const SizedBox(height: AppSpacing.lg),
                  AppSectionHeader(
                    title: 'Before & After Comparison',
                    actionLabel: _overlayCompare ? 'Side-by-Side' : 'Overlay',
                    onAction: () =>
                        setState(() => _overlayCompare = !_overlayCompare),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Builder(
                    builder: (_) {
                      final before = _beforePhoto ?? photos.last;
                      final after = _afterPhoto ?? photos.first;
                      return AppCard(
                        child: Column(
                          children: [
                            if (_overlayCompare) ...[
                              SizedBox(
                                height: 260,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    _SafePhotoView(filePath: before.filePath),
                                    Opacity(
                                      opacity: _overlayOpacity,
                                      child: _SafePhotoView(
                                        filePath: after.filePath,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Slider(
                                value: _overlayOpacity,
                                onChanged: (v) =>
                                    setState(() => _overlayOpacity = v),
                              ),
                            ] else
                              SizedBox(
                                height: 220,
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        children: [
                                          Expanded(
                                            child: _SafePhotoView(
                                              filePath: before.filePath,
                                            ),
                                          ),
                                          Text(
                                            'Before (${DateFormat.MMMd().format(DateTime.fromMillisecondsSinceEpoch(before.takenAtMs, isUtc: true).toLocal())})',
                                            style: theme.textTheme.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.xs),
                                    Expanded(
                                      child: Column(
                                        children: [
                                          Expanded(
                                            child: _SafePhotoView(
                                              filePath: after.filePath,
                                            ),
                                          ),
                                          Text(
                                            'After (${DateFormat.MMMd().format(DateTime.fromMillisecondsSinceEpoch(after.takenAtMs, isUtc: true).toLocal())})',
                                            style: theme.textTheme.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                AppSectionHeader(title: 'Photo History (${photos.length})'),
                const SizedBox(height: AppSpacing.xs),
                if (photos.isEmpty)
                  const AppEmptyState(
                    icon: Icons.photo_camera_outlined,
                    title: 'No Photos Yet',
                    message: 'Capture or import photos to track physique changes over time.',
                  )
                else
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: photos.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: AppSpacing.sm,
                          crossAxisSpacing: AppSpacing.sm,
                          childAspectRatio: 0.78,
                        ),
                    itemBuilder: (ctx, i) {
                      final photo = photos[i];
                      final dt = DateTime.fromMillisecondsSinceEpoch(
                        photo.takenAtMs,
                        isUtc: true,
                      ).toLocal();
                      return AppCard(
                        padding: const EdgeInsets.all(6),
                        child: Column(
                          children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  AppRadius.sm,
                                ),
                                child: _SafePhotoView(filePath: photo.filePath),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${DateFormat.MMMd().format(dt)} • ${photo.poseCategory}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelSmall,
                                  ),
                                ),
                                PopupMenuButton<String>(
                                  onSelected: (action) async {
                                    if (action == 'before') {
                                      setState(() => _beforePhoto = photo);
                                    } else if (action == 'after') {
                                      setState(() => _afterPhoto = photo);
                                    } else if (action == 'replace') {
                                      await _pickPhoto(
                                        ImageSource.gallery,
                                        replacePhotoId: photo.id,
                                      );
                                    } else if (action == 'delete') {
                                      await ref
                                          .read(measurementRepositoryProvider)
                                          .deletePhoto(photo.id);
                                    }
                                  },
                                  itemBuilder: (ctx) => [
                                    const PopupMenuItem(
                                      value: 'before',
                                      child: Text('Set as Before'),
                                    ),
                                    const PopupMenuItem(
                                      value: 'after',
                                      child: Text('Set as After'),
                                    ),
                                    const PopupMenuItem(
                                      value: 'replace',
                                      child: Text('Replace Image'),
                                    ),
                                    PopupMenuItem(
                                      value: 'delete',
                                      child: Text(
                                        'Delete Photo',
                                        style: TextStyle(
                                          color: Theme.of(ctx).colorScheme.error,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SafePhotoView extends StatelessWidget {
  const _SafePhotoView({required this.filePath});

  final String filePath;

  @override
  Widget build(BuildContext context) {
    final file = File(filePath);
    if (!file.existsSync()) {
      return Container(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        alignment: Alignment.center,
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.broken_image_outlined),
            SizedBox(height: 4),
            Text('Missing file', style: TextStyle(fontSize: 11)),
          ],
        ),
      );
    }
    return Image.file(file, fit: BoxFit.cover, width: double.infinity);
  }
}

class _OverlayCameraPage extends StatefulWidget {
  const _OverlayCameraPage({required this.camera, this.ghostFilePath});

  final CameraDescription camera;
  final String? ghostFilePath;

  @override
  State<_OverlayCameraPage> createState() => _OverlayCameraPageState();
}

class _OverlayCameraPageState extends State<_OverlayCameraPage> {
  late CameraController _controller;
  bool _ready = false;
  bool _showGhost = true;

  @override
  void initState() {
    super.initState();
    _controller = CameraController(widget.camera, ResolutionPreset.high);
    _controller.initialize().then((_) {
      if (mounted) setState(() => _ready = true);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Progress Capture'),
        actions: [
          if (widget.ghostFilePath != null)
            IconButton(
              icon: Icon(_showGhost ? Icons.layers : Icons.layers_clear),
              onPressed: () => setState(() => _showGhost = !_showGhost),
            ),
        ],
      ),
      body: !_ready
          ? const AppLoadingIndicator()
          : Stack(
              fit: StackFit.expand,
              children: [
                CameraPreview(_controller),
                if (_showGhost &&
                    widget.ghostFilePath != null &&
                    File(widget.ghostFilePath!).existsSync())
                  IgnorePointer(
                    child: Opacity(
                      opacity: 0.28,
                      child: Image.file(
                        File(widget.ghostFilePath!),
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                Positioned(
                  bottom: 24,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: FloatingActionButton.large(
                      onPressed: () async {
                        final file = await _controller.takePicture();
                        if (!context.mounted) return;
                        Navigator.of(context).pop(file);
                      },
                      child: const Icon(Icons.camera),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
