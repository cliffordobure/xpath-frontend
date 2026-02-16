# Role-Based Access Control (RBAC) Guide

## Overview

The LIMS system implements comprehensive role-based access control to ensure users only see and can access features appropriate for their role.

## Available Roles

### 1. **Administrator (admin)**
**Full system access**

**Permissions:**
- ✅ View all data
- ✅ Create/edit samples
- ✅ Create/edit aliquots
- ✅ Run workflows
- ✅ Manage workflow templates
- ✅ View all workflows
- ✅ Manage users (coming soon)
- ✅ System configuration (coming soon)

**Visible Features:**
- All menu items in drawer
- Admin section with:
  - Workflow Templates Management
  - User Management
  - System Settings

---

### 2. **Lab Manager (lab_manager)**
**Management-level access**

**Permissions:**
- ✅ View all data
- ✅ Create/edit samples
- ✅ Create/edit aliquots
- ✅ Run workflows
- ✅ Manage workflow templates
- ✅ View all workflows

**Visible Features:**
- All LIMS features
- Management section with:
  - Workflow Templates Management
- No user management or system settings

---

### 3. **Technician (technician)**
**Standard operational access**

**Permissions:**
- ✅ View samples
- ✅ View aliquots
- ✅ Create/edit samples
- ✅ Create/edit aliquots
- ✅ Run workflows
- ✅ View own workflows

**Visible Features:**
- Inventory management
- Workflow execution
- Workflow history (own workflows)
- No template management
- No admin features

---

### 4. **Viewer (viewer)**
**Read-only access**

**Permissions:**
- ✅ View samples
- ✅ View aliquots
- ✅ View workflows

**Visible Features:**
- Inventory (view only)
- Workflow history (view only)
- No create/edit capabilities
- No workflow execution
- No admin features

---

## Role-Based UI Features

### Navigation Drawer

The drawer automatically shows/hides items based on role:

**All Users:**
- Dashboard
- Inventory

**Technician, Lab Manager, Admin:**
- Orders
- Financial
- Courier
- Receiving
- Histology
- Digital Pathology
- Reports
- Archiving

**Pathologist or Admin:**
- Pathologist Review

**Technician, Lab Manager, Admin:**
- Run Workflow

**All Authenticated Users:**
- Workflow History
- Notifications

**Lab Manager, Admin:**
- Workflow Templates (in Management section)

**Admin Only:**
- User Management
- System Settings

---

### Inventory Screen

**Viewer:**
- Can view samples and aliquots
- No "Add Sample" button
- No "Run Workflow" button

**Technician, Lab Manager, Admin:**
- Can view, create, and edit samples
- Can view, create, and edit aliquots
- Can run workflows

---

### Sample Details Screen

**Viewer:**
- Can view sample information
- Can view aliquots
- No "Add Aliquot" button

**Technician, Lab Manager, Admin:**
- Can view sample information
- Can view aliquots
- Can add new aliquots

---

### Workflow Template Management

**Access:**
- ✅ Admin
- ✅ Lab Manager
- ❌ Technician
- ❌ Viewer

**Features:**
- View all templates
- Create new templates (Admin & Lab Manager)
- Edit templates (Admin & Lab Manager)
- Activate/deactivate templates

---

### Workflow Execution

**Can Run Workflows:**
- ✅ Admin
- ✅ Lab Manager
- ✅ Technician
- ❌ Viewer

**Can View All Workflows:**
- ✅ Admin
- ✅ Lab Manager
- ✅ Technician (own workflows)
- ✅ Viewer (view only)

---

## Implementation Details

### Role Helper Utility

Located in `lib/utils/role_helper.dart`, provides:

```dart
// Check specific roles
RoleHelper.isAdmin(user?.role)
RoleHelper.isLabManager(user?.role)
RoleHelper.isTechnician(user?.role)
RoleHelper.isViewer(user?.role)

// Check permissions
RoleHelper.canManageWorkflows(user?.role)
RoleHelper.canManageSamples(user?.role)
RoleHelper.canRunWorkflows(user?.role)
RoleHelper.canAccessAdmin(user?.role)

// Get role info
RoleHelper.getRoleDisplayName(user?.role)
RoleHelper.getPermissions(user?.role)
```

### Usage in Widgets

```dart
// Show/hide based on role
if (RoleHelper.canManageSamples(user?.role))
  IconButton(
    icon: Icon(Icons.add),
    onPressed: () => _addSample(),
  ),

// Conditional rendering
RoleHelper.isAdmin(user?.role)
  ? AdminWidget()
  : RegularWidget(),
```

### Access Control in Screens

Screens can check permissions and show access denied:

```dart
if (!RoleHelper.canManageWorkflows(user?.role)) {
  return AccessDeniedScreen();
}
```

---

## Role Assignment

Roles are assigned by administrators through the backend API:

1. **During User Registration** (Admin only)
2. **User Management Interface** (Coming soon)
3. **Backend API** - Direct database update

---

## Security Notes

1. **Frontend checks are for UX only** - Always validate permissions on the backend
2. **JWT tokens** include role information
3. **API endpoints** should verify user role before processing requests
4. **Sensitive operations** require backend validation

---

## Testing Roles

### Test as Admin
```dart
// Login with admin credentials
// Should see all menu items
// Should access admin section
```

### Test as Technician
```dart
// Login with technician credentials
// Should see LIMS features
// Should NOT see admin section
// Should be able to run workflows
```

### Test as Viewer
```dart
// Login with viewer credentials
// Should see inventory (read-only)
// Should NOT see "Add Sample" button
// Should NOT be able to run workflows
```

---

## Future Enhancements

1. **Granular Permissions** - More specific permissions
2. **Role Hierarchy** - Define role inheritance
3. **Custom Roles** - Allow admins to create custom roles
4. **Permission Groups** - Group permissions for easier management
5. **Audit Logging** - Track role-based actions

---

## Quick Reference

| Feature | Admin | Lab Manager | Technician | Viewer |
|---------|-------|-------------|------------|--------|
| View Samples | ✅ | ✅ | ✅ | ✅ |
| Create Samples | ✅ | ✅ | ✅ | ❌ |
| Edit Samples | ✅ | ✅ | ✅ | ❌ |
| Run Workflows | ✅ | ✅ | ✅ | ❌ |
| Manage Templates | ✅ | ✅ | ❌ | ❌ |
| View All Workflows | ✅ | ✅ | Own Only | ✅ |
| User Management | ✅ | ❌ | ❌ | ❌ |
| System Settings | ✅ | ❌ | ❌ | ❌ |

---

**Last Updated:** Based on current implementation
**Version:** 1.0.0
