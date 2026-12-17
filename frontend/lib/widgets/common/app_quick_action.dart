import 'package:flutter/material.dart';

import '../../theme.dart';
import 'app_focus.dart';

/// Keyboard- and screen-reader-accessible replacement for the duplicated
/// `InkWell`-based quick-action tiles on both dashboards.
class AppQuickAction extends StatelessWidget {
  const AppQuickAction({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => AppTappable(
        label: label,
        hint: 'Open $label',
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Panel(
          padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 4),
          child: Column(children: [
            Icon(icon, color: color, size: 21),
            const SizedBox(height: 7),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context)
                    .textTheme
                    .labelSmall
                    ?.copyWith(fontWeight: FontWeight.w700)),
          ]),
        ),
      );
}
