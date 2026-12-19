import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'add_product_dialog.dart';
import 'admin_screens.dart';
import 'api_service.dart';
import 'biometric_service.dart';
import 'inventory_controller.dart';
import 'screens/add_stock_screen.dart';
import 'screens/login_screen.dart';
import 'screens/settings_screen.dart';
import 'product_dialogs.dart';
import 'theme.dart';
import 'voice_assistant.dart';
import 'widgets/common/common.dart';

void main() => runApp(const StockFlowApp());

// -----------------------------------------------------------------------------
// STOCKFLOW — live backend-backed app with role-based routing
// -----------------------------------------------------------------------------

class StockFlowApp extends StatefulWidget {
  /// Optional injection point used by widget tests and custom deployments.
  final ApiService? api;
  const StockFlowApp({super.key, this.api});

  @override
  State<StockFlowApp> createState() => _StockFlowAppState();
}

class _StockFlowAppState extends State<StockFlowApp> {
  ThemeMode _themeMode = ThemeMode.system;

  void _toggleTheme() {
    setState(() => _themeMode =
        _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark);
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'StockFlow',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: _themeMode,
        home: AuthGate(
          api: widget.api,
          onToggleTheme: _toggleTheme,
          themeMode: _themeMode,
        ),
      );
}

/// Restores a stored JWT on startup, then routes to the login screen or to the
/// dashboard matching the role decoded from the session.
class AuthGate extends StatefulWidget {
  final ApiService? api;
  final VoidCallback onToggleTheme;
  final ThemeMode themeMode;
  const AuthGate(
      {super.key, this.api, required this.onToggleTheme, required this.themeMode});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final ApiService _api;
  AuthResult? _session;
  bool _checking = true;

  @override
  void initState() {
    super.initState();
    _api = widget.api ?? ApiService();
    _restore();
  }

  Future<void> _restore() async {
    try {
      final session = await _api.restoreSession();
      if (mounted) setState(() => _session = session);
    } on ApiException {
      // A stale token or an offline backend simply sends us to the login page.
    } catch (_) {
      // Same behaviour for connection errors.
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _logout() async {
    await _api.clearToken();
    if (mounted) setState(() => _session = null);
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      // Labelled loading state: the old bare spinner gave no indication of
      // what was happening (audit issue #14).
      return Scaffold(
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.navyDeep, AppColors.navy, AppColors.blueDark],
            ),
          ),
          child: Center(
            child: Semantics(
              label: 'Restoring your session',
              liveRegion: true,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const BrandMark(size: 62),
                const SizedBox(height: 18),
                const Text(
                  'Restoring your session...',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: 180,
                  child: AppSkeleton(
                    height: 5,
                    borderRadius: const BorderRadius.all(Radius.circular(3)),
                  ),
                ),
              ]),
            ),
          ),
        ),
      );
    }

    final session = _session;
    if (session == null) {
      return LoginScreen(
        api: _api,
        onAuthenticated: (result) => setState(() => _session = result),
      );
    }

    return RootShell(
      session: session,
      api: _api,
      onToggleTheme: widget.onToggleTheme,
      onLogout: _logout,
      isDark: widget.themeMode == ThemeMode.dark,
    );
  }
}

// -----------------------------------------------------------------------------
// ROOT + ROLE-BASED NAVIGATION
// -----------------------------------------------------------------------------

class RootShell extends StatefulWidget {
  final AuthResult session;
  final ApiService api;
  final VoidCallback onToggleTheme;
  final VoidCallback onLogout;
  final bool isDark;

  const RootShell({
    super.key,
    required this.session,
    required this.api,
    required this.onToggleTheme,
    required this.onLogout,
    required this.isDark,
  });

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  late final InventoryController _controller;
  final BiometricService _biometric = BiometricService();
  final VoiceAssistantService _voice = VoiceAssistantService();
  final ValueNotifier<String> _voiceSearch = ValueNotifier<String>('');

