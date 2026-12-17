import 'package:flutter/material.dart';

import '../../theme.dart';
import 'app_skeleton.dart';

/// Accessible metric tile replacing the old `MetricTile`.
///
/// - The dead `Icons.more_horiz` affordance is gone (audit issue #10).
/// - While loading, the value and footnote become labelled skeletons instead
///   of a misleading "0" (audit issue #14).
/// - The whole tile is a semantic group so screen readers announce the
///   label, value and footnote together.
class AppMetricTile extends StatelessWidget {
  const AppMetricTile({
    super.key,
    required this.label,
    required this.value,
    required this.footnote,
    required this.icon,
    required this.color,
    this.loading = false,
  });

  final String label;
  final String value;
  final String footnote;
  final IconData icon;
  final Color color;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Semantics(
      container: true,
      label: loading
          ? '$label: loading'
          : '$label: $value. $footnote',
      child: Panel(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: .12),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(height: 13),
          if (loading)
            AppSkeleton(width: 72, height: 22)
          else
            Text(value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800, letterSpacing: -.4)),
          const SizedBox(height: 3),
          Text(label, style: theme.bodySmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          if (loading)
            AppSkeleton(width: 96, height: 12)
          else
            Text(footnote,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.labelSmall),
        ]),
      ),
    );
  }
}
