# StockFlow Design System — usage

Import everything from the barrel:

```dart
import 'widgets/common/common.dart';
```

The theme is unchanged at the call site (`buildTheme(Brightness.light/dark)` in
`lib/theme.dart`), but it now supplies accessible tokens, solid secondary text,
compliant input borders, a 12px minimum text scale, a visible focus ring and
48px minimum button targets. `mutedOf(context)` now returns a solid colour
instead of `onSurface` at 58% opacity, so existing screens inherit the fix.

## 1. Status pills

Replace `StatusPill(label: ..., color: ...)` with:

```dart
AppStatusPill.stock(product.status)       // "OUT OF STOCK" | "LOW STOCK" | "HEALTHY"
AppStatusPill.stock(product.status, compact: true) // "OUT" | "LOW" | "OK"
AppStatusPill(label: 'LIVE', tone: AppStatusTone.success, icon: Icons.circle)
```

Tones: `success`, `warning`, `danger`, `info`, `primary`, `neutral`. The label
is always rendered as text, and the foreground is 4.5:1+ on its tint in both
light and dark themes.

## 2. Buttons

Replace `Inkwell(...)`, `GestureDetector(...)` and ad-hoc `FilledButton`s with:

```dart
AppButton(label: 'Sign in', onPressed: _submit, expanded: true)
AppButton(label: 'Cancel', variant: AppButtonVariant.text, onPressed: () => Navigator.pop(ctx))
AppButton(label: 'Delete', variant: AppButtonVariant.destructive, onPressed: _delete)
AppButton(label: 'Refresh', icon: Icons.refresh, loading: _busy, onPressed: _refresh)
```

Material buttons give Enter/Space activation and correct semantics; the widget
adds the focus ring, 14px label and 48px target. For non-button tappables
(product cards, quick-action tiles, custom rows), use `AppTappable`:

```dart
AppTappable(
  label: 'Open ${product.name}',
  hint: 'Shows stock details',
  onTap: () => showProductDetails(...),
  child: ProductCard(...),
)
```

Group non-interactive content with `AppSemanticGroup(label: 'Stock summary', ...)`.

## 3. Text fields

Replace `TextFormField(...)` / hint-only search fields with:

```dart
AppTextField(
  label: 'Email address',
  controller: _email,
  autofillHints: AppTextField.emailHints,
  validator: (v) => v == null || !v.contains('@') ? 'Enter a valid email address' : null,
  prefixIcon: const Icon(Icons.alternate_email_rounded),
)
AppTextField(
  label: 'Password',
  controller: _password,
  obscureText: _obscure,
  autofillHints: AppTextField.passwordHints,
  suffixIcon: IconButton(...), // show/hide
)
```

`errorText` can be supplied directly for server errors. Borders come from the
theme (4.29:1 on a light fill) and labels never disappear.

## 4. Dialogs

Replace `showDialog` + `AlertDialog` in `add_product_dialog.dart` and
`product_dialogs.dart` with:

```dart
await showAppDialog<void>(
  context: context,
  title: 'Add new product',
  builder: (ctx, dirty, dismiss) => Column(
    children: [
      AppTextField(
        label: 'Product name',
        onChanged: (_) => dirty.value = true,
      ),
    ],
  ),
  actions: (ctx, dirty, dismiss) => [
    AppButton(label: 'Cancel', variant: AppButtonVariant.text,
        onPressed: () => dismiss(null)),
    AppButton(
      label: 'Add product',
      onPressed: () async {
        await controller.addProduct(/* ... */);
        dirty.value = false;
        dismiss('Product added.');      // returns the result
      },
    ),
  ],
);
```

Use `dismiss(result)` — not `Navigator.pop` — inside an `AppDialog`. The
discard guard would otherwise swallow the result when the form is dirty.

The content is width-capped at 460 and `double.infinity` inside it, so it
cannot overflow a 360dp phone. The first field is autofocused. If the user
presses back or taps the barrier with unsaved edits, a "Discard changes?"
confirmation appears; set `confirmDiscard: false` for read-only dialogs.

## 5. Loading states

Replace bare spinners and zero-valued metrics with skeletons, wrapped in a
loading announcement:

```dart
Semantics(
  label: 'Loading inventory',
  child: Column(children: [
    AppSkeleton(height: 120, borderRadius: BorderRadius.circular(23)),
    const SizedBox(height: 12),
    const AppSkeleton.line(width: 160),
    const AppSkeleton.line(width: 120),
  ]),
)
```

`AppSkeleton` honours `MediaQuery.disableAnimationsOf`.

## Migration order for Phase 3

1. `theme.dart` legacy `StatusPill` → `AppStatusPill` (all call sites).
2. `login_screen.dart`: `AppTextField` + `AppButton`.
3. Dialogs (`add_product_dialog.dart`, `product_dialogs.dart`): `showAppDialog`.
4. Dashboard tiles/cards and scan tools: `AppTappable`.
5. Dashboards loading branches: `AppSkeleton`.
6. Re-run `flutter analyze`, `flutter test`, then a screen-reader/keyboard pass.