  /// The live session. Settings can refresh the role here without forcing a
  /// sign-out, so admin tabs and controls switch on immediately.
  late AuthResult _session;
  int selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _session = widget.session;
    _controller = InventoryController(widget.api);
    _controller.load();
  }

  @override
  void didUpdateWidget(RootShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session != widget.session) _session = widget.session;
  }

  @override
  void dispose() {
    _controller.dispose();
    _voiceSearch.dispose();
    _voice.dispose();
    super.dispose();
  }

  void _navigate(int index) => setState(() => selectedIndex = index);

  /// Applies a refreshed role from Settings and keeps the selected tab valid
  /// when the Users destination appears or disappears.
  void _applyRole(String role) {
    final normalized = role.trim().toUpperCase() == 'ADMIN' ? 'ADMIN' : 'USER';
    setState(() {
      final wasAdmin = _session.isAdmin;
      _session = _session.copyWith(role: normalized);
      final isAdmin = _session.isAdmin;
      if (!wasAdmin && isAdmin) {
        // The Users page is inserted before Settings and Add stock.
        if (selectedIndex == 6) {
          selectedIndex = 7;
        } else if (selectedIndex == 5) {
          selectedIndex = 6;
        }
      } else if (wasAdmin && !isAdmin) {
        // Those pages move back, so fall back to Home to keep the index valid.
        if (selectedIndex == 5 || selectedIndex == 7) selectedIndex = 0;
      }
    });
  }

  /// Applies a parsed voice command to the live inventory state.
  Future<void> _handleVoiceCommand(VoiceCommand command) async {
    final messenger = ScaffoldMessenger.of(context);
    switch (command.kind) {
      case VoiceCommandKind.search:
        _voiceSearch.value = command.item;
        _navigate(1);
        messenger.showSnackBar(
          SnackBar(content: Text('Searching for "${command.item}".')),
        );
        break;
      case VoiceCommandKind.addStock:
        final product = _controller.findProduct(command.item);
        if (product == null) {
          messenger.showSnackBar(SnackBar(
            content: Text('No product found for "${command.item}".'),
          ));
          return;
        }
        await showStockActionDialog(
          context,
          _controller,
          product,
          initialAction: 'Stock in',
          initialAmount: command.amount,
        );
        break;
      case VoiceCommandKind.lowStock:
        final count = _controller.lowCount;
        final message = 'You have $count items low on stock.';
        await _voice.speak(message);
        messenger.showSnackBar(SnackBar(content: Text(message)));
        break;
      case VoiceCommandKind.unknown:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final admin = _session.isAdmin;
    // The Add Stock page is appended after the existing destinations so every
    // current tab index stays unchanged. Recording movements is allowed for
    // both ADMIN and USER, so the entry point is shown to both roles.
    final addStockIndex = admin ? 7 : 6;
    void openAddStock() => _navigate(addStockIndex);
    final pages = <Widget>[
      if (admin)
        AdminDashboardScreen(
          controller: _controller,
          api: widget.api,
          session: _session,
          onNavigate: _navigate,
          onAddStock: openAddStock,
          onToggleTheme: widget.onToggleTheme,
          onLogout: widget.onLogout,
          isDark: widget.isDark,
        )
      else
        DashboardScreen(
          controller: _controller,
          onNavigate: _navigate,
          onAddStock: openAddStock,
          onToggleTheme: widget.onToggleTheme,
          onLogout: widget.onLogout,
          isDark: widget.isDark,
          user: _session,
        ),
      InventoryScreen(
        controller: _controller,
        api: widget.api,
        canManage: admin,
        searchQuery: _voiceSearch,
        onAddStock: openAddStock,
      ),
      ScanScreen(controller: _controller, api: widget.api),
      AlertsScreen(
        controller: _controller,
        api: widget.api,
        canManage: admin,
      ),
      ReportsScreen(controller: _controller),
      if (admin)
        AdminUsersScreen(api: widget.api, session: _session),
      SettingsScreen(
        biometric: _biometric,
        api: widget.api,
        session: _session,
        onRoleChanged: _applyRole,
        onLogout: widget.onLogout,
      ),
      AddStockScreen(controller: _controller),
    ];

    return Scaffold(
      body: SafeArea(
        child: Stack(children: [
          IndexedStack(index: selectedIndex, children: pages),
          if (selectedIndex == 0 || selectedIndex == 1)
            Positioned(
              right: 18,
              bottom: 22,
              child: VoiceAssistantFab(
                voice: _voice,
                onCommand: _handleVoiceCommand,
              ),
            ),
        ]),
      ),
      bottomNavigationBar: NavigationBar(
        height: 70,
        selectedIndex: selectedIndex,
        onDestinationSelected: _navigate,
        destinations: [
          const NavigationDestination(
              icon: Icon(Icons.space_dashboard_outlined),
              selectedIcon: Icon(Icons.space_dashboard_rounded),
              label: 'Home'),
          const NavigationDestination(
              icon: Icon(Icons.inventory_2_outlined),
              selectedIcon: Icon(Icons.inventory_2_rounded),
              label: 'Stock'),
          const NavigationDestination(
              icon: Icon(Icons.qr_code_scanner_rounded),
              selectedIcon: Icon(Icons.qr_code_scanner_rounded),
              label: 'Scan'),
          const NavigationDestination(
              icon: Icon(Icons.notifications_none_rounded),
              selectedIcon: Icon(Icons.notifications_rounded),
              label: 'Alerts'),
          const NavigationDestination(
              icon: Icon(Icons.insights_outlined),
              selectedIcon: Icon(Icons.insights_rounded),
              label: 'Insights'),
          if (admin)
            const NavigationDestination(
                icon: Icon(Icons.groups_outlined),
                selectedIcon: Icon(Icons.groups_rounded),
                label: 'Users'),
          // Prominent, always-visible entry point to Settings. ADMINs get a
          // shield icon with a badge so the admin tools are obvious on a phone.
          NavigationDestination(
              icon: admin
                  ? const Badge(
                      label: Text('A'),
                      child: Icon(Icons.admin_panel_settings_outlined))
                  : const Icon(Icons.settings_outlined),
              selectedIcon: Icon(admin
                  ? Icons.admin_panel_settings_rounded
                  : Icons.settings_rounded),
              label: 'Settings',
              tooltip: admin ? 'Settings & admin tools' : 'Settings'),
          // Recording movements is permitted for both roles, so this tab is
          // always present. It maps to the last page in [pages].
          const NavigationDestination(
              icon: Icon(Icons.add_box_outlined),
              selectedIcon: Icon(Icons.add_box_rounded),
              label: 'Add stock'),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// USER HOME DASHBOARD
// -----------------------------------------------------------------------------

class DashboardScreen extends StatelessWidget {
  final InventoryController controller;
  final ValueChanged<int> onNavigate;
  final VoidCallback onAddStock;
  final VoidCallback onToggleTheme;
  final VoidCallback onLogout;
  final bool isDark;
  final AuthResult user;

  const DashboardScreen({
    super.key,
    required this.controller,
    required this.onNavigate,
    required this.onAddStock,
    required this.onToggleTheme,
    required this.onLogout,
    required this.isDark,
    required this.user,
  });

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final now = DateTime.now();
          final greeting = now.hour < 12
              ? 'Good morning'
              : now.hour < 17
                  ? 'Good afternoon'
                  : 'Good evening';
          final loading = controller.loading && controller.products.isEmpty;
          return CustomScrollView(slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 17, 20, 28),
              sliver: SliverList.list(children: [
                AppHeader(
                  title: 'STOCKFLOW',
                  subtitle: 'SCAN  •  SYNC  •  ALERT',
                  onToggleTheme: onToggleTheme,
                  isDark: isDark,
                  onSignOut: onLogout,
                  notificationCount: controller.lowCount + controller.outCount,
                  onNotifications: () => onNavigate(3),
                ),
                const SizedBox(height: 24),
                Text(greeting,
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(color: mutedOf(context))),
                const SizedBox(height: 3),
                Text('Here is your stock overview.',
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -.6)),
                const SizedBox(height: 4),
                Text('Signed in as ${user.name}  •  ${user.role}',
                    style: Theme.of(context)
                        .textTheme
                        .labelSmall
                        ?.copyWith(color: mutedOf(context))),
                if (loading)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Semantics(
                      liveRegion: true,
                      child: Text('Loading inventory…',
                          style: Theme.of(context).textTheme.bodySmall),
                    ),
                  ),
                if (controller.error != null) ...[
                  const SizedBox(height: 12),
                  _ErrorBanner(
                      message: controller.error!, onRetry: controller.refresh),
                ],
                const SizedBox(height: 18),
                _InventoryValueCard(
                  value: controller.stockValue,
                  units: controller.totalUnits,
                  loading: loading,
                  error: controller.error,
                  onSync: () => controller.refresh(),
                ),
                const SizedBox(height: 17),
                Row(children: [
                  Expanded(
                      child: AppMetricTile(
                          label: 'Products',
                          value: '${controller.products.length}',
                          footnote: '${controller.totalUnits} total units',
                          icon: Icons.widgets_rounded,
                          color: AppColors.blue,
                          loading: loading)),
                  const SizedBox(width: 11),
                  Expanded(
                      child: AppMetricTile(
                          label: 'Low stock',
                          value: '${controller.lowCount}',
                          footnote: 'Below reorder level',
                          icon: Icons.warning_amber_rounded,
                          color: AppColors.amber,
                          loading: loading)),
                ]),
                const SizedBox(height: 11),
                Row(children: [
                  Expanded(
                      child: AppMetricTile(
                          label: 'Out of stock',
                          value: '${controller.outCount}',
                          footnote: 'Immediate attention',
                          icon: Icons.remove_shopping_cart_rounded,
                          color: AppColors.red,
                          loading: loading)),
                  const SizedBox(width: 11),
                  Expanded(
                      child: AppMetricTile(
                          label: 'Movements',
                          value: '${controller.totalMovements}',
                          footnote: 'Recorded on server',
                          icon: Icons.swap_horiz_rounded,
                          color: AppColors.purple,
                          loading: loading)),
                ]),
                const SizedBox(height: 25),
                const SectionTitle('Quick actions'),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                      child: AppQuickAction(
                          icon: Icons.qr_code_scanner_rounded,
                          label: 'Scan item',
                          color: AppColors.blue,
                          onTap: () => onNavigate(2))),
                  const SizedBox(width: 9),
                  Expanded(
                      child: AppQuickAction(
                          icon: Icons.add_box_rounded,
                          label: 'Add stock',
                          color: AppColors.green,
                          onTap: onAddStock)),
                  const SizedBox(width: 9),
                  Expanded(
                      child: AppQuickAction(
                          icon: Icons.notifications_active_rounded,
                          label: 'Alerts',
                          color: AppColors.amber,
                          onTap: () => onNavigate(3))),
                  const SizedBox(width: 9),
                  Expanded(
                      child: AppQuickAction(
                          icon: Icons.insights_rounded,
                          label: 'Insights',
                          color: AppColors.purple,
                          onTap: () => onNavigate(4))),
                ]),
                const SizedBox(height: 25),
                SectionTitle('Stock activity', action: 'Alerts', onAction: () => onNavigate(3)),
                const SizedBox(height: 5),
                if (controller.movements.isEmpty)
                  const EmptyState(
                      icon: Icons.history_rounded,
                      title: 'No stock activity yet',
                      message: 'Stock movements will appear here.')
                else
                  ...controller.movements.take(4).map((movement) => AppSemanticGroup(
                        label: '${movement.productName}, ${movement.action}, '
                            '${movement.quantity} units',
                        child: MovementTile(movement: movement),
                      )),
              ]),
            ),
          ]);
        },
      );
}

