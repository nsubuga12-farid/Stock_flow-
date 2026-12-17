import 'package:flutter/material.dart';

import 'api_service.dart';

class AppColors {
  static const navy = Color(0xFF101A32);
  static const navyDeep = Color(0xFF0A1224);
  static const blue = Color(0xFF4169F5);
  static const blueDark = Color(0xFF294DD7);
  static const cyan = Color(0xFF34B6D8);
  static const green = Color(0xFF16A67A);
  static const amber = Color(0xFFF2A93B);
  static const red = Color(0xFFE65C67);
  static const purple = Color(0xFF8B70E8);
  static const lightBg = Color(0xFFF4F6FB);
  static const darkBg = Color(0xFF0B1220);
  static const lightSurface = Color(0xFFFFFFFF);
  static const darkSurface = Color(0xFF151F32);
  static const lightLine = Color(0xFFE7EAF2);

  // --- Accessible semantic tokens -------------------------------------------
  // Foregrounds are 4.5:1+ on white and on their own 11% tint (light mode).
  static const error = Color(0xFFB3261E); // 6.54:1 on white
  static const errorContainer = Color(0xFFF9DEDC);
  static const onErrorContainer = Color(0xFF410E0B);
  static const success = Color(0xFF0B6B4F); // 6.50:1
  static const successContainer = Color(0xFFC8F0DF);
  static const warning = Color(0xFF8A5A00); // 5.93:1
  static const warningContainer = Color(0xFFFFE9C2);
  static const info = Color(0xFF0B5E73); // 7.34:1
  static const infoContainer = Color(0xFFCDEFFA);
  static const accentBlue = Color(0xFF0B57D0); // 6.39:1
  static const accentPurple = Color(0xFF5B3FB5); // 7.44:1
  static const neutral = Color(0xFF44506B); // 8.06:1

  // Dark-mode counterparts, 4.5:1+ on #151F32 and on their 16% tint.
  static const errorDark = Color(0xFFFFB4AB);
  static const successDark = Color(0xFF86DBB9);
  static const warningDark = Color(0xFFFFD48A);
  static const infoDark = Color(0xFF9ED9EC);
  static const accentBlueDark = Color(0xFFAAC7FF);
  static const accentPurpleDark = Color(0xFFC7B8FF);
  static const neutralDark = Color(0xFFCBD5E9);

  // Solid secondary text (no opacity blend) — 5.7:1+ on light, 6.7:1+ dark.
  static const secondaryLight = Color(0xFF5F6368);
  static const secondaryDark = Color(0xFFAAB1C2);

  // Component boundaries: 4.5:1 on light fill, 4.58:1 on dark fill (>= 3:1).
  static const inputBorderLight = Color(0xFF79747E);
  static const inputBorderDark = Color(0xFF8E909A);

  // Visible keyboard focus ring.
  static const focusLight = Color(0xFF0B57D0);
  static const focusDark = Color(0xFFAAC7FF);

  static const skeletonBaseLight = Color(0xFFE7EAF2);
  static const skeletonHighlightLight = Color(0xFFF7F8FC);
  static const skeletonBaseDark = Color(0xFF20293B);
  static const skeletonHighlightDark = Color(0xFF2C374F);
}

/// Semantic tone used by status pills and shared buttons.
enum AppTone { error, warning, success, info, primary, neutral }

Color statusForeground(AppTone tone, Brightness brightness) {
  final dark = brightness == Brightness.dark;
  return switch (tone) {
    AppTone.error => dark ? AppColors.errorDark : AppColors.error,
    AppTone.warning => dark ? AppColors.warningDark : AppColors.warning,
    AppTone.success => dark ? AppColors.successDark : AppColors.success,
    AppTone.info => dark ? AppColors.infoDark : AppColors.info,
    AppTone.primary => dark ? AppColors.accentBlueDark : AppColors.accentBlue,
    AppTone.neutral => dark ? AppColors.neutralDark : AppColors.neutral,
  };
}

