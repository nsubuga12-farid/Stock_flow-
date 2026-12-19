import 'package:flutter/material.dart';

import '../api_service.dart';
import '../biometric_service.dart';
import '../theme.dart';
import '../widgets/common/common.dart';

/// Account preferences and access control.
///
/// Reachable from the Settings tab (and highlighted with an admin icon for
/// ADMIN accounts) so presenters can inspect the current profile, promote or
/// demote other accounts, refresh their own role and sign out in one place.
class SettingsScreen extends StatefulWidget {
  final BiometricService biometric;
  final ApiService api;

  /// The signed-in account. When supplied, the profile and admin tools are
  /// shown; when omitted the screen still works as a preferences page.
  final AuthResult? session;

  /// Called after a role refresh so the app can swap admin screens/buttons
  /// immediately without asking the user to sign out and back in.
  final ValueChanged<String>? onRoleChanged;
  final VoidCallback? onLogout;

  const SettingsScreen({
    super.key,
    required this.biometric,
    required this.api,
    this.session,
    this.onRoleChanged,
    this.onLogout,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _checking = true;
  bool _supported = false;
  bool _enabled = false;
  bool _refreshingRole = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final supported = await widget.biometric.isSupported();
    final enabled = await widget.biometric.isEnabled();
    if (!mounted) return;
    setState(() {
      _supported = supported;
      // Never leave the toggle on for a device that cannot honour it.
      _enabled = supported && enabled;
      _checking = false;
    });
  }

  Future<void> _onChanged(bool value) async {
    if (!_supported) {
      _showUnsupported();
      return;
    }
    // Registration must succeed on the backend before the toggle is turned
    // on. Turning it off is always allowed.
    if (value) {
      try {
        await widget.api.webauthnRegisterWithBiometrics(
          authenticate: widget.biometric.authenticate,
        );
      } on BiometricAuthException catch (e) {
        _showMessage(e.message);
        return;
      } on ApiException catch (e) {
        _showMessage(
          'Could not register biometric login: ${e.message}. Please try again.',
        );
        return;
      } catch (_) {
        _showMessage('Could not register biometric login. Please try again.');
        return;
      }
    }
    await widget.biometric.setEnabled(value);
    if (!mounted) return;
    setState(() => _enabled = value);
    _showMessage(
      value ? 'Biometric login is enabled.' : 'Biometric login disabled.',
    );
  }

  /// Re-reads the role from the database and tells the app shell about it, so
  /// admin-only tabs and controls update without a new login.
  Future<void> _refreshRole() async {
    if (widget.onRoleChanged == null) return;
    setState(() => _refreshingRole = true);
    try {
      final user = await widget.api.getCurrentUser();
      if (!mounted) return;
      widget.onRoleChanged!(user.role);
      _showMessage('Access refreshed. Current role: ${user.role}.');
    } on ApiException catch (e) {
      _showMessage('Could not refresh your role: ${e.message}');
    } catch (_) {
      _showMessage('Could not refresh your role. Check your connection.');
    } finally {
      if (mounted) setState(() => _refreshingRole = false);
    }
  }

  Future<void> _openManageUsers() async {
    final session = widget.session;
    if (session == null) return;
    await showDialog<void>(
      context: context,
      builder: (_) => _ManageUsersDialog(
        api: widget.api,
        currentUserId: session.id,
        onRoleChanged: widget.onRoleChanged,
      ),
    );
  }

  void _showUnsupported() =>
      _showMessage(BiometricService.unsupportedMessage);

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final admin = session?.isAdmin ?? false;
    final roleColor = admin ? AppColors.purple : AppColors.blue;

    return CustomScrollView(slivers: [
      const SliverToBoxAdapter(
        child: PageHeader(
          title: 'Settings',
          subtitle: 'Account, access and sign-in preferences.',
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        sliver: SliverList.list(children: [
          if (session != null) ...[
            const SectionTitle('Your profile'),
            const SizedBox(height: 10),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: roleColor.withValues(alpha: .14),
                    child: Text(
                      session.initials,
                      style: TextStyle(
                          color: roleColor,
                          fontSize: 16,
                          fontWeight: FontWeight.w900),
                    ),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(session.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 3),
                        Text(session.email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: mutedOf(context))),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  StatusPill(
                    label: session.role,
                    color: roleColor,
                    icon: admin
                        ? Icons.shield_rounded
                        : Icons.person_outline_rounded,
                  ),
                ]),
                const SizedBox(height: 14),
                const Divider(height: 1),
                const SizedBox(height: 12),
                AppButton(
                  label: 'Refresh my role',
                  icon: Icons.refresh_rounded,
                  variant: AppButtonVariant.outlined,
                  loading: _refreshingRole,
                  onPressed: widget.onRoleChanged == null ? null : _refreshRole,
                ),
              ]),
            ),
            const SizedBox(height: 20),
          ],
          if (admin) ...[
            const SectionTitle('Administration'),
            const SizedBox(height: 10),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppColors.purple.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(Icons.admin_panel_settings_rounded,
                        color: AppColors.purple, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Admin mode is active',
                            style: TextStyle(
                                color: AppColors.purple,
                                fontWeight: FontWeight.w800,
                                fontSize: 15)),
                        const SizedBox(height: 3),
                        Text(
                          'You can add products, manage stock and change roles.',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: mutedOf(context), height: 1.35),
                        ),
                      ],
                    ),
                  ),
                  const StatusPill(
                      label: 'ON',
                      color: AppColors.success,
                      icon: Icons.check_circle_rounded),
                ]),
                const SizedBox(height: 15),
                AppButton(
                  label: 'Manage users & roles',
                  icon: Icons.groups_rounded,
                  expanded: true,
                  onPressed: _openManageUsers,
                ),
              ]),
            ),
            const SizedBox(height: 20),
          ],
          const SectionTitle('Security'),
          const SizedBox(height: 10),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Semantics(
                container: true,
                // ListTile paints its ink on the nearest Material ancestor.
                child: Material(
                  color: Colors.transparent,
                  child: SwitchListTile(
                    secondary: Icon(Icons.fingerprint_rounded,
                        color: _supported ? AppColors.blue : mutedOf(context),
                        size: 24),
                    title: const Text('Enable Biometric Login'),
                    subtitle: Text(_supported
                        ? 'Use Face ID or fingerprint to sign in faster.'
                        : 'This device does not support biometric sign-in.'),
                    value: _enabled,
                    onChanged: _checking ? null : _onChanged,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
              if (!_checking && _enabled) ...[
                const SizedBox(height: 8),
                Row(children: [
                  Icon(Icons.verified_user_rounded,
                      color: AppColors.success, size: 18),
                  const SizedBox(width: 7),
                  const Text(
                    'Biometric login is enabled',
                    style: TextStyle(
                        color: AppColors.success,
                        fontSize: 14,
                        fontWeight: FontWeight.w700),
                  ),
                ]),
              ],
              if (!_checking && !_supported) ...[
                const SizedBox(height: 6),
                Text(
                  BiometricService.unsupportedMessage,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: mutedOf(context), height: 1.4),
                ),
              ],
            ]),
          ),
          const SizedBox(height: 20),
          Panel(
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.lock_outline_rounded,
                  color: AppColors.blue, size: 21),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Your credentials stay on this device',
                        style: Theme.of(context)
                            .textTheme
                            .titleSmall
                            ?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(
                      'Biometrics only unlock a device credential that is '
                      'linked to your StockFlow account. You can still sign '
                      'in with your email and password at any time.',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: mutedOf(context), height: 1.45),
                    ),
                  ],
                ),
              ),
            ]),
          ),
          if (widget.onLogout != null) ...[
            const SizedBox(height: 22),
            AppButton(
              label: 'Log out',
              icon: Icons.logout_rounded,
              variant: AppButtonVariant.destructive,
              expanded: true,
              onPressed: widget.onLogout,
            ),
          ],
        ]),
      ),
    ]);
  }
}

