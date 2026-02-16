# LIMS/LMS Desktop Application - Running Guide

This is a comprehensive Laboratory Information Management System (LIMS) desktop application built with Flutter. It provides a complete workflow management system for laboratory operations.

## 🚀 Quick Start

### Prerequisites

- **Flutter SDK** (3.9.0 or higher)
- **Dart SDK** (included with Flutter)
- **Desktop Platform Support**:
  - Windows 10/11
  - macOS 10.14+
  - Linux (Ubuntu 18.04+)

### Installation Steps

1. **Clone/Navigate to the project directory**
   ```bash
   cd xpath
   ```

2. **Install dependencies**
   ```bash
   flutter pub get
   ```

3. **Run the application**
   
   For **Windows**:
   ```bash
   flutter run -d windows
   ```
   
   For **macOS**:
   ```bash
   flutter run -d macos
   ```
   
   For **Linux**:
   ```bash
   flutter run -d linux
   ```

## 📱 Application Structure

### Main Features

1. **Login & Authentication**
   - Demo mode: Use any username/password
   - Session persistence
   - Role-based access control

2. **Dashboard**
   - Overview of lab operations
   - Quick statistics
   - Recent activities
   - Quick action buttons

3. **Inventory Management**
   - View all samples and aliquots
   - Search and filter capabilities
   - Add new samples and aliquots
   - Track storage locations (Freezer/Rack/Box/Position)
   - Multi-select aliquots for workflows

4. **Workflow System**
   - **Workflow Selection**: Choose workflow type and template
   - **Workflow Execution**: Step-by-step wizard interface
   - **Workflow History**: View all past executions
   - **Workflow Templates**: Admin can create and manage templates

5. **Workflow Types**
   - Check In
   - Check Out
   - Sub-Aliquoting
   - Pooling
   - Shipping
   - Quality Control
   - Transfer

6. **Workflow Tasks**
   - Data Entry
   - QC Scanning (Barcode verification)
   - Position Management
   - Sub-Aliquoting
   - Pooling
   - Review & Confirmation

7. **Admin Features** (Admin role only)
   - Workflow Template Management
   - Create and configure workflow templates
   - Define task sequences

8. **Notifications**
   - System-generated outputs
   - Reports and labels
   - QC warnings

## 🗂️ Navigation Flow

```
Login
  ↓
Dashboard
  ↓
Inventory (Select Aliquots)
  ↓
Workflow Selection (Choose Type & Template)
  ↓
Workflow Execution (Step-by-Step Wizard)
  ├─ Data Entry
  ├─ QC Scan
  ├─ Position Change
  ├─ Sub-Aliquoting (if needed)
  ├─ Pooling (if needed)
  └─ Review & Confirm
  ↓
Workflow Completion
  ↓
History / Notifications
```

## 💾 Database

The application uses **SQLite** (via `sqflite_common_ffi`) for local data storage. The database file is automatically created in:

- **Windows**: `%USERPROFILE%\Documents\xpath.db`
- **macOS**: `~/Documents/xpath.db`
- **Linux**: `~/Documents/xpath.db`

### Database Schema

The database includes tables for:
- Samples (`lims_samples`)
- Aliquots (`lims_aliquots`)
- Workflow Templates (`lims_workflow_templates`)
- Workflow Tasks (`lims_workflow_tasks`)
- Workflow Executions (`lims_workflow_executions`)

## 🎯 User Journey Example

1. **Login** with any credentials (demo mode)
2. Navigate to **Inventory** from the drawer
3. **Select aliquots** by checking boxes
4. Click **"Run Workflow"** button
5. **Choose workflow type** (e.g., "Check Out")
6. **Select a template** from the list
7. Click **"Start Workflow"**
8. Complete each step in the wizard:
   - Enter required data
   - Scan barcodes for QC
   - Update storage positions
   - Review and confirm
9. **Process workflow** - system updates database
10. View **completion screen** with summary
11. Check **Workflow History** for audit trail

## 🔧 Development

### Project Structure

```
lib/
├── main.dart                 # App entry point, routing, providers
├── models/                   # Data models
│   ├── sample.dart
│   ├── aliquot.dart
│   ├── workflow_template.dart
│   └── workflow_execution.dart
├── providers/                # State management
│   ├── auth_provider.dart
│   ├── inventory_provider.dart
│   └── workflow_provider.dart
├── screens/                  # UI screens
│   ├── lims/
│   │   ├── inventory_screen.dart
│   │   ├── sample_details_screen.dart
│   │   ├── workflow_selection_screen.dart
│   │   ├── workflow_execution_screen.dart
│   │   ├── workflow_completion_screen.dart
│   │   ├── workflow_history_screen.dart
│   │   ├── notifications_screen.dart
│   │   └── admin/
│   │       └── workflow_template_management_screen.dart
│   └── ... (other screens)
├── database/                 # Database helpers
│   ├── database_helper.dart
│   └── schema.dart
└── widgets/                  # Reusable widgets
    └── app_drawer.dart
```

### Key Dependencies

- `flutter`: UI framework
- `provider`: State management
- `go_router`: Navigation/routing
- `sqflite` / `sqflite_common_ffi`: Database
- `shared_preferences`: Local storage
- `uuid`: ID generation

## 🐛 Troubleshooting

### Database Issues

If you encounter database errors:
1. Delete the database file from Documents folder
2. Restart the application (it will recreate the schema)

### Build Issues

If you get build errors:
```bash
flutter clean
flutter pub get
flutter run -d windows  # or macos/linux
```

### Platform-Specific Issues

**Windows**: Ensure you have Visual Studio Build Tools installed.

**macOS**: Ensure Xcode Command Line Tools are installed:
```bash
xcode-select --install
```

**Linux**: Install required dependencies:
```bash
sudo apt-get install libgtk-3-dev
```

## 📝 Notes

- The application runs in **demo mode** - authentication is simplified
- All data is stored **locally** in SQLite
- Workflow templates need to be created by admins before use
- The system is designed for **desktop use** (Windows/macOS/Linux)

## 🔐 Default Access

- **Login**: Any username/password works in demo mode
- **Admin Role**: Set in `auth_provider.dart` (currently defaults to 'admin')

## 📚 Next Steps

1. **Create Workflow Templates**: Go to Admin → Workflow Templates
2. **Add Samples**: Go to Inventory → Add Sample
3. **Create Aliquots**: View sample details → Add Aliquot
4. **Run Workflows**: Select aliquots → Run Workflow

## 🎨 UI Features

- Modern Material Design 3
- Responsive layouts
- Step-by-step workflow wizards
- Real-time validation
- Progress indicators
- Search and filtering
- Multi-select capabilities

## 📞 Support

For issues or questions, refer to the main project documentation or contact the development team.

---

**Happy Lab Management! 🧪**
