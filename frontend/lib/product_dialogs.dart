import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'api_service.dart';
import 'inventory_controller.dart';
import 'theme.dart';
import 'widgets/common/common.dart';

void showProductDetails(
  BuildContext context,
  InventoryController controller,
  ApiService api,
  Product product, {
  bool canManage = false,
}) {
  // The bottom-sheet context is gone as soon as we pop it to open a dialog.
  // Keep the caller's live context for navigation and snackbars.
  final liveContext = context;
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final current = controller.byId(product.id) ?? product;
        return Container(
          margin: const EdgeInsets.all(10),
          padding: EdgeInsets.fromLTRB(
              19, 13, 19, 20 + MediaQuery.viewInsetsOf(context).bottom),
          decoration: BoxDecoration(
              color: surfaceOf(context),
              borderRadius: BorderRadius.circular(25)),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                    child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                      color: mutedOf(context).withValues(alpha: .3),
                      borderRadius: BorderRadius.circular(5)),
                )),
                const SizedBox(height: 17),
                Row(children: [
                  ProductAvatar(
                    product: current,
                    color: AppColors.blue,
                    size: 54,
                    radius: 16,
                    baseUrl: api.baseUrl,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(current.name,
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.w900)),
                      const SizedBox(height: 3),
                      Text('${current.sku}  •  ${current.category}',
                          style: Theme.of(context).textTheme.bodySmall),
                    ],
                  )),
                  AppStatusPill.stock(current.status, compact: true),
                ]),
                const SizedBox(height: 19),
                Row(children: [
                  Expanded(
                      child: _DetailValue(
                          label: 'Available stock',
                          value: '${current.qty}',
                          foot: 'units')),
                  const SizedBox(width: 9),
                  Expanded(
                      child: _DetailValue(
                          label: 'Reorder level',
                          value: '${current.reorderLevel}',
                          foot: 'units')),
                  const SizedBox(width: 9),
                  Expanded(
                      child: _DetailValue(
                          label: 'Selling price',
                          value: compactMoney(current.sellingPrice),
                          foot: 'per unit')),
                ]),
                const SizedBox(height: 13),
                _DetailLine(
                    icon: Icons.qr_code_2_rounded,
                    label: 'Barcode',
                    value: current.barcode.isEmpty ? 'Not set' : current.barcode),
                _DetailLine(
                    icon: Icons.payments_outlined,
                    label: 'Cost price',
                    value: money(current.costPrice)),
                _DetailLine(
                    icon: Icons.trending_up_rounded,
                    label: 'Margin per unit',
                    value: money(current.margin)),
                const SizedBox(height: 16),
                Row(children: [
                  Expanded(
                      child: AppButton(
                    label: 'Stock in',
                    icon: Icons.add_rounded,
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      showStockActionDialog(liveContext, controller, current,
                          initialAction: 'Stock in');
                    },
                  )),
                  const SizedBox(width: 8),
                  Expanded(
                      child: AppButton(
                    label: 'Stock out',
                    icon: Icons.remove_rounded,
                    onPressed: current.qty == 0
                        ? null
                        : () {
                            Navigator.pop(sheetContext);
                            showStockActionDialog(liveContext, controller,
                                current,
                                initialAction: 'Stock out');
                          },
                  )),
                ]),
                const SizedBox(height: 8),
                AppButton(
                  label: 'Adjust stock quantity',
                  icon: Icons.tune_rounded,
                  variant: AppButtonVariant.outlined,
                  expanded: true,
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    showStockActionDialog(liveContext, controller, current,
                        initialAction: 'Adjustment');
                  },
                ),
                if (canManage) ...[
                  const SizedBox(height: 16),
                  const Divider(height: 1),
                  const SizedBox(height: 12),
                  Text('ADMIN CONTROLS',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: AppColors.blue,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1)),
                  const SizedBox(height: 9),
                  Row(children: [
                    Expanded(
                      child: AppButton(
                        label: 'Change photo',
                        icon: Icons.photo_camera_outlined,
                        variant: AppButtonVariant.outlined,
                        onPressed: () async {
                          try {
                            final picked = await ImagePicker().pickImage(
                                source: ImageSource.gallery,
                                imageQuality: 85,
                                maxWidth: 1600);
                            if (picked == null || !sheetContext.mounted) return;
                            await api.uploadProductImageForProduct(
                                current.id, File(picked.path));
                            await controller.refresh();
                            if (sheetContext.mounted) {
                              ScaffoldMessenger.of(sheetContext).showSnackBar(
                                  const SnackBar(
                                      content: Text('Product photo updated.')));
                            }
                          } on ApiException catch (e) {
                            if (sheetContext.mounted) {
                              ScaffoldMessenger.of(sheetContext)
                                  .showSnackBar(
                                      SnackBar(content: Text(e.message)));
                            }
                          } catch (_) {
                            if (sheetContext.mounted) {
                              ScaffoldMessenger.of(sheetContext).showSnackBar(
                                  const SnackBar(
                                      content: Text('Could not update the photo.')));
                            }
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: AppButton(
                        label: 'Delete',
                        icon: Icons.delete_outline_rounded,
                        variant: AppButtonVariant.destructive,
                        semanticsLabel: 'Delete ${current.name}',
                        onPressed: () async {
                          final confirmed = await showAppDialog<bool>(
                                context: liveContext,
                                title: 'Delete product?',
                                confirmDiscard: false,
                                builder: (ctx, _, dismiss) => Text(
                                    'Remove ${current.name} and its stock history? '
                                    'This cannot be undone.'),
                                actions: (ctx, _, dismiss) => [
                                  AppButton(
                                      label: 'Cancel',
                                      variant: AppButtonVariant.text,
                                      onPressed: () => dismiss(false)),
                                  AppButton(
                                      label: 'Delete',
                                      variant: AppButtonVariant.destructive,
                                      onPressed: () => dismiss(true)),
                                ],
                              ) ??
                              false;
                          if (!confirmed || !sheetContext.mounted) return;
                          try {
                            await controller.deleteProduct(current.id);
                            if (sheetContext.mounted) {
                              Navigator.pop(sheetContext);
                              ScaffoldMessenger.of(sheetContext).showSnackBar(
                                  const SnackBar(
                                      content: Text('Product deleted.')));
                            }
                          } on ApiException catch (e) {
                            if (sheetContext.mounted) {
                              ScaffoldMessenger.of(sheetContext)
                                  .showSnackBar(SnackBar(content: Text(e.message)));
                            }
                          }
                        },
                      ),
                    ),
                  ]),
                ],
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _DetailValue extends StatelessWidget {
  final String label;
  final String value;
  final String foot;
  const _DetailValue(
      {required this.label, required this.value, required this.foot});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
            color: Theme.of(context)
                .colorScheme
                .surfaceContainerHighest
                .withValues(alpha: .48),
            borderRadius: BorderRadius.circular(13)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 5),
          Text(value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w900)),
          Text(foot, style: Theme.of(context).textTheme.labelSmall),
        ]),
      );
}