/// ADMIN-only dialog backed by `GET /api/users` and `PUT /api/users/:id/role`.
class _ManageUsersDialog extends StatefulWidget {
  final ApiService api;
  final String currentUserId;
  final ValueChanged<String>? onRoleChanged;

  const _ManageUsersDialog({
    required this.api,
    required this.currentUserId,
    this.onRoleChanged,
  });

  @override
  State<_ManageUsersDialog> createState() => _ManageUsersDialogState();
}

class _ManageUsersDialogState extends State<_ManageUsersDialog> {
  List<AppUser> _users = <AppUser>[];
  bool _loading = true;
  String? _error;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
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

  Future<void> _changeRole(AppUser user) async {
    final nextRole = user.isAdmin ? 'USER' : 'ADMIN';
    setState(() => _busyId = user.id);
    try {
      final updated = await widget.api.updateUserRole(user.id, nextRole);
      if (!mounted) return;
      setState(() {
        _users = _users
            .map((item) => item.id == updated.id ? updated : item)
            .toList();
        _busyId = null;
      });
      // The backend blocks self-changes, but keep the shell in sync if that
      // rule ever changes.
      if (updated.id == widget.currentUserId) {
        widget.onRoleChanged?.call(updated.role);
      }
      _showMessage('${updated.name} is now ${updated.role}.');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busyId = null);
      _showMessage('Could not change role: ${e.message}');
    } catch (_) {
      if (!mounted) return;
      setState(() => _busyId = null);
      _showMessage('Could not change role. Check your connection.');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Manage users & roles'),
      content: SizedBox(
        width: 430,
        height: 430,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(
            'Promote or demote accounts. Your own role cannot be changed here.',
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: mutedOf(context)),
          ),
          const SizedBox(height: 12),
          if (_error != null) ...[
            Text(_error!, style: const TextStyle(color: AppColors.error)),
            const SizedBox(height: 8),
          ],
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.blue))
                : _users.isEmpty
                    ? const EmptyState(
                        icon: Icons.people_outline_rounded,
                        title: 'No users found',
                        message: 'Refresh to try again.')
                    : ListView.separated(
                        itemCount: _users.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 9),
                        itemBuilder: (context, index) {
                          final user = _users[index];
                          final isMe = user.id == widget.currentUserId;
                          final color =
                              user.isAdmin ? AppColors.purple : AppColors.blue;
                          return Panel(
                            padding: const EdgeInsets.all(10),
                            child: Row(children: [
                              CircleAvatar(
                                radius: 19,
                                backgroundColor: color.withValues(alpha: .14),
                                child: Icon(Icons.person_rounded,
                                    color: color, size: 19),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(children: [
                                      Flexible(
                                        child: Text(user.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleSmall
                                                ?.copyWith(
                                                    fontWeight: FontWeight.w800)),
                                      ),
                                      if (isMe) ...[
                                        const SizedBox(width: 5),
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
                                    const SizedBox(height: 5),
                                    StatusPill(
                                      label: user.role,
                                      color: color,
                                      icon: user.isAdmin
                                          ? Icons.shield_rounded
                                          : Icons.person_outline_rounded,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              SizedBox(
                                width: 104,
                                child: AppButton(
                                  label: user.isAdmin ? 'Demote' : 'Promote',
                                  variant: user.isAdmin
                                      ? AppButtonVariant.outlined
                                      : AppButtonVariant.tonal,
                                  loading: _busyId == user.id,
                                  onPressed: isMe ? null : () => _changeRole(user),
                                ),
                              ),
                            ]),
                          );
                        },
                      ),
          ),
        ]),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
