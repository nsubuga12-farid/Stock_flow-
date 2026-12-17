import 'package:flutter/material.dart';

import '../../theme.dart';

/// The pill tone. [AppStatusTone.danger] maps to the accessible error token,
/// etc. Every foreground is 4.5:1+ on its own tinted surface in both themes.
enum AppStatusTone { success, warning, danger, info, primary, neutral }

/// Single source of truth for inventory status wording across the app.
/// Cards, the detail sheet, Alerts and the sync centre all use this map.
String stockStatusLabel(String status, {bool compact = false}) => switch (status) {
      'out' => compact ? 'OUT' : 'OUT OF STOCK',
      'low' => compact ? 'LOW' : 'LOW STOCK',
      _ => compact ? 'OK' : 'HEALTHY',
    };

AppTone _toTone(AppStatusTone tone) => switch (tone) {
      AppStatusTone.success => AppTone.success,
      AppStatusTone.warning => AppTone.warning,
      AppStatusTone.danger => AppTone.error,
      AppStatusTone.info => AppTone.info,
      AppStatusTone.primary => AppTone.primary,
      AppStatusTone.neutral => AppTone.neutral,
    };

/// Accessible replacement for the old 10px, opacity-blended `StatusPill`.
///
/// - Foreground comes from [statusForeground] (4.5:1+).
/// - Background is a tint of the same token, brightness-aware.
/// - Minimum font size is 12px and scales with the OS text scaler.
/// - The wording is always present, so status is never carried by colour alone.
class AppStatusPill extends StatelessWidget {
  const AppStatusPill({
    super.key,
    required this.label,
    this.tone = AppStatusTone.neutral,
    this.icon,
    this.semanticsLabel,
  });

  final String label;
  final AppStatusTone tone;
  final IconData? icon;

  /// Optional override for screen readers, e.g. "Stock out: 0 units left".
  final String? semanticsLabel;

  /// Maps an inventory status string to a pill with an explicit text label.
  factory AppStatusPill.stock(String status, {bool compact = false}) {
    final tone = switch (status) {
      'out' => AppStatusTone.danger,
      'low' => AppStatusTone.warning,
      _ => AppStatusTone.success,
    };
    return AppStatusPill(
      label: stockStatusLabel(status, compact: compact),
      tone: tone,
      semanticsLabel: 'Stock status: ${stockStatusLabel(status)}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final mapped = _toTone(tone);
    final foreground = statusForeground(mapped, brightness);
    final surface = statusSurface(mapped, brightness);

    return Semantics(
      label: semanticsLabel ?? label,
      container: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: foreground),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                color: foreground,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