class _DetailLine extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _DetailLine(
      {required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 9),
        child: Row(children: [
          Icon(icon, size: 16, color: mutedOf(context)),
          const SizedBox(width: 9),
          Expanded(
              child: Text(label, style: Theme.of(context).textTheme.bodySmall)),
          Text(value,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(fontWeight: FontWeight.w800)),
        ]),
      );
}

/// What was applied, so the caller can offer an Undo action.
class StockActionResult {
  const StockActionResult({
    required this.product,
    required this.action,
    required this.amount,
    required this.previousQty,
  });

  final Product product;
  final String action;
  final int amount;
  final int previousQty;
}

Future<void> showStockActionDialog(
  BuildContext context,
  InventoryController controller,
  Product product, {
  String initialAction = 'Stock in',
  int? initialAmount,
}) async {
  final formKey = GlobalKey<_StockActionFormState>();
  final saving = ValueNotifier<bool>(false);
  StockActionResult? result;
  try {
    result = await showAppDialog<StockActionResult>(
      context: context,
      title: initialAction == 'Adjustment' ? 'Adjust stock' : initialAction,
      builder: (ctx, dirty, dismiss) => _StockActionForm(
        key: formKey,
        controller: controller,
        product: product,
        initialAction: initialAction,
        initialAmount: initialAmount,
        dirty: dirty,
        saving: saving,
        onSaved: dismiss,
      ),
      actions: (ctx, dirty, dismiss) => [
        AppButton(
          label: 'Cancel',
          variant: AppButtonVariant.text,
          onPressed: () => dismiss(null),
        ),
        ValueListenableBuilder<bool>(
          valueListenable: saving,
          builder: (_, busy, __) => AppButton(
            label: 'Save change',
            loading: busy,
            onPressed: busy ? null : () => formKey.currentState?.submit(),
          ),
        ),
      ],
    );
  } finally {
    saving.dispose();
  }

  if (result == null || !context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: const Text('Stock updated.'),
    duration: const Duration(seconds: 8),
    action: SnackBarAction(
      label: 'Undo',
      onPressed: () => _undoStockChange(context, controller, result!),
    ),
  ));
}

Future<void> _undoStockChange(
  BuildContext context,
  InventoryController controller,
  StockActionResult result,
) async {
  try {
    if (result.action == 'Adjustment') {
      // Re-read the product so the adjustment delta is relative to the
      // quantity after the original change, not a stale snapshot.
      final current = controller.byId(result.product.id) ?? result.product;
      await controller.changeStock(current, result.previousQty, 'Adjustment');
    } else {
      final reverse = result.action == 'Stock in' ? 'Stock out' : 'Stock in';
      await controller.changeStock(result.product, result.amount, reverse);
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Stock change undone.')));
    }
  } on ApiException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not undo this stock change.')));
    }
  }
}

