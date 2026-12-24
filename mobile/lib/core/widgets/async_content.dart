import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ironlog/core/widgets/app_feedback.dart';

/// Shows something that is loaded. While the next value is on its way the last one stays, so
/// that choosing another period or month does not blink.
class AsyncContent<T extends Object> extends StatefulWidget {
  const AsyncContent({
    super.key,
    required this.value,
    required this.builder,
    this.onRetry,
    this.loading,
    this.errorBuilder,
    this.errorMessage = 'This could not be loaded.',
  });

  final AsyncValue<T> value;
  final Widget Function(BuildContext context, T value) builder;
  final VoidCallback? onRetry;
  final Widget? loading;

  /// Instead of the usual message, where a whole page is missing.
  final WidgetBuilder? errorBuilder;
  final String errorMessage;

  @override
  State<AsyncContent<T>> createState() => _AsyncContentState<T>();
}

class _AsyncContentState<T extends Object> extends State<AsyncContent<T>> {
  T? _last;

  @override
  Widget build(BuildContext context) {
    final value = widget.value;
    if (value.value case final T loaded) _last = loaded;
    if (value.hasError && !value.isLoading && !value.hasValue) {
      if (widget.errorBuilder case final builder?) return builder(context);
      return AppErrorView(message: widget.errorMessage, onRetry: widget.onRetry);
    }
    return switch (_last) {
      final T shown => widget.builder(context, shown),
      _ => widget.loading ?? const AppLoadingIndicator(),
    };
  }
}
