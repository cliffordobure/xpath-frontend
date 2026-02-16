import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../providers/auth_provider.dart';
import '../utils/role_helper.dart';

class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;

    return Drawer(
      width: 280,
      child: Column(
        children: [
          // Clean Professional Header
          Container(
            padding: const EdgeInsets.fromLTRB(24, 56, 24, 24),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(
                bottom: BorderSide(
                  color: Colors.grey.shade200,
                  width: 1,
                ),
              ),
            ),
            child: user != null
                ? Row(
                    children: [
                      CircleAvatar(
                        radius: 24,
                        backgroundColor: const Color(0xFF1e3a8a),
                        child: Text(
                          user.fullName[0].toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 20,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user.fullName,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF1a202c),
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              RoleHelper.getRoleDisplayName(user.role),
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade600,
                                fontWeight: FontWeight.w500,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  )
                : const SizedBox.shrink(),
          ),
          Expanded(
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    children: [
                _DrawerTile(
                  icon: Icons.dashboard_outlined,
                  selectedIcon: Icons.dashboard,
                  title: 'Dashboard',
                  onTap: () {
                    Navigator.pop(context);
                    context.go('/');
                  },
                ),
          // Role-based menu items
          if (RoleHelper.canManageSamples(user?.role)) ...[
            _DrawerTile(
              icon: Icons.description_outlined,
              selectedIcon: Icons.description,
              title: 'Orders',
              onTap: () {
                Navigator.pop(context);
                context.go('/orders');
              },
            ),
            _DrawerTile(
              icon: Icons.payment_outlined,
              selectedIcon: Icons.payment,
              title: 'Financial',
              onTap: () {
                Navigator.pop(context);
                context.go('/financial');
              },
            ),
            _DrawerTile(
              icon: Icons.local_shipping_outlined,
              selectedIcon: Icons.local_shipping,
              title: 'Courier',
              onTap: () {
                Navigator.pop(context);
                context.go('/courier');
              },
            ),
            _DrawerTile(
              icon: Icons.inventory_2_outlined,
              selectedIcon: Icons.inventory_2,
              title: 'Receiving',
              onTap: () {
                Navigator.pop(context);
                context.go('/receiving');
              },
            ),
            _DrawerTile(
              icon: Icons.science_outlined,
              selectedIcon: Icons.science,
              title: 'Histology',
              onTap: () {
                Navigator.pop(context);
                context.go('/histology');
              },
            ),
            _DrawerTile(
              icon: Icons.image_outlined,
              selectedIcon: Icons.image,
              title: 'Digital Pathology',
              onTap: () {
                Navigator.pop(context);
                context.go('/digital-pathology');
              },
            ),
            if (user?.role == 'pathologist' || RoleHelper.isAdmin(user?.role)) ...[
              _DrawerTile(
                icon: Icons.medical_services_outlined,
                selectedIcon: Icons.medical_services,
                title: 'Pathologist Review',
                onTap: () {
                  Navigator.pop(context);
                  context.go('/pathologist-review');
                },
              ),
            ],
            _DrawerTile(
              icon: Icons.article_outlined,
              selectedIcon: Icons.article,
              title: 'Reports',
              onTap: () {
                Navigator.pop(context);
                context.go('/reports');
              },
            ),
            _DrawerTile(
              icon: Icons.archive_outlined,
              selectedIcon: Icons.archive,
              title: 'Archiving',
              onTap: () {
                Navigator.pop(context);
                context.go('/archiving');
              },
            ),
          ],
          const SizedBox(height: 8),
          _SectionHeader(title: 'LIMS'),
          // LIMS - Available to all authenticated users
          _DrawerTile(
            icon: Icons.inventory_2_outlined,
            selectedIcon: Icons.inventory_2,
            title: 'Inventory',
            onTap: () {
              Navigator.pop(context);
              context.go('/inventory');
            },
          ),
          // Workflow features - based on role
          if (RoleHelper.canRunWorkflows(user?.role)) ...[
            _DrawerTile(
              icon: Icons.play_arrow_outlined,
              selectedIcon: Icons.play_arrow,
              title: 'Run Workflow',
              onTap: () {
                Navigator.pop(context);
                context.go('/workflow/select');
              },
            ),
          ],
          _DrawerTile(
            icon: Icons.history_outlined,
            selectedIcon: Icons.history,
            title: 'Workflow History',
            onTap: () {
              Navigator.pop(context);
              context.go('/workflow/history');
            },
          ),
          _DrawerTile(
            icon: Icons.notifications_outlined,
            selectedIcon: Icons.notifications,
            title: 'Notifications',
            onTap: () {
              Navigator.pop(context);
              context.go('/notifications');
            },
          ),
          // Admin & Lab Manager features
          if (RoleHelper.canManageWorkflows(user?.role)) ...[
            const SizedBox(height: 8),
            _SectionHeader(
              title: RoleHelper.isAdmin(user?.role) ? 'Admin' : 'Management',
            ),
            _DrawerTile(
              icon: Icons.work_outline,
              selectedIcon: Icons.work,
              title: 'Workflow Templates',
              onTap: () {
                Navigator.pop(context);
                context.go('/admin/workflow-templates');
              },
            ),
          ],
          // Admin-only features
          if (RoleHelper.canAccessAdmin(user?.role)) ...[
            _DrawerTile(
              icon: Icons.people_outline,
              selectedIcon: Icons.people,
              title: 'User Management',
              onTap: () {
                Navigator.pop(context);
                context.go('/admin/users');
              },
            ),
            _DrawerTile(
              icon: Icons.settings_outlined,
              selectedIcon: Icons.settings,
              title: 'System Settings',
              onTap: () {
                Navigator.pop(context);
                context.go('/admin/settings');
              },
            ),
          ],
                    ],
                  ),
                ),
                const Divider(height: 1),
                _DrawerTile(
                  icon: Icons.logout_outlined,
                  selectedIcon: Icons.logout,
                  title: 'Logout',
                  isDestructive: true,
                  onTap: () {
                    context.read<AuthProvider>().logout();
                    context.go('/login');
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DrawerTile extends StatelessWidget {
  final IconData icon;
  final IconData selectedIcon;
  final String title;
  final VoidCallback onTap;
  final bool isDestructive;

  const _DrawerTile({
    required this.icon,
    required this.selectedIcon,
    required this.title,
    required this.onTap,
    this.isDestructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final isSelected = false; // You can implement route-based selection if needed
    
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: isSelected
            ? const Color(0xFF1e3a8a).withOpacity(0.1)
            : Colors.transparent,
      ),
      child: ListTile(
        leading: Icon(
          isSelected ? selectedIcon : icon,
          color: isDestructive
              ? Colors.red.shade600
              : isSelected
                  ? const Color(0xFF1e3a8a)
                  : Colors.grey.shade700,
          size: 22,
        ),
        title: Text(
          title,
          style: TextStyle(
            fontSize: 14,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isDestructive
                ? Colors.red.shade600
                : isSelected
                    ? const Color(0xFF1e3a8a)
                    : const Color(0xFF1a202c),
          ),
        ),
        onTap: onTap,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;

  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: Colors.grey.shade500,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}