class _InventoryValueCard extends StatelessWidget {
  final double value;
  final int units;
  final bool loading;
  final String? error;
  final VoidCallback onSync;
  const _InventoryValueCard({
    required this.value,
    required this.units,
    required this.loading,
    required this.error,
    required this.onSync,
  });

  @override
  Widget build(BuildContext context) {
    // Status now reflects real controller state (audit issue #7). Previously
    // "LIVE DATA" / "Connected" were rendered even while an error banner showed.
    final offline = error != null;
    final tone = offline
        ? AppStatusTone.danger
        : loading
            ? AppStatusTone.info
            : AppStatusTone.success;
    final statusLabel = offline ? 'Offline' : loading ? 'Syncing' : 'Live data';
    final connectionIcon = offline
        ? Icons.cloud_off_rounded
        : loading
            ? Icons.sync_rounded
            : Icons.cloud_done_rounded;
    final connectionMessage = offline
        ? 'Backend unavailable — check connection'
        : loading
            ? 'Syncing with StockFlow API'
            : 'Connected to StockFlow API';
    final shimmerBase = Colors.white.withValues(alpha: .18);
    final shimmerHighlight = Colors.white.withValues(alpha: .34);

    return Semantics(
      container: true,
      label: 'Total inventory value: ${loading ? 'loading' : money(value)}. $statusLabel.',
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(23),
          gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.navy, AppColors.blueDark, AppColors.blue]),
          boxShadow: [
            BoxShadow(
                color: AppColors.blue.withValues(alpha: .23),
                blurRadius: 23,
                offset: const Offset(0, 11))
          ],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(
              child: Text('TOTAL INVENTORY VALUE',
                  style: TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1)),
            ),
            AppStatusPill(
              label: statusLabel,
              tone: tone,
              icon: Icons.circle,
              semanticsLabel: offline ? 'Offline. $error' : statusLabel,
            ),
          ]),
          const SizedBox(height: 12),
          if (loading)
            AppSkeleton(
                width: 180,
                height: 27,
                base: shimmerBase,
                highlight: shimmerHighlight,
                borderRadius: BorderRadius.circular(8))
          else
            Text(money(value),
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 27,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -.8)),
          const SizedBox(height: 5),
          if (loading)
            AppSkeleton(
                width: 140,
                height: 12,
                base: shimmerBase,
                highlight: shimmerHighlight)
          else
            Text('$units units across your inventory',
                style: const TextStyle(color: Colors.white70, fontSize: 12)),
          const SizedBox(height: 18),
          Container(height: 1, color: Colors.white.withValues(alpha: .16)),
          const SizedBox(height: 13),
          Row(children: [
            Icon(connectionIcon,
                color: offline ? Colors.white70 : const Color(0xFF75E5BF),
                size: 16),
            const SizedBox(width: 6),
            Expanded(
              child: Text(connectionMessage,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600)),
            ),
            AppTappable(
              label: loading ? 'Refreshing inventory' : 'Refresh inventory',
              hint: 'Reload stock from the server',
              onTap: onSync,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Text(loading ? 'Loading…' : 'Refresh',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w800)),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorBanner({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.errorContainer,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.error.withValues(alpha: .35)),
          ),
          child: Row(children: [
            const Icon(Icons.cloud_off_rounded, color: AppColors.error, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(message,
                  style: const TextStyle(
                      color: AppColors.error,
                      fontSize: 14,
                      fontWeight: FontWeight.w600)),
            ),
            AppButton(
                label: 'Retry',
                variant: AppButtonVariant.text,
                onPressed: onRetry),
          ]),
        ),
      );
}

