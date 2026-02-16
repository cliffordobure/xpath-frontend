/// Role-based access control helper
class RoleHelper {
  // Available roles
  static const String admin = 'admin';
  static const String technician = 'technician';
  static const String labManager = 'lab_manager';
  static const String viewer = 'viewer';

  /// Check if user has admin role
  static bool isAdmin(String? role) {
    return role == admin;
  }

  /// Check if user has lab manager role
  static bool isLabManager(String? role) {
    return role == labManager;
  }

  /// Check if user has technician role
  static bool isTechnician(String? role) {
    return role == technician;
  }

  /// Check if user has viewer role
  static bool isViewer(String? role) {
    return role == viewer;
  }

  /// Check if user can manage workflows (admin or lab_manager)
  static bool canManageWorkflows(String? role) {
    return role == admin || role == labManager;
  }

  /// Check if user can create/edit samples (admin, lab_manager, or technician)
  static bool canManageSamples(String? role) {
    return role == admin || role == labManager || role == technician;
  }

  /// Check if user can only view (viewer role)
  static bool canOnlyView(String? role) {
    return role == viewer;
  }

  /// Check if user can access admin features
  static bool canAccessAdmin(String? role) {
    return role == admin;
  }

  /// Check if user can run workflows (all except viewer)
  static bool canRunWorkflows(String? role) {
    return role != viewer && role != null;
  }

  /// Get role display name
  static String getRoleDisplayName(String? role) {
    switch (role) {
      case admin:
        return 'Administrator';
      case labManager:
        return 'Lab Manager';
      case technician:
        return 'Technician';
      case viewer:
        return 'Viewer';
      default:
        return 'Unknown';
    }
  }

  /// Get role permissions list
  static List<String> getPermissions(String? role) {
    switch (role) {
      case admin:
        return [
          'View all data',
          'Create/edit samples',
          'Create/edit aliquots',
          'Run workflows',
          'Manage workflow templates',
          'View all workflows',
          'Manage users',
          'System configuration',
        ];
      case labManager:
        return [
          'View all data',
          'Create/edit samples',
          'Create/edit aliquots',
          'Run workflows',
          'Manage workflow templates',
          'View all workflows',
        ];
      case technician:
        return [
          'View samples',
          'View aliquots',
          'Create/edit samples',
          'Create/edit aliquots',
          'Run workflows',
          'View own workflows',
        ];
      case viewer:
        return [
          'View samples',
          'View aliquots',
          'View workflows',
        ];
      default:
        return [];
    }
  }
}
