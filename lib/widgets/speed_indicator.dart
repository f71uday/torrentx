import 'package:flutter/material.dart';
import '../core/constants.dart';
import '../utils/formatter.dart';

class SpeedIndicator extends StatelessWidget {
  final int downloadRate;
  final int uploadRate;
  final bool compact;

  const SpeedIndicator({
    super.key,
    required this.downloadRate,
    required this.uploadRate,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final tx = context.tx;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _SpeedChip(
          icon: Icons.arrow_downward_rounded,
          value: Formatter.formatSpeed(downloadRate),
          color: tx.download,
          compact: compact,
        ),
        SizedBox(width: compact ? 8 : 12),
        _SpeedChip(
          icon: Icons.arrow_upward_rounded,
          value: Formatter.formatSpeed(uploadRate),
          color: tx.upload,
          compact: compact,
        ),
      ],
    );
  }
}

class _SpeedChip extends StatelessWidget {
  final IconData icon;
  final String value;
  final Color color;
  final bool compact;

  const _SpeedChip({
    required this.icon,
    required this.value,
    required this.color,
    required this.compact,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: compact ? 12 : 14, color: color),
        const SizedBox(width: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: compact ? 11 : 12,
            color: color,
            fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