// -----------------------------------------------------------------------------
// INVENTORY
// -----------------------------------------------------------------------------

class InventoryScreen extends StatefulWidget {
  final InventoryController controller;
  final ApiService api;
  final bool canManage;

  /// Shared with the voice assistant so a spoken "Search for ..." lands in
  /// this screen's search field even when the command came from Home.
  final ValueNotifier<String> searchQuery;

  /// Opens the Add Stock page. Available to every authenticated role because
  /// `POST /api/movements` is not admin-only on the backend.
  final VoidCallback onAddStock;

  const InventoryScreen(
      {super.key,
      required this.controller,
      required this.api,
      required this.canManage,
      required this.searchQuery,
      required this.onAddStock});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  final TextEditingController _search = TextEditingController();
  String _filter = 'All';
  String _category = 'All categories';

  @override
  void initState() {
    super.initState();
    _search.text = widget.searchQuery.value;
    widget.searchQuery.addListener(_onVoiceSearchChanged);
  }

  @override
  void dispose() {
    widget.searchQuery.removeListener(_onVoiceSearchChanged);
    _search.dispose();
    super.dispose();
  }

  void _onVoiceSearchChanged() {
    if (_search.text != widget.searchQuery.value) {
      setState(() => _search.text = widget.searchQuery.value);
    }
  }

  void _clearSearch() {
    _search.clear();
    widget.searchQuery.value = '';
    FocusScope.of(context).unfocus();
    setState(() {});
  }

