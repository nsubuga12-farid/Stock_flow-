import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme.dart';

/// Shimmer placeholder for loading content.
///
/// Replaces bare spinners and misleading zero-valued metrics. Excluded from
/// semantics so screen readers do not announce meaningless shimmer blocks;
/// wrap a group of them with [Semantics(label: 'Loading inventory…')].
class AppSkeleton extends StatefulWidget {
  const AppSkeleton({
    super.key,
    this.width,
    this.height = 14,
    this.borderRadius = const BorderRadius.all(Radius.circular(8)),
    this.animate = true,
    this.base,
    this.highlight,
  });

  /// `null` expands to the available width — useful for text lines.
  final double? width;
  final double height;
  final BorderRadiusGeometry borderRadius;
  final bool animate;

  /// Overrides for dark/coloured surfaces (e.g. the navy gradient cards).
  final Color? base;
  final Color? highlight;

  factory AppSkeleton.line({double width = double.infinity, double height = 14}) =>
      AppSkeleton(width: width, height: height);

  @override
  State<AppSkeleton> createState() => _AppSkeletonState();
}

class _AppSkeletonState extends State<AppSkeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant AppSkeleton oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncAnimation();
  }

  void _syncAnimation() {
    // Inherited widgets such as MediaQuery must be read after initState.
    final shouldAnimate =
        widget.animate && !MediaQuery.disableAnimationsOf(context);
    if (shouldAnimate) {
      if (!_controller.isAnimating) _controller.repeat();
    } else if (_controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final base = widget.base ??
        (dark ? AppColors.skeletonBaseDark : AppColors.skeletonBaseLight);
    final highlight = widget.highlight ??
        (dark ? AppColors.skeletonHighlightDark : AppColors.skeletonHighlightLight);

    return Semantics(
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = math.sin(_controller.value * 2 * math.pi) * 0.5 + 0.5;
          return Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              color: Color.lerp(base, highlight, t),
              borderRadius: widget.borderRadius,
            ),
          );
        },
      ),
    );
  }
}
