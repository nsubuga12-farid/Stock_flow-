import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme.dart';

/// Standard accessibility pattern for custom, tappable cards and actions that
/// are not Material buttons (product cards, quick-action tiles, custom rows...).
///
/// Provides:
/// - a semantic name/role so screen readers announce "button, <label>";
/// - a real [FocusNode] plus Enter / Space / Select keyboard activation;
/// - a visible focus ring (WCAG 2.4.7) while the control is focused;
/// - a hit area that can be padded to the 24x24 / 44x44 target minimum.
///
/// Use [AppButton] instead when the control is a conventional button.
class AppTappable extends StatefulWidget {
  const AppTappable({
    super.key,
    required this.child,
    required this.label,
    this.onTap,
    this.hint,
    this.focusNode,
    this.autofocus = false,
    this.borderRadius = const BorderRadius.all(Radius.circular(16)),
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final String label;
  final String? hint;
  final VoidCallback? onTap;

  /// Pass an externally owned node if the parent needs to request focus.
  final FocusNode? focusNode;
  final bool autofocus;
  final BorderRadiusGeometry borderRadius;
  final EdgeInsetsGeometry padding;

  @override
  State<AppTappable> createState() => _AppTappableState();
}

class _AppTappableState extends State<AppTappable> {
  late final FocusNode _node;
  late final bool _ownsNode;
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _ownsNode = widget.focusNode == null;
    _node = widget.focusNode ?? FocusNode();
    _node.addListener(_onFocusChanged);
  }

  void _onFocusChanged() {
    if (!mounted) return;
    setState(() => _focused = _node.hasFocus);
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent || event is KeyRepeatEvent) {
      final key = event.logicalKey;
      if (key == LogicalKeyboardKey.enter ||
          key == LogicalKeyboardKey.space ||
          key == LogicalKeyboardKey.select ||
          key == LogicalKeyboardKey.numpadEnter) {
        widget.onTap?.call();
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  @override
  void dispose() {
    _node.removeListener(_onFocusChanged);
    if (_ownsNode) _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return Semantics(
      button: enabled,
      enabled: enabled,
      label: widget.label,
      hint: widget.hint,
      child: Focus(
        focusNode: _node,
        autofocus: widget.autofocus && enabled,
        canRequestFocus: enabled,
        onKeyEvent: _handleKey,
        child: GestureDetector(
          onTap: widget.onTap,
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            padding: widget.padding,
            decoration: BoxDecoration(
              borderRadius: widget.borderRadius,
              border: _focused
                  ? Border.all(color: focusOf(context), width: 2.5)
                  : null,
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// Semantic wrapper for non-interactive containers (cards, grouped facts).
/// Gives screen readers a label without inventing a fake button.
class AppSemanticGroup extends StatelessWidget {
  const AppSemanticGroup({
    super.key,
    required this.label,
    required this.child,
  });

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        label: label,
        child: child,
      );
}