  List<Product> _filteredProducts() {
    final term = _search.text.trim().toLowerCase();
    return widget.controller.products.where((p) {
      final matchesFilter = _filter == 'All' ||
          (_filter == 'Low stock' && p.status == 'low') ||
          (_filter == 'Out of stock' && p.status == 'out');
      final matchesCategory =
          _category == 'All categories' || p.category == _category;
      final matchesSearch = term.isEmpty ||
          p.name.toLowerCase().contains(term) ||
          p.sku.toLowerCase().contains(term) ||
          p.barcode.toLowerCase().contains(term);
      return matchesFilter && matchesCategory && matchesSearch;
    }).toList();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: widget.controller,
        builder: (context, _) {
          final products = _filteredProducts();
          return Column(children: [
            PageHeader(
              title: 'Inventory',
              subtitle:
                  '${widget.controller.products.length} products  •  ${widget.controller.totalUnits} units',
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                    tooltip: 'Refresh',
                    onPressed: widget.controller.refresh,
                    icon: const Icon(Icons.refresh_rounded)),
                AppButton(
                  label: 'Add stock',
                  icon: Icons.add_rounded,
                  onPressed: widget.onAddStock,
                ),
                if (widget.canManage)
                  AppButton(
                    label: 'Add',
                    icon: Icons.inventory_2_rounded,
                    onPressed: () => showAddProductDialog(
                        context, widget.controller, widget.api),
                  ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 11),
              child: AppTextField(
                label: 'Search inventory',
                hint: 'Search name, SKU or barcode…',
                controller: _search,
                onChanged: (value) {
                  widget.searchQuery.value = value;
                  setState(() {});
                },
                prefixIcon: const Icon(Icons.search_rounded),
                // Real clear action replaces the dead "tune" icon.
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: _clearSearch,
                      ),
              ),
            ),
            SizedBox(
              height: 39,
              child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 20), children: [
                _FilterChip(
                    label: 'All',
                    selected: _filter == 'All',
                    onTap: () => setState(() => _filter = 'All')),
                _FilterChip(
                    label: 'Low stock',
                    selected: _filter == 'Low stock',
                    onTap: () => setState(() => _filter = 'Low stock')),
                _FilterChip(
                    label: 'Out of stock',
                    selected: _filter == 'Out of stock',
                    onTap: () => setState(() => _filter = 'Out of stock')),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 7, 20, 6),
              child: Row(children: [
                Text('${products.length} results',
                    style: Theme.of(context)
                        .textTheme
                        .labelMedium
                        ?.copyWith(color: mutedOf(context), fontWeight: FontWeight.w700)),
                const Spacer(),
                DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _category,
                    isDense: true,
                    style: Theme.of(context).textTheme.labelMedium,
                    items: const [
                      'All categories',
                      'Beverages',
                      'Snacks',
                      'Electronics',
                      'Stationery'
                    ]
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: (v) =>
                        setState(() => _category = v ?? 'All categories'),
                  ),
                ),
              ]),
            ),
            Expanded(
              child: widget.controller.loading && products.isEmpty
                  ? Semantics(
                      label: 'Loading products',
                      liveRegion: true,
                      child: const Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AppSkeleton(width: 220, height: 18),
                            SizedBox(height: 12),
                            AppSkeleton(width: 180, height: 12),
                          ],
                        ),
                      ),
                    )
                  : products.isEmpty
                      ? const EmptyState(
                          icon: Icons.search_off_rounded,
                          title: 'No products found',
                          message: 'Try another search or change the filters.')
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(20, 5, 20, 22),
                          itemCount: products.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (context, index) => _ProductCard(
                            product: products[index],
                            baseUrl: widget.api.baseUrl,
                            onTap: () => showProductDetails(
                              context,
                              widget.controller,
                              widget.api,
                              products[index],
                              canManage: widget.canManage,
                            ),
                          ),
                        ),
            ),
          ]);
        },
      );
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _FilterChip(
      {required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          label: Text(label),
          selected: selected,
          showCheckmark: false,
          onSelected: (_) => onTap(),
          labelStyle: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : null),
          selectedColor: AppColors.blue,
          side: BorderSide(color: selected ? AppColors.blue : lineOf(context)),
          backgroundColor: surfaceOf(context),
          visualDensity: VisualDensity.compact,
        ),
      );
}

class _ProductCard extends StatelessWidget {
  final Product product;
  final String baseUrl;
  final VoidCallback onTap;
  const _ProductCard(
      {required this.product, required this.baseUrl, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = product.status == 'out'
        ? AppColors.red
        : product.status == 'low'
            ? AppColors.amber
            : AppColors.green;
    final progress = product.reorderLevel <= 0
        ? 1.0
        : (product.qty / (product.reorderLevel * 2)).clamp(0.0, 1.0);
    return AppTappable(
      label: 'Open ${product.name}, ${stockStatusLabel(product.status)}, '
          '${product.qty} units',
      hint: 'Shows stock details and actions',
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Panel(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          ProductAvatar(
              product: product, color: color, baseUrl: baseUrl),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(product.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 3),
              Text('${product.sku}  •  ${product.category}',
                  style: Theme.of(context)
                      .textTheme
                      .labelSmall
                      ?.copyWith(color: mutedOf(context))),
              const SizedBox(height: 9),
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 5,
                    backgroundColor: color.withOpacity(.12),
                    valueColor: AlwaysStoppedAnimation(color)),
              ),
              const SizedBox(height: 6),
              Row(children: [
                AppStatusPill.stock(product.status),
                const SizedBox(width: 7),
                Icon(Icons.qr_code_2_rounded, size: 12, color: mutedOf(context)),
                const SizedBox(width: 3),
                Expanded(
                    child: Text(product.barcode,
                        style: Theme.of(context)
                            .textTheme
                            .labelSmall
                            ?.copyWith(color: mutedOf(context)))),
              ]),
            ],
          )),
          const SizedBox(width: 9),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('${product.qty}',
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w900, color: color)),
            Text('units',
                style: Theme.of(context)
                    .textTheme
                    .labelSmall
                    ?.copyWith(color: mutedOf(context))),
            const SizedBox(height: 5),
            Icon(Icons.chevron_right_rounded,
                color: mutedOf(context), size: 19),
          ]),
        ]),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// SCAN — barcode lookup through the backend, with manual entry
// -----------------------------------------------------------------------------

class ScanScreen extends StatefulWidget {
  final InventoryController controller;
  final ApiService api;
  const ScanScreen({super.key, required this.controller, required this.api});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final TextEditingController _codeController = TextEditingController();
  final FocusNode _manualFocus = FocusNode();
  bool torchOn = false;
  bool _looking = false;

  @override
  void dispose() {
    _codeController.dispose();
    _manualFocus.dispose();
    super.dispose();
  }

