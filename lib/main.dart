import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'providers/auth_provider.dart';
import 'providers/database_provider.dart';
import 'providers/inventory_provider.dart';
import 'providers/workflow_provider.dart';
import 'screens/login_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/orders/orders_screen.dart';
import 'screens/orders/create_order_screen.dart';
import 'screens/financial_screen.dart';
import 'screens/courier_screen.dart';
import 'screens/receiving_screen.dart';
import 'screens/histology_screen.dart';
import 'screens/digital_pathology_screen.dart';
import 'screens/pathologist_review_screen.dart';
import 'screens/reports_screen.dart';
import 'screens/archiving_screen.dart';
import 'screens/lims/inventory_screen.dart';
import 'screens/lims/sample_details_screen.dart';
import 'screens/lims/workflow_selection_screen.dart';
import 'screens/lims/workflow_execution_screen.dart';
import 'screens/lims/workflow_completion_screen.dart';
import 'screens/lims/workflow_history_screen.dart';
import 'screens/lims/notifications_screen.dart';
import 'screens/lims/admin/workflow_template_management_screen.dart';
import 'screens/lims/admin/user_management_screen.dart';
import 'screens/lims/admin/system_settings_screen.dart';
import 'models/aliquot.dart';
import 'database/database_helper.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize FFI for desktop platforms
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
  
  // Initialize database
  await DatabaseHelper.instance.database;
  
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => DatabaseProvider()),
        ChangeNotifierProvider(create: (_) => InventoryProvider()),
        ChangeNotifierProvider(create: (_) => WorkflowProvider()),
      ],
      child: MaterialApp.router(
        title: 'X-PATH LIMS',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF1e3a8a),
            brightness: Brightness.light,
          ),
          useMaterial3: true,
        ),
        routerConfig: _router,
      ),
    );
  }
}

final GoRouter _router = GoRouter(
  initialLocation: '/login',
  redirect: (context, state) {
    final authProvider = context.read<AuthProvider>();
    final isLoggedIn = authProvider.isAuthenticated;
    final isLoggingIn = state.matchedLocation == '/login';

    if (!isLoggedIn && !isLoggingIn) {
      return '/login';
    }
    if (isLoggedIn && isLoggingIn) {
      return '/';
    }
    return null;
  },
  routes: [
    GoRoute(
      path: '/login',
      builder: (context, state) => const LoginScreen(),
    ),
    GoRoute(
      path: '/',
      builder: (context, state) => const DashboardScreen(),
    ),
    GoRoute(
      path: '/orders',
      builder: (context, state) => const OrdersScreen(),
    ),
    GoRoute(
      path: '/orders/create',
      builder: (context, state) => const CreateOrderScreen(),
    ),
    GoRoute(
      path: '/financial',
      builder: (context, state) => const FinancialScreen(),
    ),
    GoRoute(
      path: '/courier',
      builder: (context, state) => const CourierScreen(),
    ),
    GoRoute(
      path: '/receiving',
      builder: (context, state) => const ReceivingScreen(),
    ),
    GoRoute(
      path: '/histology',
      builder: (context, state) => const HistologyScreen(),
    ),
    GoRoute(
      path: '/digital-pathology',
      builder: (context, state) => const DigitalPathologyScreen(),
    ),
    GoRoute(
      path: '/pathologist-review',
      builder: (context, state) => const PathologistReviewScreen(),
    ),
    GoRoute(
      path: '/reports',
      builder: (context, state) => const ReportsScreen(),
    ),
    GoRoute(
      path: '/archiving',
      builder: (context, state) => const ArchivingScreen(),
    ),
    // LIMS Routes
    GoRoute(
      path: '/inventory',
      builder: (context, state) => const InventoryScreen(),
    ),
    GoRoute(
      path: '/inventory/sample/:id',
      builder: (context, state) {
        final id = state.pathParameters['id']!;
        return SampleDetailsScreen(sampleId: id);
      },
    ),
    GoRoute(
      path: '/workflow/select',
      builder: (context, state) {
        final aliquots = state.extra as Map<String, dynamic>?;
        final aliquotList = aliquots?['aliquots'];
        return WorkflowSelectionScreen(
          aliquots: aliquotList != null 
              ? List<Aliquot>.from(aliquotList as List)
              : null,
        );
      },
    ),
    GoRoute(
      path: '/workflow/execute/:id',
      builder: (context, state) {
        final id = state.pathParameters['id']!;
        return WorkflowExecutionScreen(executionId: id);
      },
    ),
    GoRoute(
      path: '/workflow/complete/:id',
      builder: (context, state) {
        final id = state.pathParameters['id']!;
        return WorkflowCompletionScreen(executionId: id);
      },
    ),
    GoRoute(
      path: '/workflow/history',
      builder: (context, state) => const WorkflowHistoryScreen(),
    ),
    GoRoute(
      path: '/notifications',
      builder: (context, state) => const NotificationsScreen(),
    ),
    // Admin Routes
    GoRoute(
      path: '/admin/workflow-templates',
      builder: (context, state) => const WorkflowTemplateManagementScreen(),
    ),
    GoRoute(
      path: '/admin/users',
      builder: (context, state) => const UserManagementScreen(),
    ),
    GoRoute(
      path: '/admin/settings',
      builder: (context, state) => const SystemSettingsScreen(),
    ),
  ],
);
