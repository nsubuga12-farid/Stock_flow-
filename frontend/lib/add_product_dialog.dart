import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'api_service.dart';
import 'inventory_controller.dart';
import 'theme.dart';
import 'widgets/common/common.dart';

/// Admin-only dialog. Picks a product photo, uploads it through the backend
/// (`POST /api/products/images`), then creates the product with the returned URL.
///
/// Uses [showAppDialog] so the content is width-capped rather than the old
/// fixed 460px box that overflowed 360dp phones (audit issue #6).
Future<void> showAddProductDialog(
  BuildContext context,
  InventoryController controller,
  ApiService api,
) async {
  final formKey = GlobalKey<_AddProductFormState>();
  final saving = ValueNotifier<bool>(false);
  try {
    final message = await showAppDialog<String>(
      context: context,
      title: 'Add new product',
      builder: (ctx, dirty, dismiss) => _AddProductForm(
        key: formKey,
        controller: controller,
        api: api,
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
            label: 'Add product',
            loading: busy,
            onPressed: busy ? null : () => formKey.currentState?.submit(),
          ),
        ),
      ],
    );
    if (message != null && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  } finally {
    saving.dispose();
  }
}

class _AddProductForm extends StatefulWidget {
  const _AddProductForm({
    super.key,
    required this.controller,
    required this.api,
    required this.dirty,
    required this.saving,
    required this.onSaved,
  });

  final InventoryController controller;
  final ApiService api;
  final ValueNotifier<bool> dirty;
  final ValueNotifier<bool> saving;
  final ValueChanged<String> onSaved;

  @override
  State<_AddProductForm> createState() => _AddProductFormState();
}

class _AddProductFormState extends State<_AddProductForm> {
  final name = TextEditingController();
  final sku = TextEditingController();
  final barcode = TextEditingController();
  final quantity = TextEditingController(text: '0');
  final reorder = TextEditingController(text: '5');
  final cost = TextEditingController();
  final selling = TextEditingController();

  final _formKey = GlobalKey<FormState>();
  final _picker = ImagePicker();
  XFile? photo;
  String category = 'General';
  String? _serverError;

