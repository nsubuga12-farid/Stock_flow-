import 'package:flutter/material.dart';

import '../../theme.dart';
import 'app_focus.dart';

/// Shared dashboard header for USER and ADMIN roles (audit issue #13).
///
/// Both roles get the same brand mark, title/subtitle typography, theme
/// toggle, sign-out control and notification bell. Previously the user
/// dashboard used a custom [SignOutButton] plus a notification tile while
/// the admin dashboard used a different sign-out icon button and no bell.
class AppHeader extends StatelessWidget {
  const AppHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.onToggleTheme,
    this.isDark = false,
    this.onSignOut,
    this.notificationCount = 0,
    this.onNotifications,
  });

  final String title;
  final String subtitle;
  final VoidCallback? onToggleTheme;
  final bool isDark;
  final VoidCallback? onSignOut;
  final int notificationCount;
  final VoidCallback? onNotifications;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(children: [
      const BrandMark(),
      const SizedBox(width: 11),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: text.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900, letterSpacing: 1.1)),
            Text(subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.labelSmall?.copyWith(
                    color: AppColors.blue, fontWeight: FontWeight.w800)),
          ],
        ),
      ),
      if (onToggleTheme != null)
        IconButton(
          tooltip: isDark ? 'Switch to light theme' : 'Switch to dark theme',
          onPressed: onToggleTheme,
          icon: Icon(isDark
              ? Icons.light_mode_rounded
              : Icons.dark_mode_outlined),
        ),
      if (onSignOut != null)
        IconButton(
          tooltip: 'Sign out',
          onPressed: onSignOut,
          icon: const Icon(Icons.logout_rounded),
        ),
      if (onNotifications != null)
        _NotificationBell(count: notificationCount, onTap: onNotifications!),
    ]);
  }
}

class _NotificationBell extends StatelessWidget {
  const _NotificationBell({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppTappable(
        label: count > 0
            ? '$count inventory alerts. Open alerts'
            : 'No inventory alerts. Open alerts',
        hint: 'Go to the Alerts tab',
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Stack(clipBehavior: Clip.none, children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: surfaceOf(context),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: inputBorderOf(context)),
            ),
            child: const Icon(Icons.notifications_none_rounded, size: 21),
          ),
          if (count > 0)
            Positioned(
              right: -2,
              top: -3,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(
                    color: AppColors.error, shape: BoxShape.circle),
                child: Text('$count',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w900)),
              ),
            ),
        ]),
      );
}