Color statusSurface(AppTone tone, Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final foreground = statusForeground(tone, brightness);
  final base = dark ? AppColors.darkSurface : AppColors.lightSurface;
  return Color.alphaBlend(
    foreground.withValues(alpha: dark ? .16 : .11),
    base,
  );
}

Color secondaryOf(BuildContext context) => Theme.of(context).brightness == Brightness.dark
    ? AppColors.secondaryDark
    : AppColors.secondaryLight;

Color inputBorderOf(BuildContext context) => Theme.of(context).brightness == Brightness.dark
    ? AppColors.inputBorderDark
    : AppColors.inputBorderLight;

Color focusOf(BuildContext context) => Theme.of(context).brightness == Brightness.dark
    ? AppColors.focusDark
    : AppColors.focusLight;

Color surfaceOf(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? AppColors.darkSurface
        : AppColors.lightSurface;

Color lineOf(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? Colors.white.withOpacity(.09)
        : AppColors.lightLine;

/// Solid, contrast-safe secondary text (formerly onSurface at 58% opacity,
/// which measured 4.16:1 in light mode — below the 4.5:1 minimum).
Color mutedOf(BuildContext context) => secondaryOf(context);

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.blue,
    brightness: brightness,
    primary: AppColors.blue,
    secondary: AppColors.cyan,
    surface: dark ? AppColors.darkSurface : AppColors.lightSurface,
  ).copyWith(
    error: dark ? AppColors.errorDark : AppColors.error,
    onError: dark ? AppColors.navyDeep : Colors.white,
    errorContainer: dark ? const Color(0xFF8C1D18) : AppColors.errorContainer,
    onErrorContainer: dark ? AppColors.errorDark : AppColors.onErrorContainer,
    outline: dark ? AppColors.inputBorderDark : AppColors.inputBorderLight,
  );

  final secondary = dark ? AppColors.secondaryDark : AppColors.secondaryLight;
  final border = dark ? AppColors.inputBorderDark : AppColors.inputBorderLight;
  final focus = dark ? AppColors.focusDark : AppColors.focusLight;
  final fill = dark ? AppColors.skeletonBaseDark : const Color(0xFFF7F8FC);

  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: dark ? AppColors.darkBg : AppColors.lightBg,
    appBarTheme: AppBarTheme(
      backgroundColor: dark ? AppColors.darkBg : AppColors.lightBg,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      centerTitle: false,
      surfaceTintColor: Colors.transparent,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
    ),
  );

  final t = base.textTheme;
  return base.copyWith(
    // Scalable text theme. No style is smaller than 12px; common body copy is
    // 14px. Sizes live in TextTheme so the OS text scaler still applies.
    textTheme: t.copyWith(
      headlineSmall: t.headlineSmall?.copyWith(fontSize: 24),
      titleLarge: t.titleLarge?.copyWith(fontSize: 20),
      titleMedium: t.titleMedium?.copyWith(fontSize: 16),
      titleSmall: t.titleSmall?.copyWith(fontSize: 14),
      bodyLarge: t.bodyLarge?.copyWith(fontSize: 16, height: 1.45),
      bodyMedium: t.bodyMedium?.copyWith(fontSize: 14, height: 1.4),
      bodySmall: t.bodySmall?.copyWith(fontSize: 12, height: 1.4, color: secondary),
      labelLarge: t.labelLarge?.copyWith(fontSize: 14),
      labelMedium: t.labelMedium?.copyWith(fontSize: 12, color: secondary),
      labelSmall: t.labelSmall?.copyWith(fontSize: 12, height: 1.3, color: secondary),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: dark ? AppColors.darkSurface : Colors.white,
      indicatorColor: AppColors.blue.withValues(alpha: dark ? .24 : .11),
      elevation: 8,
      labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
            fontSize: 12,
            fontWeight:
                states.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          )),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: fill,
      contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
      // Solid secondary colour, not opacity-blended placeholder text.
      hintStyle: TextStyle(color: secondary, fontSize: 14),
      labelStyle: TextStyle(color: secondary, fontSize: 14),
      floatingLabelStyle: TextStyle(color: scheme.primary, fontSize: 12),
      errorStyle: TextStyle(color: scheme.error, fontSize: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(color: border, width: 1.2),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(color: border, width: 1.2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(color: scheme.primary, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(color: scheme.error, width: 1.2),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(color: scheme.error, width: 2),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: dark ? AppColors.darkSurface : AppColors.lightSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      titleTextStyle: t.titleLarge?.copyWith(fontWeight: FontWeight.w800),
      contentTextStyle: t.bodyMedium,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        minimumSize: WidgetStateProperty.all(const Size(64, 48)),
        shape: WidgetStateProperty.all(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        textStyle: WidgetStateProperty.all(
          const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        side: _focusSide(focus),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: ButtonStyle(
        minimumSize: WidgetStateProperty.all(const Size(64, 48)),
        shape: WidgetStateProperty.all(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        textStyle: WidgetStateProperty.all(
          const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        side: _focusSide(focus, fallback: border),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        minimumSize: const Size(48, 48),
        focusColor: focus.withValues(alpha: .2),
      ),
    ),
  );
}

/// Adds a visible ring only while a control has keyboard focus.
WidgetStateProperty<BorderSide?> _focusSide(
  Color focus, {
  Color fallback = const Color(0x00000000),
}) =>
    WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.focused)
        ? BorderSide(color: focus, width: 2.5)
        : (fallback == const Color(0x00000000)
            ? BorderSide.none
            : BorderSide(color: fallback, width: 1.2)));

String money(num amount) {
  final raw = amount.round().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < raw.length; i++) {
    buffer.write(raw[i]);
    final remaining = raw.length - i - 1;
    if (remaining > 0 && remaining % 3 == 0) buffer.write(',');
  }
  return 'UGX ${buffer.toString()}';
}

String compactMoney(num amount) {
  if (amount >= 1000000) return 'UGX ${(amount / 1000000).toStringAsFixed(1)}M';
  if (amount >= 1000) return 'UGX ${(amount / 1000).toStringAsFixed(0)}K';
  return money(amount);
}

String timeAgo(DateTime date) {
  final difference = DateTime.now().difference(date);
  if (difference.inMinutes < 1) return 'Just now';
  if (difference.inMinutes < 60) return '${difference.inMinutes} min ago';
  if (difference.inHours < 24) return '${difference.inHours} hr ago';
  return '${difference.inDays} days ago';
}

Color categoryColor(String category) {
  switch (category) {
    case 'Beverages':
      return AppColors.blue;
    case 'Snacks':
      return AppColors.amber;
    case 'Electronics':
      return AppColors.purple;
    case 'Stationery':
      return AppColors.green;
    default:
      return AppColors.cyan;
  }
}

extension ProductUi on Product {
  IconData get icon {
    switch (category) {
      case 'Beverages':
        return Icons.local_drink_rounded;
      case 'Snacks':
        return Icons.lunch_dining_rounded;
      case 'Electronics':
        return Icons.devices_rounded;
      case 'Stationery':
        return Icons.menu_book_rounded;
      default:
        return Icons.inventory_2_rounded;
    }
  }
}

class PageHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget? trailing;
  const PageHeader(
      {super.key, required this.title, required this.subtitle, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 17, 20, 15),
        child: Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title,
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -.6)),
            const SizedBox(height: 3),
            Text(subtitle,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: mutedOf(context))),
          ])),
          if (trailing != null) trailing!,
        ]),
      );
}