  Future<void> _lookup() async {
    setState(() => _looking = true);
    try {
      final product =
          await widget.api.lookupProduct(_codeController.text);
      if (!mounted) return;
      if (product == null) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('No product matched that SKU or barcode.')));
        return;
      }
      showProductDetails(context, widget.controller, widget.api, product);
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Barcode lookup failed.')));
      }
    } finally {
      if (mounted) setState(() => _looking = false);
    }
  }

  void _focusManual() {
    final context = _manualFocus.context;
    if (context != null) {
      Scrollable.ensureVisible(context,
          duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    }
    FocusScope.of(this.context).requestFocus(_manualFocus);
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Scan products',
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w900, letterSpacing: -.5)),
          const SizedBox(height: 4),
          Text('Identify an item and update stock instantly.',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: mutedOf(context))),
          const SizedBox(height: 19),
          Container(
            height: 340,
            width: double.infinity,
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(25),
                gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.navy, AppColors.navyDeep]),
                boxShadow: [
                  BoxShadow(
                      color: AppColors.navy.withOpacity(.18),
                      blurRadius: 20,
                      offset: const Offset(0, 10))
                ]),
            child: Stack(children: [
              Positioned.fill(
                  child: Opacity(
                      opacity: .08,
                      child: CustomPaint(painter: _ScannerGridPainter()))),
              Positioned(
                  top: 17,
                  left: 17,
                  child: AppStatusPill(
                      label: 'Lookup preview',
                      tone: AppStatusTone.info,
                      icon: Icons.circle)),
              Center(
                  child: SizedBox(
                width: 260,
                height: 175,
                child: Stack(children: [
                  Positioned.fill(
                      child: CustomPaint(painter: _ScanCornersPainter())),
                  Positioned(
                      left: 8,
                      right: 8,
                      top: 85,
                      child: Container(
                          height: 2,
                          decoration: BoxDecoration(
                              gradient: const LinearGradient(colors: [
                                Colors.transparent,
                                Color(0xFF55C8FF),
                                Colors.transparent
                              ]),
                              boxShadow: [
                                BoxShadow(
                                    color: AppColors.cyan.withOpacity(.8),
                                    blurRadius: 10)
                              ]))),
                  const Center(
                      child: Icon(Icons.qr_code_2_rounded,
                          color: Colors.white12, size: 118)),
                ]),
              )),
              Positioned(
                left: 0,
                right: 0,
                bottom: 22,
                child: Column(children: [
                  const Text('Barcode lookup via API',
                      style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 14)),
                  const SizedBox(height: 5),
                  Text(
                      'Enter a SKU or barcode below, or connect a camera scanner package for live capture.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: Colors.white.withOpacity(.6), fontSize: 11)),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 15),
          Row(children: [
            Expanded(
                child: _ScanTool(
                    icon: torchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                    label: 'Flash preview',
                    active: torchOn,
                    onTap: () => setState(() => torchOn = !torchOn))),
            const SizedBox(width: 10),
            Expanded(
                child: _ScanTool(
                    icon: Icons.keyboard_rounded,
                    label: 'Manual entry',
                    onTap: _focusManual)),
          ]),
          const SizedBox(height: 22),
          const SectionTitle('Find by code'),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: AppTextField(
                label: 'SKU or barcode',
                hint: 'Enter SKU or barcode',
                controller: _codeController,
                focusNode: _manualFocus,
                textCapitalization: TextCapitalization.characters,
                onSubmitted: (_) => _lookup(),
                prefixIcon: const Icon(Icons.qr_code_2_rounded),
                suffixIcon: _codeController.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear code',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _codeController.clear();
                          setState(() {});
                        },
                      ),
              ),
            ),
            const SizedBox(width: 9),
            AppButton(
              label: 'Lookup',
              icon: Icons.search_rounded,
              onPressed: _lookup,
              loading: _looking,
              semanticsLabel: 'Look up the entered SKU or barcode',
            ),
          ]),
          const SizedBox(height: 20),
          Panel(
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.tips_and_updates_outlined,
                  color: AppColors.blue, size: 21),
              const SizedBox(width: 10),
              Expanded(
                  child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Fast stock control',
                      style: Theme.of(context)
                          .textTheme
                          .titleSmall
                          ?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(
                      'After identifying a product, choose Stock In, Stock Out, or Adjust. Every action is recorded by the server.',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: mutedOf(context), height: 1.45)),
                ],
              )),
            ]),
          ),
        ]),
      );
}

class _ScanTool extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;
  const _ScanTool(
      {required this.icon, required this.label, required this.onTap,
      this.active = false});

  @override
  Widget build(BuildContext context) => AppTappable(
        label: label,
        hint: 'Scan screen tool',
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Panel(
            padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 4),
            child: Column(children: [
              Icon(icon,
                  color: active
                      ? AppColors.blue
                      : Theme.of(context).colorScheme.onSurface,
                  size: 20),
              const SizedBox(height: 6),
              Text(label,
                  textAlign: TextAlign.center,
                  style: Theme.of(context)
                      .textTheme
                      .labelSmall
                      ?.copyWith(fontWeight: FontWeight.w700)),
            ])),
      );
}

class _ScannerGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withOpacity(.12)
      ..strokeWidth = .5;
    for (double x = 0; x < size.width; x += 24) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += 24) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ScanCornersPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF59C9FF)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    const corner = 26.0;
    final path = Path()
      ..moveTo(0, corner)
      ..lineTo(0, 0)
      ..lineTo(corner, 0)
      ..moveTo(size.width - corner, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, corner)
      ..moveTo(size.width, size.height - corner)
      ..lineTo(size.width, size.height)
      ..lineTo(size.width - corner, size.height)
      ..moveTo(corner, size.height)
      ..lineTo(0, size.height)
      ..lineTo(0, size.height - corner);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// -----------------------------------------------------------------------------
// ALERTS + REFRESH CENTRE
// -----------------------------------------------------------------------------

