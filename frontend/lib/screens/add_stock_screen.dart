import 'package:flutter/material.dart';

import '../api_service.dart';
import '../inventory_controller.dart';
import '../theme.dart';
import '../widgets/common/common.dart';

/// Records a stock in / stock out movement against a product that is already
/// loaded in [InventoryController]. Writes go through
/// `POST /api/movements` (available to both ADMIN and USER) and the controller
/// is refreshed on success so every other screen sees the new quantity.
class AddStockScreen extends StatefulWidget {
  const AddStockScreen({
    super.key,
    required this.controller,
    this.initialProductId,
  });

  final InventoryController controller;

  /// Optional product to preselect, e.g. when opened from a product details
  /// sheet. Unknown ids are ignored and the picker starts empty.
  final String? initialProductId;

  @override
  State<AddStockScreen> createState() => _AddStockScreenState();
}

class _AddStockScreenState extends State<AddStockScreen> {
  final TextEditingController _quantity = TextEditingController(text: '1');
  final TextEditingController _note = TextEditingController();

  Product? _selected;
  String _action = 'in'; // Backend values: 'in' or 'out'.
  String? _productError;
  String? _quantityError;
  String? _noteError;
  String? _formError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final id = widget.initialProductId;
    if (id != null) _selected = widget.controller.byId(id);
  }

  @override
  void dispose() {
    _quantity.dispose();
    _note.dispose();
    super.dispose();
  }

  /// Always read the newest quantity from the controller: a movement on one
  /// screen must not leave a stale quantity displayed on another.
  Product? get _currentProduct {
    final product = _selected;
    if (product == null) return null;
    return widget.controller.byId(product.id) ?? product;
  }

  Future<void> _pickProduct() async {
    final products = widget.controller.products;
    final search = TextEditingController();
    final picked = await showAppDialog<Product>(
      context: context,
      title: 'Select a product',
      maxWidth: 520,
      builder: (context, dirty, dismiss) => StatefulBuilder(
        builder: (context, setDialogState) {
          final term = search.text.trim().toLowerCase();
          final matches = products.where((product) {
            if (term.isEmpty) return true;
            return product.name.toLowerCase().contains(term) ||
                product.sku.toLowerCase().contains(term) ||
                product.barcode.toLowerCase().contains(term);
          }).toList();

          // AppDialog already wraps its content in a SingleChildScrollView, so
          // use a plain column here (a ListView would ask a viewport for
          // intrinsic dimensions and overflow the dialog).
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppTextField(
                label: 'Search products',
                hint: 'Name, SKU or barcode',
                controller: search,
                prefixIcon: const Icon(Icons.search_rounded),
                onChanged: (_) => setDialogState(() {}),
              ),
              const SizedBox(height: 12),
              if (matches.isEmpty)
                const InlineEmpty(text: 'No products match that search.')
              else
                ...matches.map((product) {
                  final color = categoryColor(product.category);
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: color.withValues(alpha: .12),
                      child: Icon(product.icon, color: color, size: 19),
                    ),
                    title: Text(product.name,
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: Text('${product.sku}  •  ${product.qty} units '
                        'available'),
                    trailing:
                        AppStatusPill.stock(product.status, compact: true),
                    onTap: () => dismiss(product),
                  );
                }),
            ],
          );
        },
      ),
      actions: (context, dirty, dismiss) => [
        TextButton(
          onPressed: () => dismiss(null),
          child: const Text('Cancel'),
        ),
      ],
    );
    search.dispose();
    if (picked != null && mounted) {
      setState(() {
        _selected = picked;
        _productError = null;
      });
    }
  }

  Future<void> _submit() async {
    setState(() {
      _productError = null;
      _quantityError = null;
      _noteError = null;
      _formError = null;
    });

    final product = _currentProduct;
    final quantity = int.tryParse(_quantity.text.trim());
    final note = _note.text.trim();
    var valid = true;

    if (product == null) {
      _productError = 'Select a product before recording a movement.';
      valid = false;
    }
    if (quantity == null || quantity <= 0) {
      _quantityError = 'Enter a whole number greater than zero.';
      valid = false;
    } else if (product != null &&
        _action == 'out' &&
        quantity > product.qty) {
      _quantityError =
          'Only ${product.qty} units are available. Enter a smaller quantity.';
      valid = false;
    }
    if (note.length > 500) {
      _noteError = 'Keep the note under 500 characters.';
      valid = false;
    }
    if (!valid) {
      setState(() {});
      return;
    }

    setState(() => _saving = true);
    final actionLabel = _action == 'in' ? 'Stock in' : 'Stock out';
    try {
      // changeStock posts to /api/movements and refreshes the controller.
      await widget.controller.changeStock(
        product!,
        quantity!,
        actionLabel,
        note: note,
      );
      if (!mounted) return;
      final refreshed = widget.controller.byId(product.id) ?? product;
      setState(() {
        _selected = refreshed;
        _quantity.text = '1';
        _note.clear();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$actionLabel recorded: $quantity units of '
              '${product.name}. Inventory updated.'),
        ),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _formError = error.message);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      const message = 'Could not record the movement. Please try again.';
      setState(() => _formError = message);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: widget.controller,
        builder: (context, _) {
          final product = _currentProduct;
          final parsed = int.tryParse(_quantity.text.trim());
          final amount = parsed != null && parsed > 0 ? parsed : 0;
          final projected = product == null
              ? null
              : _action == 'in'
                  ? product.qty + amount
                  : product.qty - amount;
          final noProducts = widget.controller.products.isEmpty;

          return Column(children: [
            PageHeader(
              title: 'Add stock',
              subtitle: 'Stock Movement  •  recorded on the server',
              trailing: IconButton(
                tooltip: 'Refresh products',
                onPressed: widget.controller.refresh,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                children: [
                  Panel(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: AppColors.blue.withValues(alpha: .11),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.swap_horiz_rounded,
                              color: AppColors.blue, size: 19),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Record a stock movement',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w800)),
                              const SizedBox(height: 4),
                              Text(
                                'Stock in adds units and stock out removes them. '
                                'Both are saved to the server immediately and '
                                'are available to ADMIN and USER accounts.',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                        color: mutedOf(context), height: 1.45),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 19),
                  const SectionTitle('1. Choose a product'),
                  const SizedBox(height: 9),
                  AppTappable(
                    label: product == null
                        ? 'Select a product'
                        : 'Selected product ${product.name}, '
                            '${product.sku}, ${product.qty} units available',
                    hint: 'Opens a searchable product picker',
                    onTap: noProducts ? null : _pickProduct,
                    borderRadius: BorderRadius.circular(18),
                    child: Panel(
                      padding: const EdgeInsets.all(14),
                      child: Row(children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: AppColors.green.withValues(alpha: .11),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: const Icon(Icons.inventory_2_outlined,
                              color: AppColors.green, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                product?.name ??
                                    (noProducts
                                        ? 'No products loaded'
                                        : 'Tap to select a product'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                product == null
                                    ? 'Name, SKU and available quantity'
                                    : '${product.sku}  •  ${product.qty} units '
                                        'available  •  ${product.category}',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(color: mutedOf(context)),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded, size: 19),
                      ]),
                    ),
                  ),
                  if (_productError != null) _FieldError(_productError!),
                  const SizedBox(height: 19),
                  const SectionTitle('2. Movement type'),
                  const SizedBox(height: 9),
                  Row(children: [
                    Expanded(
                      child: _MovementOption(
                        label: 'Stock In',
                        code: 'IN',
                        icon: Icons.south_west_rounded,
                        color: AppColors.green,
                        selected: _action == 'in',
                        onTap: () =>
                            setState(() => _action = 'in'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _MovementOption(
                        label: 'Stock Out',
                        code: 'OUT',
                        icon: Icons.north_east_rounded,
                        color: AppColors.red,
                        selected: _action == 'out',
                        onTap: () =>
                            setState(() => _action = 'out'),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 19),
                  const SectionTitle('3. Quantity and reference'),
                  const SizedBox(height: 9),
                  AppTextField(
                    label: 'Quantity',
                    hint: 'Whole number of units',
                    controller: _quantity,
                    keyboardType: TextInputType.number,
                    prefixIcon: const Icon(Icons.numbers_rounded),
                    errorText: _quantityError,
                    onChanged: (_) {
                      if (_quantityError != null) {
                        setState(() => _quantityError = null);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  AppTextField(
                    label: 'Note / reference (optional)',
                    hint: 'e.g. Supplier delivery #INV-204',
                    controller: _note,
                    keyboardType: TextInputType.text,
                    maxLines: 3,
                    prefixIcon: const Icon(Icons.note_alt_outlined),
                    errorText: _noteError,
                    onChanged: (_) {
                      if (_noteError != null) setState(() => _noteError = null);
                    },
                  ),
                  const SizedBox(height: 16),
                  Panel(
                    color: surfaceOf(context),
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('MOVEMENT SUMMARY',
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1)),
                        const SizedBox(height: 9),
                        _SummaryRow(
                            label: 'Product',
                            value: product?.name ?? 'Not selected'),
                        _SummaryRow(
                            label: 'Movement',
                            value: _action == 'in' ? 'Stock In (IN)' : 'Stock Out (OUT)'),
                        _SummaryRow(
                            label: 'Quantity',
                            value: amount > 0 ? '$amount units' : '—'),
                        _SummaryRow(
                          label: 'New balance',
                          value: projected == null
                              ? '—'
                              : amount > 0
                                  ? '$projected units'
                                  : '${product!.qty} units',
                          emphasize: projected != null && amount > 0,
                        ),
                      ],
                    ),
                  ),
                  if (_formError != null) ...[
                    const SizedBox(height: 12),
                    _FieldError(_formError!),
                  ],
                  const SizedBox(height: 18),
                  AppButton(
                    label: _saving ? 'Recording…' : 'Record movement',
                    icon: Icons.check_circle_outline_rounded,
                    expanded: true,
                    loading: _saving,
                    onPressed: (_saving || noProducts) ? null : _submit,
                    semanticsLabel: 'Record the stock movement on the server',
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Every movement is written straight to the StockFlow API — '
                    'there are no pending local changes.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .labelSmall
                        ?.copyWith(color: mutedOf(context)),
                  ),
                ],
              ),
            ),
          ]);
        },
      );
}

class _MovementOption extends StatelessWidget {
  const _MovementOption({
    required this.label,
    required this.code,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String code;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppTappable(
        label: '$label ($code)',
        hint: selected ? 'Currently selected' : 'Select $label',
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 12),
          decoration: BoxDecoration(
            color: color.withValues(alpha: selected ? .16 : .07),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? color : lineOf(context),
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(children: [
            Icon(icon, color: color, size: 21),
            const SizedBox(height: 7),
            Text(label,
                style: Theme.of(context)
                    .textTheme
                    .titleSmall
                    ?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 2),
            Text(code,
                style: Theme.of(context)
                    .textTheme
                    .labelSmall
                    ?.copyWith(color: color, fontWeight: FontWeight.w800)),
          ]),
        ),
      );
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.emphasize = false,
  });

  final String label;
  final String value;
  final bool emphasize;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(children: [
          Expanded(
            child: Text(label,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: mutedOf(context))),
          ),
          Flexible(
            child: Text(value,
                textAlign: TextAlign.end,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: emphasize ? FontWeight.w900 : FontWeight.w700,
                      color: emphasize ? AppColors.blue : null,
                    )),
          ),
        ]),
      );
}

class _FieldError extends StatelessWidget {
  const _FieldError(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: Padding(
          padding: const EdgeInsets.only(top: 9),
          child: Row(children: [
            Icon(Icons.error_outline_rounded,
                size: 15,
                color: Theme.of(context).colorScheme.error),
            const SizedBox(width: 6),
            Expanded(
              child: Text(message,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.error,
                        fontWeight: FontWeight.w700,
                      )),
            ),
          ]),
        ),
      );
}
