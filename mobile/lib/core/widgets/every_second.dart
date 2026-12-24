import 'dart:async';

import 'package:flutter/widgets.dart';

/// Builds again every second, but only while it is on the screen: not below another page.
class EverySecond extends StatefulWidget {
  const EverySecond({super.key, required this.builder});

  final Widget Function(BuildContext context, int nowMs) builder;

  @override
  State<EverySecond> createState() => _EverySecondState();
}

class _EverySecondState extends State<EverySecond> {
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isVisible = TickerMode.valuesOf(context).enabled;
    if (isVisible == (_timer != null)) return;
    _timer?.cancel();
    _timer = isVisible ? Timer.periodic(const Duration(seconds: 1), (_) => setState(() {})) : null;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, DateTime.now().toUtc().millisecondsSinceEpoch);
}
