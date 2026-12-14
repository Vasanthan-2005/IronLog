import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';

class PrCelebrationPayload {
  const PrCelebrationPayload({
    required this.exerciseName,
    required this.recordTypeLabel,
    required this.valueLabel,
    required this.dedupKey,
  });

  final String exerciseName;
  final String recordTypeLabel;
  final String valueLabel;
  final String dedupKey;
}

/// Full-screen 3-second Personal Record celebration overlay with burst glow,
/// trophy animation, and floating golden particles.
class PrCelebrationOverlay extends StatefulWidget {
  const PrCelebrationOverlay({
    super.key,
    required this.payload,
    required this.onDismissed,
    this.duration = const Duration(seconds: 3),
  });

  final PrCelebrationPayload payload;
  final VoidCallback onDismissed;
  final Duration duration;

  @override
  State<PrCelebrationOverlay> createState() => _PrCelebrationOverlayState();
}

class _PrCelebrationOverlayState extends State<PrCelebrationOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _entranceCtrl;
  late final AnimationController _particleCtrl;
  Timer? _autoDismissTimer;
  bool _dismissed = false;

  @override
  void initState() {
    super.initState();
    _entranceCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    )..forward();
    _particleCtrl = AnimationController(
      vsync: this,
      duration: widget.duration,
    )..forward();
    _autoDismissTimer = Timer(widget.duration, _finish);
  }

  void _finish() {
    if (_dismissed || !mounted) return;
    _dismissed = true;
    widget.onDismissed();
  }

  @override
  void dispose() {
    _autoDismissTimer?.cancel();
    _entranceCtrl.dispose();
    _particleCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Positioned.fill(
      child: IgnorePointer(
        ignoring: true,
        child: FadeTransition(
          opacity: CurvedAnimation(
            parent: _entranceCtrl,
            curve: Curves.easeOut,
          ),
          child: Container(
            color: Colors.black.withValues(alpha: 0.56),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: _particleCtrl,
                    builder: (_, _) => CustomPaint(
                      painter: _PrBurstPainter(
                        progress: _particleCtrl.value,
                        primaryColor: scheme.primary,
                      ),
                    ),
                  ),
                ),
                ScaleTransition(
                  scale: Tween<double>(begin: 0.72, end: 1.0).animate(
                    CurvedAnimation(
                      parent: _entranceCtrl,
                      curve: Curves.elasticOut,
                    ),
                  ),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                    padding: const EdgeInsets.fromLTRB(26, 28, 26, 22),
                    constraints: const BoxConstraints(maxWidth: 360),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.xl),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF1F1612), Color(0xFF0E121B)],
                      ),
                      border: Border.all(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.75),
                        width: 1.8,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFF59E0B).withValues(alpha: 0.35),
                          blurRadius: 34,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 78,
                          height: 78,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const RadialGradient(
                              colors: [
                                Color(0xFFFDE047),
                                Color(0xFFF59E0B),
                                Color(0xFFB45309),
                              ],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFFF59E0B).withValues(alpha: 0.48),
                                blurRadius: 22,
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.emoji_events_rounded,
                            size: 42,
                            color: Color(0xFF1F1612),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF59E0B).withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: const Color(0xFFF59E0B).withValues(alpha: 0.45),
                            ),
                          ),
                          child: Text(
                            widget.payload.recordTypeLabel.toUpperCase(),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: const Color(0xFFFCD34D),
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          'New Personal Record!',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Achieved on ${widget.payload.exerciseName}',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: Colors.white70,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          widget.payload.valueLabel,
                          textAlign: TextAlign.center,
                          style: AppTypography.metric(context, size: 28).copyWith(
                            color: const Color(0xFFFBBF24),
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: AnimatedBuilder(
                            animation: _particleCtrl,
                            builder: (_, _) => LinearProgressIndicator(
                              value: 1.0 - _particleCtrl.value,
                              minHeight: 4,
                              backgroundColor: Colors.white12,
                              color: const Color(0xFFF59E0B),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PrBurstPainter extends CustomPainter {
  _PrBurstPainter({
    required this.progress,
    required this.primaryColor,
  });

  final double progress;
  final Color primaryColor;

  static const _colors = [
    Color(0xFFFBBF24),
    Color(0xFFF97316),
    Color(0xFFEF4444),
    Color(0xFFFDE047),
    Color(0xFFFB923C),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final ringRadius = (size.shortestSide * 0.48) * Curves.easeOut.transform(progress);
    final ringAlpha = (1.0 - progress).clamp(0.0, 1.0) * 0.45;
    if (ringAlpha > 0.01) {
      final ringPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0
        ..color = const Color(0xFFFBBF24).withValues(alpha: ringAlpha);
      canvas.drawCircle(center, ringRadius, ringPaint);
    }

    const particleCount = 26;
    final fade = progress < 0.72
        ? 1.0
        : ((1.0 - progress) / 0.28).clamp(0.0, 1.0);
    for (var i = 0; i < particleCount; i++) {
      final angle = (2 * math.pi * i / particleCount) + (i.isEven ? 0.08 : -0.05);
      final speed = 110.0 + (i % 5) * 34.0;
      final dist = Curves.easeOutCubic.transform(progress) * speed;
      final gravityY = progress * progress * 46.0;
      final dx = center.dx + math.cos(angle) * dist;
      final dy = center.dy + math.sin(angle) * dist + gravityY;
      final col = i % 6 == 0 ? primaryColor : _colors[i % _colors.length];
      final paint = Paint()..color = col.withValues(alpha: fade * 0.92);
      final radius = (3.0 + (i % 3) * 1.4) * (1.0 - progress * 0.35);
      canvas.drawCircle(Offset(dx, dy), radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _PrBurstPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
