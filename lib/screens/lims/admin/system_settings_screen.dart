import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../../providers/auth_provider.dart';
import '../../../utils/role_helper.dart';

class SystemSettingsScreen extends StatefulWidget {
  const SystemSettingsScreen({super.key});

  @override
  State<SystemSettingsScreen> createState() => _SystemSettingsScreenState();
}

class _SystemSettingsScreenState extends State<SystemSettingsScreen> {
  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;

    // Check if user has permission
    if (!RoleHelper.canAccessAdmin(user?.role)) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Access Denied'),
          backgroundColor: Colors.red.shade900,
          foregroundColor: Colors.white,
        ),
        body: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.lock, size: 64, color: Colors.red),
              SizedBox(height: 16),
              Text(
                'You do not have permission to access this page',
                style: TextStyle(fontSize: 18),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('System Settings'),
        backgroundColor: Colors.blue.shade900,
        foregroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/');
            }
          },
          tooltip: 'Back',
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.home),
            onPressed: () => context.go('/'),
            tooltip: 'Dashboard',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // General Settings
          _SettingsSection(
            title: 'General Settings',
            icon: Icons.settings,
            children: [
              _SettingsTile(
                title: 'System Name',
                subtitle: 'X-PATH LIMS',
                icon: Icons.business,
                onTap: () {
                  // TODO: Edit system name
                },
              ),
              _SettingsTile(
                title: 'Database',
                subtitle: 'MongoDB - Connected',
                icon: Icons.storage,
                onTap: () {
                  // TODO: Database settings
                },
              ),
              _SettingsTile(
                title: 'API Endpoint',
                subtitle: 'https://xpath-2fko.onrender.com',
                icon: Icons.cloud,
                onTap: () {
                  // TODO: API settings
                },
              ),
            ],
          ),
          const SizedBox(height: 24),
          // Workflow Settings
          _SettingsSection(
            title: 'Workflow Settings',
            icon: Icons.work,
            children: [
              _SettingsTile(
                title: 'Default Workflow Templates',
                subtitle: 'Manage default templates',
                icon: Icons.assignment,
                onTap: () {
                  // TODO: Default templates
                },
              ),
              _SettingsTile(
                title: 'Workflow Execution Timeout',
                subtitle: '30 minutes',
                icon: Icons.timer,
                onTap: () {
                  // TODO: Timeout settings
                },
              ),
            ],
          ),
          const SizedBox(height: 24),
          // Security Settings
          _SettingsSection(
            title: 'Security Settings',
            icon: Icons.security,
            children: [
              _SettingsTile(
                title: 'Password Policy',
                subtitle: 'Minimum 6 characters',
                icon: Icons.lock,
                onTap: () {
                  // TODO: Password policy
                },
              ),
              _SettingsTile(
                title: 'Session Timeout',
                subtitle: '7 days',
                icon: Icons.access_time,
                onTap: () {
                  // TODO: Session settings
                },
              ),
              _SettingsTile(
                title: 'Audit Logging',
                subtitle: 'Enabled',
                icon: Icons.history,
                onTap: () {
                  // TODO: Audit settings
                },
              ),
            ],
          ),
          const SizedBox(height: 24),
          // Data Management
          _SettingsSection(
            title: 'Data Management',
            icon: Icons.data_object,
            children: [
              _SettingsTile(
                title: 'Backup Settings',
                subtitle: 'Daily backups enabled',
                icon: Icons.backup,
                onTap: () {
                  // TODO: Backup settings
                },
              ),
              _SettingsTile(
                title: 'Data Retention',
                subtitle: '7 years',
                icon: Icons.archive,
                onTap: () {
                  // TODO: Retention settings
                },
              ),
            ],
          ),
          const SizedBox(height: 24),
          // System Information
          _SettingsSection(
            title: 'System Information',
            icon: Icons.info,
            children: [
              _SettingsTile(
                title: 'Version',
                subtitle: '1.0.0',
                icon: Icons.info_outline,
                onTap: null,
              ),
              _SettingsTile(
                title: 'Last Updated',
                subtitle: DateTime.now().toString().split(' ')[0],
                icon: Icons.update,
                onTap: null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SettingsSection extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> children;

  const _SettingsSection({
    required this.title,
    required this.icon,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(icon, color: Colors.blue.shade700),
                const SizedBox(width: 12),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          ...children,
        ],
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback? onTap;

  const _SettingsTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: Colors.grey.shade600),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: onTap != null
          ? const Icon(Icons.chevron_right)
          : null,
      onTap: onTap,
    );
  }
}
