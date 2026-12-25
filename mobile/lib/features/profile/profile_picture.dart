import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/features/settings/settings_widgets.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// The picture of whoever is signed in. It stays on this phone, one for each account.
final profilePictureProvider = AsyncNotifierProvider<ProfilePicture, File?>(ProfilePicture.new);

class ProfilePicture extends AsyncNotifier<File?> {
  /// Owner of a picture that was chosen before signing in.
  static const _nobody = 'local';

  String _owner = _nobody;

  @override
  Future<File?> build() async {
    _owner = ref.watch(currentUserIdProvider) ?? _nobody;
    try {
      final mine = await _picturesOf(_owner);
      if (mine.isNotEmpty) return mine.last;
      // Someone who signs in now keeps the picture chosen before.
      final before = await _picturesOf(_nobody);
      return before.isEmpty ? null : await before.last.rename(await _newPath());
    } catch (_) {
      return null; // The initials do as well.
    }
  }

  Future<Directory> _folder() async =>
      Directory(p.join((await getApplicationDocumentsDirectory()).path, 'profile_picture'));

  /// A new name each time, or the old picture would still be shown from memory.
  Future<String> _newPath() async {
    final folder = await (await _folder()).create(recursive: true);
    return p.join(folder.path, '${_owner}__${DateTime.now().millisecondsSinceEpoch}.jpg');
  }

  Future<List<File>> _picturesOf(String owner) async {
    final folder = await _folder();
    if (!await folder.exists()) return const [];
    final files = await folder
        .list()
        .where((entry) => entry is File && p.basename(entry.path).startsWith('${owner}__'))
        .cast<File>()
        .toList();
    return files..sort((a, b) => a.path.compareTo(b.path));
  }

  Future<void> choose(XFile picture) async {
    final before = await _picturesOf(_owner);
    final file = await File(picture.path).copy(await _newPath());
    state = AsyncData(file);
    await _delete(before);
  }

  Future<void> remove() async {
    final before = await _picturesOf(_owner);
    state = const AsyncData(null);
    await _delete(before);
  }

  Future<void> _delete(List<File> files) async {
    for (final file in files) {
      await file.delete();
    }
  }
}

/// The picture, or the initials without one.
class ProfileAvatar extends ConsumerWidget {
  const ProfileAvatar({super.key, required this.name, this.radius = 20});

  final String name;
  final double radius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final picture = ref.watch(profilePictureProvider).value;
    final initials = NameAvatar(name: name, radius: radius);
    if (picture == null) return initials;
    final size = radius * 2;
    return ClipOval(
      child: Image.file(
        picture,
        width: size,
        height: size,
        fit: BoxFit.cover,
        cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(),
        errorBuilder: (_, _, _) => initials,
        excludeFromSemantics: true,
      ),
    );
  }
}

/// Takes, chooses or removes the picture.
Future<void> changeProfilePicture(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.of(context);
  final picture = ref.read(profilePictureProvider.notifier);
  final hasPicture = ref.read(profilePictureProvider).value != null;
  final choice = await AppBottomSheet.show<_PictureChoice>(
    context: context,
    title: 'Profile Picture',
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final choice in _PictureChoice.values)
          if (choice != _PictureChoice.remove || hasPicture)
            AppRow(
              icon: choice.icon,
              title: choice.label,
              showsChevron: false,
              onTap: () => Navigator.of(context).pop(choice),
            ),
      ],
    ),
  );
  if (choice == null) return;
  try {
    if (choice == _PictureChoice.remove) return await picture.remove();
    final chosen = await ImagePicker().pickImage(
      source: choice == _PictureChoice.camera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 720,
      maxHeight: 720,
      imageQuality: 88,
    );
    if (chosen != null) await picture.choose(chosen);
  } catch (e, stack) {
    FlutterError.reportError(FlutterErrorDetails(exception: e, stack: stack, library: 'photos'));
    messenger.showSnackBar(
      const SnackBar(
        content: Text('The picture could not be changed. Check that IronLog may use the camera and photos.'),
      ),
    );
  }
}

enum _PictureChoice {
  camera('Take a Photo', Icons.photo_camera_outlined),
  gallery('Choose a Photo', Icons.photo_library_outlined),
  remove('Remove Picture', Icons.delete_outline_rounded);

  const _PictureChoice(this.label, this.icon);
  final String label;
  final IconData icon;
}