class _StockActionForm extends StatefulWidget {
  const _StockActionForm({
    super.key,
    required this.controller,
    required this.product,
    required this.initialAction,
    this.initialAmount,
    required this.dirty,
    required this.saving,
    required this.onSaved,
  });

  final InventoryController controller;
  final Product product;
  final String initialAction;
  final int? initialAmount;
  final ValueNotifier<bool> dirty;
  final ValueNotifier<bool> saving;
  final ValueChanged<StockActionResult> onSaved;

  @override
  State<_StockActionForm> createState() => _StockActionFormState();
}

class _StockActionFormState extends State<_StockActionForm> {
  final _formKey = GlobalKey<FormState>();
  late String action;
  late final TextEditingController amountController;
  late final TextEditingController noteController;
  String? _serverError;

  int get _amount => int.tryParse(amountController.text.trim()) ?? 0;

  int get _newTotal => switch (action) {
        'Stock in' => widget.product.qty + _amount,
        'Stock out' => widget.product.qty - _amount,
        _ => _amount,
      };

  @override
  void initState() {
    super.initState();
    action = widget.initialAction;
    amountController = TextEditingController(
        text: widget.initialAmount != null
            ? '${widget.initialAmount}'
            : action == 'Adjustment'
                ? '${widget.product.qty}'
                : '1');
    noteController = TextEditingController();
    amountController.addListener(_onAmountChanged);
  }

  void _onAmountChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    amountController.removeListener(_onAmountChanged);
    amountController.dispose();
    noteController.dispose();
    super.dispose();
  }

  String? _validateAmount(String? value) {
    final amount = int.tryParse((value ?? '').trim());
    if (amount == null) return 'Enter a whole number of units';
    if (amount < 0) return 'Quantity cannot be negative';
    if (amount == 0 && action != 'Adjustment') {
      return 'Enter a quantity greater than zero';
    }
    // HCI #5: never allow a stock-out to drive inventory below zero.
    if (action == 'Stock out' && amount > widget.product.qty) {
      return 'Cannot issue $amount units — only ${widget.product.qty} available';
    }
    return null;
  }

  Future<void> submit() async {
    if (!_formKey.currentState!.validate()) return;
    widget.saving.value = true;
    setState(() => _serverError = null);
    try {
      await widget.controller.changeStock(
        widget.product,
        _amount,
        action,
        note: noteController.text.trim(),
      );
      if (!mounted) return;
      widget.dirty.value = false;
      widget.onSaved(StockActionResult(
        product: widget.product,
        action: action,
        amount: _amount,
        previousQty: widget.product.qty,
      ));
    } on ApiException catch (e) {
      if (mounted) setState(() => _serverError = e.message);
    } catch (_) {
      if (mounted) setState(() => _serverError = 'Unable to save this stock change.');
    } finally {
      widget.saving.value = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final negative = _newTotal < 0;
    final previewColor = negative ? AppColors.error : AppColors.success;
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.product.name, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 13),
          DropdownButtonFormField<String>(
            initialValue: action,
            decoration: const InputDecoration(labelText: 'Transaction type'),
            items: const ['Stock in', 'Stock out', 'Adjustment']
                .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                .toList(),
            onChanged: (v) => setState(() {
              action = v ?? action;
              amountController.text =
                  action == 'Adjustment' ? '${widget.product.qty}' : '1';
              widget.dirty.value = true;
            }),
          ),
          const SizedBox(height: 11),
          AppTextField(
            label: action == 'Adjustment' ? 'New stock quantity' : 'Quantity',
            controller: amountController,
            keyboardType: TextInputType.number,
            validator: _validateAmount,
            onChanged: (_) => widget.dirty.value = true,
            prefixIcon: const Icon(Icons.numbers_rounded),
          ),
          const SizedBox(height: 11),
          Semantics(
            container: true,
            label: 'Current stock ${widget.product.qty} units. '
                'New total $_newTotal units',
            child: Text(
              'Current: ${widget.product.qty}  →  New total: $_newTotal',
              style: TextStyle(
                  color: previewColor,
                  fontSize: 14,
                  fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(height: 11),
          AppTextField(
            label: 'Note (optional)',
            controller: noteController,
            onChanged: (_) => widget.dirty.value = true,
            prefixIcon: const Icon(Icons.notes_rounded),
          ),
          if (_serverError != null) ...[
            const SizedBox(height: 10),
            Semantics(
              liveRegion: true,
              child: Text(_serverError!,
                  style: const TextStyle(
                      color: AppColors.error,
                      fontSize: 14,
                      fontWeight: FontWeight.w600)),
            ),
          ],
        ],
      ),
    );
  }
}
