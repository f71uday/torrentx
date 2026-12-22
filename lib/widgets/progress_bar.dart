import 'package:flutter/material.dart';

class TorrentProgressBar extends StatelessWidget {
  final double progress; // 0.0 to 1.0
  final Color color;
  final double height;
  final bool animated;

  const TorrentProgressBar({
    super.key,
    required this.progress,
    required this.color,
    this.height = 6,
    this.animated = true,
  });

  @override
  Widget build(BuildContext context) {
    final clamped = progress.clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: Stack(
        children: [
          Container(
            height: height,
            width: double.infinity,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(height),
            ),
          ),
          if (animated)
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: clamped),
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOut,
              builder: (context, value, _) {
                return FractionallySizedBox(
                  widthFactor: value,
                  child: _ProgressFill(color: color, height: height),
                );
              },
            )
          else
            FractionallySizedBox(
              widthFactor: clamped,
              child: _ProgressFill(color: color, height: height),
            ),
        ],
      ),
    );
  }
}

class _ProgressFill extends StatelessWidget {
  final Color color;
  final double height;

  const _ProgressFill({required this.color, required this.height});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(height),
        gradient: LinearGradient(
          colors: [color.withValues(alpha: 0.85), color],
        ),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.35),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
    );
  }
}
