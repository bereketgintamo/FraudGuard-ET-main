import 'package:flutter/material.dart';

import '../services/auth_store.dart';
import '../services/backend_api.dart';

class AdminUserManagementScreen extends StatefulWidget {
  const AdminUserManagementScreen({super.key});

  @override
  State<AdminUserManagementScreen> createState() =>
      _AdminUserManagementScreenState();
}

class _AdminUserManagementScreenState extends State<AdminUserManagementScreen> {
  static const _roles = [
    'user',
    'super_admin',
    'provider_manager',
    'community_moderator',
  ];

  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _accounts = [];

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
      final accounts = await BackendApi.instance.adminAccountRoles();
      if (!mounted) return;
      setState(() {
        _accounts = accounts;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  Future<void> _save(
    Map<String, dynamic> account, {
    required String role,
    required bool isActive,
  }) async {
    try {
      await BackendApi.instance.updateAdminAccount(
        (account['id'] as num).toInt(),
        role: role,
        isActive: isActive,
      );
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString())),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = AuthStore.instance.user?['id'];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Account roles and status'),
        actions: [
          IconButton(
            onPressed: _load,
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!),
                      const SizedBox(height: 8),
                      FilledButton(
                        onPressed: _load,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'Accounts are identified by an internal number here. '
                          'Emails, messages, receipts, and financial records '
                          'are not shown. Role changes revoke existing sessions.',
                        ),
                      ),
                    ),
                    for (final account in _accounts)
                      _AccountRoleCard(
                        account: account,
                        isCurrentUser: account['id'] == currentUserId,
                        roles: _roles,
                        onSave: (role, active) => _save(
                          account,
                          role: role,
                          isActive: active,
                        ),
                      ),
                  ],
                ),
    );
  }
}

class _AccountRoleCard extends StatefulWidget {
  const _AccountRoleCard({
    required this.account,
    required this.isCurrentUser,
    required this.roles,
    required this.onSave,
  });

  final Map<String, dynamic> account;
  final bool isCurrentUser;
  final List<String> roles;
  final Future<void> Function(String role, bool isActive) onSave;

  @override
  State<_AccountRoleCard> createState() => _AccountRoleCardState();
}

class _AccountRoleCardState extends State<_AccountRoleCard> {
  late String _role;
  late bool _isActive;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _role = _normalizedRole(widget.account['role'] as String? ?? 'user');
    _isActive = widget.account['is_active'] == true;
  }

  String _normalizedRole(String role) => role == 'admin' ? 'super_admin' : role;

  String get _displayRole => switch (_role) {
        'super_admin' => 'Super Admin',
        'provider_manager' => 'Provider Manager',
        'community_moderator' => 'Community Moderator',
        _ => 'Customer',
      };

  bool get _changed =>
      _role != _normalizedRole(widget.account['role'] as String? ?? 'user') ||
      _isActive != (widget.account['is_active'] == true);

  Future<void> _save() async {
    setState(() => _saving = true);
    await widget.onSave(_role, _isActive);
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final id = (widget.account['id'] as num).toInt();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Account #$id'),
              subtitle: Text(_displayRole),
              trailing: Text(
                widget.account['is_active'] == true ? 'Active' : 'Disabled',
              ),
            ),
            DropdownButtonFormField<String>(
              initialValue: _role,
              decoration: const InputDecoration(labelText: 'Role'),
              items: widget.roles
                  .map(
                    (role) => DropdownMenuItem(
                      value: role,
                      child: Text(
                        switch (role) {
                          'super_admin' => 'Super Admin',
                          'provider_manager' => 'Provider Manager',
                          'community_moderator' => 'Community Moderator',
                          _ => 'Customer',
                        },
                      ),
                    ),
                  )
                  .toList(),
              onChanged: _saving
                  ? null
                  : (value) {
                      if (value != null) setState(() => _role = value);
                    },
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Account active'),
              value: _isActive,
              onChanged: _saving
                  ? null
                  : (value) {
                      setState(() => _isActive = value);
                    },
            ),
            if (widget.isCurrentUser)
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                    'You cannot change your own super administrator access.'),
              ),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: _changed && !_saving && !widget.isCurrentUser
                    ? _save
                    : null,
                child: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Save changes'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