  @override
  void dispose() {
    name.dispose();
    sku.dispose();
    barcode.dispose();
    quantity.dispose();
    reorder.dispose();
    cost.dispose();
    selling.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1600,
      );
      if (picked == null || !mounted) return;
      setState(() {
        photo = picked;
        widget.dirty.value = true;
      });
    } catch (e) {
      if (mounted) setState(() => _serverError = 'Could not pick an image: $e');
    }
  }

  String? _required(String? value, String label) => (value ?? '').trim().isEmpty
      ? 'Enter the $label'
      : null;

  String? _wholeNumber(String? value, String label) {
    final parsed = int.tryParse((value ?? '').trim());
    if (parsed == null) return '$label must be a whole number';
    if (parsed < 0) return '$label cannot be negative';
    return null;
  }

  String? _money(String? value, String label) {
    final parsed = double.tryParse((value ?? '').trim());
    if (parsed == null) return 'Enter a valid $label in UGX';
    if (parsed < 0) return '$label cannot be negative';
    return null;
  }

  Future<void> submit() async {
    if (!_formKey.currentState!.validate()) return;
    widget.saving.value = true;
    setState(() => _serverError = null);
    try {
      String? imageUrl;
      if (photo != null) {
        imageUrl = await widget.api.uploadProductImage(File(photo!.path));
      }
      await widget.controller.addProduct(
        name: name.text.trim(),
        sku: sku.text.trim(),
        barcode: barcode.text.trim(),
        quantity: int.parse(quantity.text.trim()),
        reorderLevel: int.parse(reorder.text.trim()),
        cost: double.parse(cost.text.trim()),
        selling: double.parse(selling.text.trim()),
        imageUrl: imageUrl,
      );
      if (!mounted) return;
      widget.dirty.value = false;
      widget.onSaved('Product added to inventory.');
    } on ApiException catch (e) {
      if (mounted) setState(() => _serverError = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _serverError = 'Unable to add the product. Try again.');
      }
    } finally {
      widget.saving.value = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = widget.saving.value;
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTappable(
            label: photo == null
                ? 'Choose a product photo from the gallery'
                : 'Change the product photo',
            hint: 'Opens the gallery',
            onTap: busy ? null : () => _pickPhoto(ImageSource.gallery),
            borderRadius: BorderRadius.circular(16),
            child: Container(
              height: 108,
              decoration: BoxDecoration(
                color: AppColors.blue.withValues(alpha: .06),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.blue.withValues(alpha: .25)),
              ),
              clipBehavior: Clip.antiAlias,
              child: photo != null
                  ? Stack(fit: StackFit.expand, children: [
                      Image.file(File(photo!.path), fit: BoxFit.cover),
                      Positioned(
                        top: 6,
                        right: 6,
                        child: AppTappable(
                          label: 'Remove photo',
                          onTap: () => setState(() {
                            photo = null;
                            widget.dirty.value = true;
                          }),
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                                color: Colors.black54,
                                borderRadius: BorderRadius.circular(20)),
                            child: const Icon(Icons.close_rounded,
                                color: Colors.white, size: 16),
                          ),
                        ),
                      ),
                    ])
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.add_photo_alternate_rounded,
                            color: AppColors.blue, size: 28),
                        const SizedBox(height: 6),
                        Text('Tap to choose a product photo',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: AppColors.blue,
                                fontWeight: FontWeight.w700)),
                        AppButton(
                          label: 'Use camera',
                          icon: Icons.photo_camera_outlined,
                          variant: AppButtonVariant.text,
                          onPressed: busy ? null : () => _pickPhoto(ImageSource.camera),
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 13),
          AppTextField(
            label: 'Product name',
            controller: name,
            validator: (v) => _required(v, 'product name'),
            onChanged: (_) => widget.dirty.value = true,
          ),
          const SizedBox(height: 9),
          Row(children: [
            Expanded(
              child: AppTextField(
                label: 'SKU',
                controller: sku,
                validator: (v) => _required(v, 'SKU'),
                onChanged: (_) => widget.dirty.value = true,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: AppTextField(
                label: 'Barcode',
                controller: barcode,
                onChanged: (_) => widget.dirty.value = true,
              ),
            ),
          ]),
          const SizedBox(height: 9),
          DropdownButtonFormField<String>(
            initialValue: category,
            decoration: const InputDecoration(labelText: 'Category'),
            items: const [
              'General',
              'Beverages',
              'Snacks',
              'Electronics',
              'Stationery'
            ]
                .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                .toList(),
            onChanged: (v) => setState(() {
              category = v ?? 'General';
              widget.dirty.value = true;
            }),
          ),
          const SizedBox(height: 9),
          Row(children: [
            Expanded(
              child: AppTextField(
                label: 'Quantity',
                controller: quantity,
                keyboardType: TextInputType.number,
                validator: (v) => _wholeNumber(v, 'Quantity'),
                onChanged: (_) => widget.dirty.value = true,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: AppTextField(
                label: 'Reorder level',
                controller: reorder,
                keyboardType: TextInputType.number,
                validator: (v) => _wholeNumber(v, 'Reorder level'),
                onChanged: (_) => widget.dirty.value = true,
              ),
            ),
          ]),
          const SizedBox(height: 9),
          Row(children: [
            Expanded(
              child: AppTextField(
                label: 'Cost price (UGX)',
                controller: cost,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                validator: (v) => _money(v, 'cost price'),
                onChanged: (_) => widget.dirty.value = true,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: AppTextField(
                label: 'Selling price (UGX)',
                controller: selling,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                validator: (v) => _money(v, 'selling price'),
                onChanged: (_) => widget.dirty.value = true,
              ),
            ),
          ]),
          if (_serverError != null) ...[
            const SizedBox(height: 11),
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
