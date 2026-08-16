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
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: Stack(
        children: [
          // Track
          Container(
            height: height,
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              borderRadius: BorderRadius.circular(height),
            ),
          ),
          // Fill
          FractionallySizedBox(
            widthFactor: progress.clamp(0.0, 1.0),
            child: animated
                ? TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: progress.clamp(0.0, 1.0)),
                    duration: const Duration(milliseconds: 400),
                    curve: Curves.easeOut,
                    builder: (context, value, child) {
                      return _ProgressFill(
                        color: color,
                        height: height,
                        progress: value,
                      );
                    },
                  )
                : _ProgressFill(color: color, height: height, progress: progress),
          ),
        ],
      ),
    );
  }
}

class _ProgressFill extends StatelessWidget {
  final Color color;
  final double height;
  final double progress;

  const _ProgressFill({
    required this.color,
    required this.height,
    required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(height),
        gradient: LinearGradient(
          colors: [
            color.withOpacity(0.9),
            color,
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.4),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
    );
  }
}
