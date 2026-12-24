import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:ironlog/core/theme/app_tokens.dart';

/// The logo with the name of the app.
class AppMark extends StatelessWidget {
  const AppMark({super.key, this.size = 44, this.isStacked = false});

  final double size;

  /// The name below the logo.
  final bool isStacked;

  @override
  Widget build(BuildContext context) => Flex(
    direction: isStacked ? Axis.vertical : Axis.horizontal,
    mainAxisSize: MainAxisSize.min,
    children: [
      SvgPicture.asset('assets/branding/ironlog_logo.svg', width: size, height: size, excludeFromSemantics: true),
      SizedBox.square(dimension: size * 0.26),
      Text(
        'IRONLOG',
        style: Theme.of(
          context,
        ).textTheme.headlineMedium!.copyWith(fontSize: size * 0.5, letterSpacing: 1.6, fontWeight: FontWeight.w800),
      ),
    ],
  );
}

class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    required this.label,
    this.helper,
    this.isNew = false,
    this.enabled = true,
    this.textInputAction,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final String? helper;

  /// For a password that is chosen here, so that password managers offer to save it.
  final bool isNew;
  final bool enabled;
  final TextInputAction? textInputAction;
  final VoidCallback? onSubmitted;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _isHidden = true;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: widget.controller,
    obscureText: _isHidden,
    enabled: widget.enabled,
    autofillHints: [widget.isNew ? AutofillHints.newPassword : AutofillHints.password],
    textInputAction: widget.textInputAction,
    onFieldSubmitted: widget.onSubmitted == null ? null : (_) => widget.onSubmitted!(),
    decoration: InputDecoration(
      labelText: widget.label,
      helperText: widget.helper,
      helperMaxLines: 2,
      suffixIcon: IconButton(
        tooltip: _isHidden ? 'Show the password' : 'Hide the password',
        onPressed: () => setState(() => _isHidden = !_isHidden),
        icon: Icon(_isHidden ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 20),
      ),
    ),
  );
}

enum NoticeKind { info, success, error }

/// A short message inside a form.
class FormNotice extends StatelessWidget {
  const FormNotice(this.text, {super.key, this.kind = NoticeKind.info});

  final String text;
  final NoticeKind kind;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final (icon, color) = switch (kind) {
      NoticeKind.info => (Icons.info_outline_rounded, scheme.onSurfaceVariant),
      NoticeKind.success => (Icons.check_circle_outline_rounded, AppColors.success),
      NoticeKind.error => (Icons.error_outline_rounded, scheme.error),
    };
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(text, style: theme.textTheme.bodySmall!.copyWith(color: scheme.onSurface)),
            ),
          ],
        ),
      ),
    );
  }
}
