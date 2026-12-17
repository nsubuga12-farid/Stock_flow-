import 'package:flutter/material.dart';

/// Closes the dialog with an optional result. Always use this instead of
/// `Navigator.pop` inside an [AppDialog]: the discard guard needs to know that
/// the close is intentional so the result is not swallowed.
typedef AppDialogDismiss = void Function(Object? result);

typedef AppDialogBuilder = Widget Function(
  BuildContext context,
  ValueNotifier<bool> dirty,
  AppDialogDismiss dismiss,
);

typedef AppDialogActions = List<Widget> Function(
  BuildContext context,
  ValueNotifier<bool> dirty,
  AppDialogDismiss dismiss,
);

/// Shows a responsive, accessible form/confirmation dialog.
///
/// - Width is capped at [maxWidth] but uses `double.infinity` inside, so it
///   never overflows a 360dp phone (the old fixed 460px box did).
/// - Autofocuses the first focusable field when [autofocusFirstField] is true.
/// - When [confirmDiscard] is true, back/barrier dismissal of a dirty form is
///   intercepted with a "Discard changes?" confirmation, while an explicit
///   [AppDialogDismiss] always closes and returns its result.
Future<T?> showAppDialog<T>({
  required BuildContext context,
  required AppDialogBuilder builder,
  required String title,
  required AppDialogActions actions,
  double maxWidth = 460,
  bool confirmDiscard = true,
  bool autofocusFirstField = true,
  FocusNode? autofocusNode,
  bool barrierDismissible = false,
}) {
  final dirty = ValueNotifier<bool>(false);
  return showDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible && !confirmDiscard,
    builder: (_) => AppDialog<T>(
      title: title,
      builder: builder,
      actions: actions,
      maxWidth: maxWidth,
      confirmDiscard: confirmDiscard,
      autofocusFirstField: autofocusFirstField,
      autofocusNode: autofocusNode,
      dirty: dirty,
    ),
  ).whenComplete(dirty.dispose);
}

class AppDialog<T> extends StatefulWidget {
  const AppDialog({
    super.key,
    required this.title,
    required this.builder,
    required this.actions,
    required this.dirty,
    this.maxWidth = 460,
    this.confirmDiscard = true,
    this.autofocusFirstField = true,
    this.autofocusNode,
  });

  final String title;
  final AppDialogBuilder builder;
  final AppDialogActions actions;
  final ValueNotifier<bool> dirty;
  final double maxWidth;
  final bool confirmDiscard;
  final bool autofocusFirstField;
  final FocusNode? autofocusNode;

  @override
  State<AppDialog<T>> createState() => _AppDialogState<T>();
}

class _AppDialogState<T> extends State<AppDialog<T>> {
  bool _forcePop = false;

  @override
  void initState() {
    super.initState();
    widget.dirty.addListener(_onDirtyChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final node = widget.autofocusNode;
      if (node != null) FocusScope.of(context).requestFocus(node);
    });
  }

  @override
  void dispose() {
    widget.dirty.removeListener(_onDirtyChanged);
    super.dispose();
  }

  void _onDirtyChanged() {
    if (mounted) setState(() {});
  }

  bool get _isDirty => widget.dirty.value;

  /// Intentional close from a button. Rebuild first so PopScope's `canPop`
  /// becomes true, then pop with the result — otherwise the guard swallows it.
  void _dismiss(Object? result) {
    setState(() => _forcePop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context, rootNavigator: true).pop(result);
    });
  }

  Future<bool> _confirmDiscard() async {
    final scheme = Theme.of(context).colorScheme;
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Discard changes?'),
            content: const Text('Your unsaved changes will be lost.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Keep editing'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                style: FilledButton.styleFrom(backgroundColor: scheme.error),
                child: const Text('Discard'),
              ),
            ],
          ),
        ) ??
        false;
  }

  void _onPopInvoked(bool didPop, T? result) {
    if (didPop) return;
    _attemptClose();
  }

  Future<void> _attemptClose() async {
    if (widget.confirmDiscard && _isDirty) {
      final discard = await _confirmDiscard();
      if (!discard || !mounted) return;
    }
    _dismiss(null);
  }

  @override
  Widget build(BuildContext context) {
    Widget content = widget.builder(context, widget.dirty, _dismiss);
    if (widget.autofocusFirstField && widget.autofocusNode == null) {
      // A FocusScope with autofocus gives focus to its first focusable
      // descendant — normally the first AppTextField in the form.
      content = FocusScope(autofocus: true, child: content);
    }

    return PopScope<T>(
      canPop: _forcePop || !(widget.confirmDiscard && _isDirty),
      onPopInvokedWithResult: _onPopInvoked,
      child: AlertDialog(
        title: Text(widget.title),
        content: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: widget.maxWidth),
          child: SizedBox(
            width: double.infinity,
            child: SingleChildScrollView(child: content),
          ),
        ),
        actions: widget.actions(context, widget.dirty, _dismiss),
      ),
    );
  }
}