class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  const Panel(
      {super.key,
      required this.child,
      this.padding = const EdgeInsets.all(16),
      this.color});

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: color ?? surfaceOf(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: lineOf(context)),
          boxShadow: Theme.of(context).brightness == Brightness.dark
              ? const []
              : [
                  BoxShadow(
                      color: const Color(0xFF1B2B55).withOpacity(.035),
                      blurRadius: 18,
                      offset: const Offset(0, 7))
                ],
        ),
        child: child,
      );
}

class SectionTitle extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;
  const SectionTitle(this.title, {super.key, this.action, this.onAction});

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
            child: Text(title,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -.2))),
        if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
      ]);
}

class StatusPill extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;
  const StatusPill(
      {super.key, required this.label, required this.color, this.icon});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration:
            BoxDecoration(color: color.withOpacity(.11), borderRadius: BorderRadius.circular(30)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4)
          ],
          Text(label,
              style: TextStyle(
                  color: color,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: .1)),
        ]),
      );
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  const EmptyState(
      {super.key, required this.icon, required this.title, required this.message});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, color: mutedOf(context), size: 43),
            const SizedBox(height: 10),
            Text(title,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(message,
                textAlign: TextAlign.center,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: mutedOf(context), height: 1.4)),
          ]),
        ),
      );
}

