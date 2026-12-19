import 'package:flutter/material.dart';

import 'add_product_dialog.dart';
import 'api_service.dart';
import 'inventory_controller.dart';
import 'theme.dart';
import 'widgets/common/common.dart';

/// Role-specific home for ADMIN accounts. Keeps the StockFlow visual language
/// (navy/blue gradient panels) while exposing the administrative controls.
class AdminDashboardScreen extends StatelessWidget {
  final InventoryController controller;
  final ApiService api;
  final AuthResult session;
  final ValueChanged<int> onNavigate;
  final VoidCallback onAddStock;
  final VoidCallback onToggleTheme;
  final VoidCallback onLogout;
  final bool isDark;

  const AdminDashboardScreen({
    super.key,
    required this.controller,
    required this.api,
    required this.session,
    required this.onNavigate,
    required this.onAddStock,
    required this.onToggleTheme,
    required this.onLogout,
    required this.isDark,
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
                  subtitle: 'ADMIN CONTROL  •  ${session.email}',
                  onToggleTheme: onToggleTheme,
                  isDark: isDark,
                  onSignOut: onLogout,
                ),
                const SizedBox(height: 24),
                Text(greeting,
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(color: mutedOf(context))),
                const SizedBox(height: 3),
                Text('Your inventory, in control.',
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -.6)),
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
                  _ErrorBanner(message: controller.error!, onRetry: controller.refresh),
                ],
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(23),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [AppColors.navy, AppColors.blueDark, AppColors.blue],
                    ),
                    boxShadow: [
                      BoxShadow(
                          color: AppColors.blue.withOpacity(.23),
                          blurRadius: 23,
                          offset: const Offset(0, 11))
                    ],
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      const Expanded(
                        child: Text('ADMIN CONTROL CENTER',
                            style: TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.1)),
                      ),
                      AppStatusPill(
                        label: controller.error != null
                            ? 'Offline'
                            : loading
                                ? 'Syncing'
                                : 'Live data',
                        tone: controller.error != null
                            ? AppStatusTone.danger
                            : loading
                                ? AppStatusTone.info
                                : AppStatusTone.success,
                        icon: Icons.circle,
                        semanticsLabel: controller.error != null
                            ? 'Offline. ${controller.error}'
                            : 'Live data',
                      ),
                    ]),
                    const SizedBox(height: 10),
                    if (loading)
                      AppSkeleton(
                        width: 180,
                        height: 27,
                        base: Colors.white.withValues(alpha: .18),
                        highlight: Colors.white.withValues(alpha: .34),
                        borderRadius: BorderRadius.circular(8),
                      )
                    else
                      Text(money(controller.stockValue),
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 27,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -.8)),
                    const SizedBox(height: 4),
                    if (loading)
                      AppSkeleton(
                        width: 150,
                        height: 12,
                        base: Colors.white.withValues(alpha: .18),
                        highlight: Colors.white.withValues(alpha: .34),
                      )
                    else
                      Text(
                          '${controller.totalUnits} units across '
                          '${controller.products.length} products',
                          style: const TextStyle(color: Colors.white70, fontSize: 12)),
                    const SizedBox(height: 17),
                    Container(height: 1, color: Colors.white.withOpacity(.16)),
                    const SizedBox(height: 14),
                    Row(children: [
                      Expanded(
                        child: _AdminAction(
                          icon: Icons.add_box_rounded,
                          label: 'Add product',
                          onTap: () => showAddProductDialog(context, controller, api),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _AdminAction(
                          icon: Icons.add_rounded,
                          label: 'Add stock',
                          onTap: onAddStock,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _AdminAction(
                          icon: Icons.groups_rounded,
                          label: 'View users',
                          onTap: () => onNavigate(5),
                        ),
                      ),
                    ]),
                  ]),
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
                          label: 'Add product',
                          color: AppColors.green,
                          onTap: () =>
                              showAddProductDialog(context, controller, api))),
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
                          icon: Icons.groups_rounded,
                          label: 'Users',
                          color: AppColors.purple,
                          onTap: () => onNavigate(5))),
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

class _AdminAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _AdminAction(
      {required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => AppTappable(
        label: label,
        hint: 'Open $label',
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .14),
            borderRadius: BorderRadius.circular(15),
          ),
          child: Column(children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(height: 6),
            Text(label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w800)),
          ]),
        ),
      );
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

/// ADMIN-only team view. Reads all accounts from `GET /api/users`.
class AdminUsersScreen extends StatefulWidget {
  final ApiService api;
  final AuthResult session;
  const AdminUsersScreen(
      {super.key, required this.api, required this.session});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final _search = TextEditingController();
  List<AppUser> _users = <AppUser>[];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final users = await widget.api.getUsers();
      if (mounted) setState(() => _users = users);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Unable to load users.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final term = _search.text.trim().toLowerCase();
    final users = _users.where((user) {
      return term.isEmpty ||
          user.name.toLowerCase().contains(term) ||
          user.email.toLowerCase().contains(term);
    }).toList();
    final admins = _users.where((u) => u.isAdmin).length;

    return Column(children: [
      PageHeader(
        title: 'Users',
        subtitle: '$admins admin${admins == 1 ? '' : 's'}  •  ${_users.length} accounts',
        trailing: IconButton(
          tooltip: 'Refresh users',
          onPressed: _load,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 11),
        child: TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search_rounded),
            hintText: 'Search by name or email…',
          ),
        ),
      ),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
          child: _ErrorBanner(message: _error!, onRetry: _load),
        ),
      Expanded(
        child: _loading
            ? const Center(child: CircularProgressIndicator(color: AppColors.blue))
            : users.isEmpty
                ? const EmptyState(
                    icon: Icons.people_outline_rounded,
                    title: 'No users found',
                    message: 'Try another search or refresh the list.')
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 5, 20, 22),
                    itemCount: users.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) =>
                        _UserTile(user: users[index], isMe: users[index].id == widget.session.id),
                  ),
      ),
    ]);
  }
}

class _UserTile extends StatelessWidget {
  final AppUser user;
  final bool isMe;
  const _UserTile({required this.user, required this.isMe});

  @override
  Widget build(BuildContext context) {
    final color = user.isAdmin ? AppColors.purple : AppColors.blue;
    return Panel(
      padding: const EdgeInsets.all(13),
      child: Row(children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: color.withOpacity(.13),
            borderRadius: BorderRadius.circular(14),
          ),
          clipBehavior: Clip.antiAlias,
          child: user.avatarUrl != null && user.avatarUrl!.isNotEmpty
              ? Image.network(
                  ApiService().resolveUrl(user.avatarUrl)!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) =>
                      Icon(Icons.person_rounded, color: color, size: 22),
                )
              : Icon(Icons.person_rounded, color: color, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(
                child: Text(user.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.w800)),
              ),
              if (isMe) ...[
                const SizedBox(width: 6),
                const StatusPill(
                    label: 'YOU', color: AppColors.green),
              ],
            ]),
            const SizedBox(height: 3),
            Text(user.email,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context)
                    .textTheme
                    .labelSmall
                    ?.copyWith(color: mutedOf(context))),
            if (user.createdAt != null) ...[
              const SizedBox(height: 4),
              Text('Joined ${timeAgo(user.createdAt!)}',
                  style: Theme.of(context)
                      .textTheme
                      .labelSmall
                      ?.copyWith(color: mutedOf(context))),
            ],
          ]),
        ),
        const SizedBox(width: 8),
        StatusPill(
          label: user.role,
          color: color,
          icon: user.isAdmin ? Icons.shield_rounded : Icons.person_outline_rounded,
        ),
      ]),
    );
  }
}

