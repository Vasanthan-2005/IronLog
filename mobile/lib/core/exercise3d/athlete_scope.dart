import 'package:flutter/widgets.dart';

/// Tells all exercise pictures and demonstrations below it which athlete to show.
class AthleteScope extends InheritedWidget {
  const AthleteScope({super.key, required this.bodyModel, required super.child});

  /// 'male' or 'female', from the user's profile.
  final String bodyModel;

  static String of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AthleteScope>()?.bodyModel ?? 'male';

  @override
  bool updateShouldNotify(AthleteScope oldWidget) => oldWidget.bodyModel != bodyModel;
}