class InlineEmpty extends StatelessWidget {
  final String text;
  const InlineEmpty({super.key, required this.text});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Text(text,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: mutedOf(context), fontStyle: FontStyle.italic)),
      );
}

/// Product thumbnail backed by the uploaded backend photo, with a graceful
/// category-icon fallback while the image loads or if it cannot be loaded.
class ProductAvatar extends StatelessWidget {
  final Product product;
  final Color color;
  final double size;
  final double radius;
  final String? baseUrl;

  const ProductAvatar({
    super.key,
    required this.product,
    required this.color,
    this.size = 48,
    this.radius = 14,
    this.baseUrl,
  });

  @override
  Widget build(BuildContext context) {
    final url = product.hasPhoto
        ? ApiService(baseUrl: baseUrl ?? ApiService.defaultBaseUrl)
            .resolveUrl(product.imageUrl)
        : null;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
          color: color.withOpacity(.11), borderRadius: BorderRadius.circular(radius)),
      clipBehavior: Clip.antiAlias,
      child: url == null
          ? Icon(product.icon, color: color, size: size * .48)
          : Image.network(
              url,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) =>
                  Icon(product.icon, color: color, size: size * .48),
              loadingBuilder: (context, child, progress) => progress == null
                  ? child
                  : Center(
                      child: SizedBox(
                        width: size * .35,
                        height: size * .35,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: color),
                      ),
                    ),
            ),
    );
  }
}

class MovementTile extends StatelessWidget {
  final StockMovement movement;
  const MovementTile({super.key, required this.movement});

  @override
  Widget build(BuildContext context) {
    final isIn = movement.quantity > 0;
    final color = movement.action == 'Product added'
        ? AppColors.blue
        : isIn
            ? AppColors.green
            : AppColors.red;
    final icon = movement.action == 'Product added'
        ? Icons.add_box_rounded
        : isIn
            ? Icons.south_west_rounded
            : Icons.north_east_rounded;
    final quantityText = '${movement.quantity > 0 ? '+' : ''}${movement.quantity}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Panel(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
        child: Row(children: [
          Container(
            width: 37,
            height: 37,
            decoration: BoxDecoration(
                color: color.withOpacity(.11),
                borderRadius: BorderRadius.circular(11)),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(movement.productName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 3),
              Text('${movement.action}  •  ${timeAgo(movement.createdAt)}',
                  style: Theme.of(context)
                      .textTheme
                      .labelSmall
                      ?.copyWith(color: mutedOf(context))),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(quantityText,
                style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 13)),
            const SizedBox(height: 3),
            Icon(Icons.cloud_done_rounded, color: AppColors.green, size: 14),
          ]),
        ]),
      ),
    );
  }
}

class BrandMark extends StatelessWidget {
  final double size;
  const BrandMark({super.key, this.size = 43});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [AppColors.blue, AppColors.cyan]),
          borderRadius: BorderRadius.circular(size * .32),
          boxShadow: [
            BoxShadow(
                color: AppColors.blue.withOpacity(.25),
                blurRadius: 15,
                offset: const Offset(0, 6))
          ],
        ),
        child: Icon(Icons.inventory_2_rounded,
            color: Colors.white, size: size * .51),
      );
}