class AlertsScreen extends StatelessWidget {
  final InventoryController controller;
  final ApiService api;
  final bool canManage;
  const AlertsScreen(
      {super.key,
      required this.controller,
      required this.api,
      required this.canManage});

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final out = controller.products
              .where((p) => p.status == 'out')
              .toList();
          final low = controller.products
              .where((p) => p.status == 'low')
              .toList();
          return CustomScrollView(slivers: [
            SliverToBoxAdapter(
                child: PageHeader(
                    title: 'Alerts & sync',
                    subtitle:
                        '${out.length + low.length} inventory alerts need attention')),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 25),
              sliver: SliverList.list(children: [
                _AlertSummary(
                    out: out.length,
                    low: low.length,
                    movements: controller.totalMovements),
                const SizedBox(height: 18),
                SectionTitle(stockStatusLabel('out')),
                const SizedBox(height: 9),
                if (out.isEmpty)
                  const InlineEmpty(
                      text: 'No products are completely out of stock.'),
                ...out.map((p) => _AlertProductTile(
                      product: p,
                      color: AppColors.red,
                      message: 'No units remaining',
                      onReorder: () => showStockActionDialog(
                          context, controller, p,
                          initialAction: 'Stock in'),
                    )),
                const SizedBox(height: 14),
                SectionTitle(stockStatusLabel('low')),
                const SizedBox(height: 9),
                if (low.isEmpty)
                  const InlineEmpty(
                      text: 'All other products are above their reorder level.'),
                ...low.map((p) => _AlertProductTile(
                      product: p,
                      color: AppColors.amber,
                      message: 'Only ${p.qty} units  •  reorder at ${p.reorderLevel}',
                      onReorder: () => showStockActionDialog(
                          context, controller, p,
                          initialAction: 'Stock in'),
                    )),
                const SizedBox(height: 18),
                const SectionTitle('Synchronization centre'),
                const SizedBox(height: 9),
                _SyncPanel(controller: controller),
              ]),
            ),
          ]);
        },
      );
}

class _AlertSummary extends StatelessWidget {
  final int out;
  final int low;
  final int movements;
  const _AlertSummary(
      {required this.out, required this.low, required this.movements});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(17),
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(19), color: AppColors.navy),
        child: Row(children: [
          Expanded(
              child: _AlertCount(
                  label: stockStatusLabel('out'),
                  value: out,
                  color: const Color(0xFFFF8790))),
          Container(width: 1, height: 42, color: Colors.white24),
          Expanded(
              child: _AlertCount(
                  label: stockStatusLabel('low'),
                  value: low,
                  color: const Color(0xFFFFC76B))),
          Container(width: 1, height: 42, color: Colors.white24),
          Expanded(
              child: _AlertCount(
                  label: 'Movements',
                  value: movements,
                  color: const Color(0xFF91C2FF))),
        ]),
      );
}

class _AlertCount extends StatelessWidget {
  final String label;
  final int value;
  final Color color;
  const _AlertCount(
      {required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) => Column(children: [
        Text('$value',
            style: TextStyle(
                color: color, fontSize: 23, fontWeight: FontWeight.w900)),
        const SizedBox(height: 2),
        Text(label,
            style: const TextStyle(
                color: Colors.white70,
                fontSize: 12,
                fontWeight: FontWeight.w700)),
      ]);
}

class _AlertProductTile extends StatelessWidget {
  final Product product;
  final Color color;
  final String message;
  final VoidCallback onReorder;
  const _AlertProductTile(
      {required this.product,
      required this.color,
      required this.message,
      required this.onReorder});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: AppSemanticGroup(
          label: '${product.name}. ${stockStatusLabel(product.status)}. $message',
          child: Panel(
            padding: const EdgeInsets.all(13),
            child: Row(children: [
              Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                      color: color.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(12)),
                  child: Icon(product.icon, color: color, size: 21)),
              const SizedBox(width: 10),
              Expanded(
                  child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(product.name,
                      style: Theme.of(context)
                          .textTheme
                          .titleSmall
                          ?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 3),
                  Row(children: [
                    AppStatusPill.stock(product.status, compact: true),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(message,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelSmall),
                    ),
                  ]),
                ],
              )),
              AppButton(
                label: 'Restock',
                variant: AppButtonVariant.text,
                onPressed: onReorder,
                semanticsLabel: 'Restock ${product.name}',
              ),
            ]),
          ),
        ),
      );
}

class _SyncPanel extends StatefulWidget {
  final InventoryController controller;
  const _SyncPanel({required this.controller});

  @override
  State<_SyncPanel> createState() => _SyncPanelState();
}

class _SyncPanelState extends State<_SyncPanel> {
  bool _syncing = false;

  Future<void> _runSync() async {
    if (_syncing) return;
    setState(() => _syncing = true);
    await widget.controller.refresh();
    if (mounted) setState(() => _syncing = false);
  }

  @override
  Widget build(BuildContext context) {
    final error = widget.controller.error;
    final offline = error != null;
    final last = widget.controller.lastUpdated;
    return Panel(
      child: Semantics(
        container: true,
        label: offline
            ? 'Backend connection offline. $error'
            : _syncing
                ? 'Syncing with the backend'
                : 'Backend connection live. Last synced '
                    '${last == null ? 'never' : timeAgo(last)}',
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.cloud_sync_rounded,
                color: offline ? AppColors.error : AppColors.blue, size: 22),
            const SizedBox(width: 9),
            Expanded(
                child: Text('Backend connection',
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.w800))),
            AppStatusPill(
              label: offline ? 'Offline' : _syncing ? 'Syncing' : 'Live data',
              tone: offline
                  ? AppStatusTone.danger
                  : _syncing
                      ? AppStatusTone.info
                      : AppStatusTone.success,
              icon: Icons.circle,
            ),
          ]),
          const SizedBox(height: 13),
          // Real injected base URL, not the hard-coded default.
          _SyncLine(
              label: 'API base URL',
              value: widget.controller.api.baseUrl.replaceFirst('http://', ''),
              icon: Icons.link_rounded),
          const SizedBox(height: 9),
          // Real sync timestamp replaces the fabricated "0 pending changes".
          _SyncLine(
              label: 'Last synced',
              value: last == null ? 'Not yet synced' : timeAgo(last),
              icon: Icons.schedule_rounded),
          const SizedBox(height: 14),
          AppButton(
            label: _syncing ? 'Refreshing…' : 'Refresh from server',
            icon: Icons.sync_rounded,
            variant: AppButtonVariant.outlined,
            onPressed: _runSync,
            loading: _syncing,
            expanded: true,
          ),
        ]),
      ),
    );
  }
}

