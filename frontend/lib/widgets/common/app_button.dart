import 'package:flutter/material.dart';

import '../../theme.dart';

enum AppButtonVariant { filled, tonal, outlined, text, destructive }

ButtonStyle _filledStyle({Color? background, Color? foreground, required Color focus}) =>
    ButtonStyle(
      minimumSize: WidgetStateProperty.all(const Size(64, 48)),
      side: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.focused)
              ? BorderSide(color: focus, width: 2.5)
              : BorderSide.none),
      backgroundColor: background == null
          ? null
          : WidgetStateProperty.resolveWith((states) =>
              states.contains(WidgetState.disabled)
                  ? background.withValues(alpha: .5)
                  : background),
      foregroundColor: foreground == null ? null : WidgetStateProperty.all(foreground),
      shape: WidgetStateProperty.all(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );

ButtonStyle _outlinedStyle({required Color focus, required Color border}) =>
    ButtonStyle(
      minimumSize: WidgetStateProperty.all(const Size(64, 48)),
      side: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.focused)
              ? BorderSide(color: focus, width: 2.5)
              : BorderSide(color: border, width: 1.2)),
      shape: WidgetStateProperty.all(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );

/// Accessible button built on Material buttons, so keyboard activation
/// (Enter/Space), semantics and focus traversal come for free.
///
/// Adds a 48px minimum target, an explicit visible focus ring, a 14px label
/// (no 9–12px micro-labels), a stable loading state, and a destructive
/// variant that uses the WCAG-compliant error token.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    this.onPressed,
    this.variant = AppButtonVariant.filled,
    this.icon,
    this.loading = false,
    this.focusNode,
    this.autofocus = false,
    this.semanticsLabel,
    this.expanded = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final IconData? icon;
  final bool loading;
  final FocusNode? focusNode;
  final bool autofocus;
  final String? semanticsLabel;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    final action = enabled ? onPressed : null;
    final scheme = Theme.of(context).colorScheme;
    final focus = focusOf(context);

    final destructive = variant == AppButtonVariant.destructive;
    final filled = _filledStyle(
      background: destructive ? scheme.error : null,
      foreground: destructive ? scheme.onError : null,
      focus: focus,
    );
    final outlined = _outlinedStyle(focus: focus, border: inputBorderOf(context));

    final child = loading
        ? SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              color: destructive ? scheme.onError : scheme.onPrimary,
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(label,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w700)),
              ),
            ],
          );

    final Widget button = switch (variant) {
      AppButtonVariant.filled => FilledButton(
          onPressed: action,
          focusNode: focusNode,
          autofocus: autofocus,
          style: filled,
          child: child,
        ),
      AppButtonVariant.tonal => FilledButton.tonal(
          onPressed: action,
          focusNode: focusNode,
          autofocus: autofocus,
          style: filled,
          child: child,
        ),
      AppButtonVariant.destructive => FilledButton(
          onPressed: action,
          focusNode: focusNode,
          autofocus: autofocus,
          style: filled,
          child: child,
        ),
      AppButtonVariant.outlined => OutlinedButton(
          onPressed: action,
          focusNode: focusNode,
          autofocus: autofocus,
          style: outlined,
          child: child,
        ),
      AppButtonVariant.text => TextButton(
          onPressed: action,
          focusNode: focusNode,
          autofocus: autofocus,
          child: child,
        ),
    };

    Widget result = semanticsLabel == null
        ? button
        : Semantics(label: semanticsLabel, child: button);
    if (expanded) result = SizedBox(width: double.infinity, child: result);
    return result;
  }
}
