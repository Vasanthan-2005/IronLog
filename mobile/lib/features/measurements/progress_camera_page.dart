import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';

/// The photo that was taken; without one, the camera could not be used.
typedef CameraResult = ({XFile? photo});

/// The camera with an older photo shining through, to stand in the same place again.
class ProgressCameraPage extends StatefulWidget {
  const ProgressCameraPage({super.key, required this.camera, this.ghostPath});

  final CameraDescription camera;
  final String? ghostPath;

  @override
  State<ProgressCameraPage> createState() => _ProgressCameraPageState();
}

class _ProgressCameraPageState extends State<ProgressCameraPage> {
  CameraController? _controller;
  late final AppLifecycleListener _lifecycle;
  bool _showsGhost = true;
  bool _isTaking = false;

  @override
  void initState() {
    super.initState();
    // Another app may need the camera while this one is in the background.
    _lifecycle = AppLifecycleListener(onInactive: _release, onResume: () => unawaited(_open()));
    unawaited(_open());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    unawaited(_controller?.dispose());
    super.dispose();
  }

  Future<void> _open() async {
    if (_controller != null) return;
    final controller = _controller = CameraController(widget.camera, ResolutionPreset.high, enableAudio: false);
    try {
      await controller.initialize();
      if (mounted) setState(() {});
    } on CameraException {
      if (mounted) Navigator.of(context).pop((photo: null));
    }
  }

  void _release() {
    final controller = _controller;
    // While it still opens, the question for permission makes the app inactive.
    if (controller == null || !controller.value.isInitialized || _isTaking) return;
    setState(() => _controller = null);
    unawaited(controller.dispose());
  }

  Future<void> _take(CameraController controller) async {
    if (_isTaking) return;
    setState(() => _isTaking = true);
    try {
      final photo = await controller.takePicture();
      if (mounted) Navigator.of(context).pop((photo: photo));
    } on CameraException {
      if (!mounted) return;
      setState(() => _isTaking = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('The photo could not be taken. Please try again.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final ghost = widget.ghostPath;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Take Photo'),
        actions: [
          if (ghost != null)
            TextButton(
              onPressed: () => setState(() => _showsGhost = !_showsGhost),
              child: Text(_showsGhost ? 'Hide Last Photo' : 'Show Last Photo'),
            ),
        ],
      ),
      body: SafeArea(
        child: controller == null || !controller.value.isInitialized
            ? const AppLoadingIndicator()
            : Column(
                children: [
                  Expanded(
                    // Keeps the shape of the camera picture.
                    child: Center(
                      child: CameraPreview(
                        controller,
                        child: ghost == null || !_showsGhost
                            ? null
                            : IgnorePointer(
                                child: Image.file(
                                  File(ghost),
                                  fit: BoxFit.cover,
                                  opacity: const AlwaysStoppedAnimation(0.3),
                                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                                ),
                              ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: FloatingActionButton.large(
                      tooltip: 'Take Photo',
                      onPressed: _isTaking ? null : () => _take(controller),
                      child: const Icon(Icons.photo_camera_rounded),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