class _SyncLine extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  const _SyncLine(
      {required this.label, required this.value, required this.icon});

  @override
  Widget build(BuildContext context) => Row(children: [
        Icon(icon, color: mutedOf(context), size: 16),
        const SizedBox(width: 8),
        Expanded(
            child: Text(label,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: mutedOf(context)))),
        Flexible(
          child: Text(value,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context)
                  .textTheme
                  .labelMedium
                  ?.copyWith(fontWeight: FontWeight.w800)),
        ),
      ]);
}

// -----------------------------------------------------------------------------
// INSIGHTS / REPORTS
// -----------------------------------------------------------------------------

class ReportsScreen extends StatelessWidget {
  final InventoryController controller;
  const ReportsScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final categories = <String, int>{};
          for (final p in controller.products) {
            categories[p.category] = (categories[p.category] ?? 0) + p.qty;
          }
          final sorted = categories.entries.toList()
            ..sort((a, b) => b.value.compareTo(a.value));
          final reorder = controller.products
              .where((p) => p.status != 'healthy')
              .toList();
          final suggestedBudget = reorder.fold<double>(
              0,
              (sum, p) =>
                  sum +
                  math.max(0, p.reorderLevel * 2 - p.qty).toDouble() *
                      p.costPrice);
          final maxCategory = sorted.isEmpty ? 1 : sorted.first.value;
          return CustomScrollView(slivers: [
            const SliverToBoxAdapter(
                child: PageHeader(
                    title: 'Insights',
                    subtitle: 'Understand your inventory at a glance.')),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
              sliver: SliverList.list(children: [
                Container(
                  padding: const EdgeInsets.all(19),
                  decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(21),
                      gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [AppColors.navy, AppColors.blueDark])),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('INVENTORY AT COST',
                        style: TextStyle(
                            color: Colors.white70,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1)),
                    const SizedBox(height: 9),
                    Text(money(controller.stockValue),
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 27,
                            fontWeight: FontWeight.w900)),
                    const SizedBox(height: 8),
                    Text(
                        'Potential sales value: ${compactMoney(controller.potentialSalesValue)}',
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 11)),
                    const SizedBox(height: 16),
                    Row(children: [
                      _InsightMini(
                          label: 'Products',
                          value: '${controller.products.length}'),
                      const SizedBox(width: 20),
                      _InsightMini(
                          label: 'Units', value: '${controller.totalUnits}'),
                      const SizedBox(width: 20),
                      _InsightMini(
                          label: 'Movements',
                          value: '${controller.totalMovements}'),
                    ]),
                  ]),
                ),
                const SizedBox(height: 20),
                const SectionTitle('Stock by category'),
                const SizedBox(height: 10),
                Panel(child: Column(children: [
                  if (sorted.isEmpty)
                    const InlineEmpty(text: 'Add products to see category insights.'),
                  ...sorted.map((entry) {
                    final color = categoryColor(entry.key);
                    final progress = entry.value / maxCategory;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Column(children: [
                        Row(children: [
                          Expanded(
                              child: Text(entry.key,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(fontWeight: FontWeight.w700))),
                          Text('${entry.value} units',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                      color: mutedOf(context),
                                      fontWeight: FontWeight.w700)),
                        ]),
                        const SizedBox(height: 7),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: LinearProgressIndicator(
                              value: progress,
                              minHeight: 8,
                              backgroundColor: color.withOpacity(.12),
                              valueColor: AlwaysStoppedAnimation(color)),
                        ),
                      ]),
                    );
                  }),
                ])),
                const SizedBox(height: 20),
                const SectionTitle('Reorder recommendations'),
                const SizedBox(height: 10),
                Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('ESTIMATED PURCHASE BUDGET',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: mutedOf(context),
                          letterSpacing: .8,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text(money(suggestedBudget),
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w900, color: AppColors.blue)),
                  const SizedBox(height: 4),
                  Text(
                      '${reorder.length} products need attention. Suggested quantity takes stock to roughly twice the reorder level.',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: mutedOf(context), height: 1.4)),
                  const SizedBox(height: 13),
                  if (reorder.isEmpty)
                    const InlineEmpty(text: 'No reorder recommendations right now.'),
                  ...reorder.map((p) {
                    final recommended = math.max(0, p.reorderLevel * 2 - p.qty);
                    return Padding(
                      padding: const EdgeInsets.only(top: 9),
                      child: Row(children: [
                        Icon(p.icon, color: AppColors.amber, size: 19),
                        const SizedBox(width: 9),
                        Expanded(
                            child: Text(p.name,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(fontWeight: FontWeight.w700))),
                        Text('+$recommended',
                            style: const TextStyle(
                                color: AppColors.green,
                                fontWeight: FontWeight.w900,
                                fontSize: 12)),
                        const SizedBox(width: 8),
                        Text(money(recommended * p.costPrice),
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(color: mutedOf(context))),
                      ]),
                    );
                  }),
                ])),
              ]),
            ),
          ]);
        },
      );
}

class _InsightMini extends StatelessWidget {
  final String label;
  final String value;
  const _InsightMini({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w900)),
          Text(label,
              style: const TextStyle(color: Colors.white70, fontSize: 10)),
        ]),
      );
}
