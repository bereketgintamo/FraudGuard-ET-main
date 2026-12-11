import 'package:flutter/material.dart';

import '../l10n.dart';
import '../services/auth_store.dart';
import 'admin_evidence_audit_screen.dart';
import 'dashboard_screen.dart';
import 'admin_management_screen.dart';
import 'admin_user_management_screen.dart';
import 'api_provider_management_screen.dart';
import 'community_reports_screen.dart';

class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({
    super.key,
    required this.onToggleTheme,
    required this.themeMode,
  });

  final VoidCallback onToggleTheme;
  final ThemeMode themeMode;

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  @override
  Widget build(BuildContext context) {
    final auth = AuthStore.instance;
    final actions = <({String title, IconData icon, Widget screen})>[
      if (auth.canManageProviders)
        (
          title: 'Bank and wallet integrations',
          icon: Icons.account_balance_outlined,
          screen: const ApiProviderManagementScreen(),
        ),
      if (auth.canModerateCommunity)
        (
          title: 'Community report moderation',
          icon: Icons.groups_outlined,
          screen: const CommunityReportsScreen(),
        ),
      if (auth.isSuperAdmin) ...[
        (
          title: 'Security and privacy dashboard',
          icon: Icons.security_outlined,
          screen: const DashboardScreen(),
        ),
        (
          title: 'Account roles and status',
          icon: Icons.manage_accounts_outlined,
          screen: const AdminUserManagementScreen(),
        ),
        (
          title: 'Education content',
          icon: Icons.school_outlined,
          screen: const AdminManagementScreen(),
        ),
        (
          title: 'Evidence access audit',
          icon: Icons.fact_check_outlined,
          screen: const AdminEvidenceAuditScreen(),
        ),
      ],
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Administration'),
        actions: [
          IconButton(
            onPressed: widget.onToggleTheme,
            tooltip: 'Toggle theme',
            icon: Icon(
              widget.themeMode == ThemeMode.light
                  ? Icons.dark_mode_outlined
                  : Icons.light_mode_outlined,
            ),
          ),
          TextButton(
            onPressed: () => setState(() {
              L.lang = L.lang == 'en' ? 'am' : 'en';
            }),
            child: Text(L.lang == 'en' ? 'አማ' : 'EN'),
          ),
          IconButton(
            onPressed: auth.logout,
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                'Administration workspace',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              const Text(
                'Administrative access is role-limited. Customer messages, '
                'receipts, and private transaction details are not part of '
                'this dashboard.',
              ),
              const SizedBox(height: 20),
              for (final action in actions)
                Card(
                  child: ListTile(
                    leading: Icon(action.icon),
                    title: Text(action.title),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => action.screen,
                      ),
                    ),
                  ),
                ),
              if (actions.isEmpty)
                const Card(
                  child: ListTile(
                    leading: Icon(Icons.info_outline),
                    title: Text('No administrative modules are assigned.'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
