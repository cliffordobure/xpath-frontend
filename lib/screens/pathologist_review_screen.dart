import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../widgets/app_drawer.dart';
import '../providers/database_provider.dart';
import '../providers/auth_provider.dart';
import '../services/pdf_service.dart';
import '../services/report_delivery_service.dart';
import 'digital_pathology/wsi_viewer_screen.dart';

class PathologistReviewScreen extends StatefulWidget {
  const PathologistReviewScreen({super.key});

  @override
  State<PathologistReviewScreen> createState() => _PathologistReviewScreenState();
}

class _PathologistReviewScreenState extends State<PathologistReviewScreen> {
  Map<String, dynamic>? _selectedCase;
  Map<String, dynamic>? _existingReport;
  List<Map<String, dynamic>> _slides = [];
  List<Map<String, dynamic>> _wsis = [];
  List<Map<String, dynamic>> _casesForReview = [];
  bool _isLoading = false;
  bool _isSaving = false;

  // Helper function to safely convert ID to int
  int _toInt(dynamic value, {int defaultValue = 0}) {
    if (value == null) return defaultValue;
    if (value is int) return value;
    if (value is String) return int.tryParse(value) ?? defaultValue;
    return int.tryParse(value.toString()) ?? defaultValue;
  }

  // Report form controllers
  final TextEditingController _diagnosisController = TextEditingController();
  final TextEditingController _microscopicDescriptionController = TextEditingController();
  final TextEditingController _grossDescriptionController = TextEditingController();
  final TextEditingController _clinicalInformationController = TextEditingController();
  final TextEditingController _clinicianCallLogController = TextEditingController();
  String _reportType = 'final';
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _loadCasesForReview();
  }

  @override
  void dispose() {
    _diagnosisController.dispose();
    _microscopicDescriptionController.dispose();
    _grossDescriptionController.dispose();
    _clinicalInformationController.dispose();
    _clinicianCallLogController.dispose();
    super.dispose();
  }

  Future<void> _loadCasesForReview() async {
    setState(() => _isLoading = true);
    try {
      final dbProvider = context.read<DatabaseProvider>();
      final cases = await dbProvider.db.rawQuery(
        '''SELECT DISTINCT a.*, o.order_number, o.test_type, o.priority, o.status,
                  p.first_name, p.last_name, p.patient_id, p.date_of_birth, p.gender
           FROM accessions a
           JOIN orders o ON a.order_id = o.id
           JOIN patients p ON o.patient_id = p.id
           WHERE o.status IN ('stained', 'scanned', 'under_review')
           ORDER BY o.order_date DESC
           LIMIT 50''',
      );
      setState(() {
        _casesForReview = cases;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading cases: $e')),
        );
      }
    }
  }

  Future<void> _selectCase(Map<String, dynamic> caseData) async {
    setState(() {
      _selectedCase = caseData;
      _slides = [];
      _wsis = [];
      _existingReport = null;
      _diagnosisController.clear();
      _microscopicDescriptionController.clear();
      _grossDescriptionController.clear();
      _clinicalInformationController.clear();
      _clinicianCallLogController.clear();
      _reportType = 'final';
    });

    try {
      final dbProvider = context.read<DatabaseProvider>();
      final accessionIdValue = caseData['id'];
      final accessionId = _toInt(accessionIdValue);
      if (accessionId == 0) {
        throw Exception('Invalid accession ID');
      }

      // Load slides
      final slides = await dbProvider.db.rawQuery(
        '''SELECT s.*, b.block_id, sp.id as specimen_part_id, sp.part_id
           FROM slides s
           JOIN blocks b ON s.block_id = b.id
           JOIN specimen_parts sp ON b.specimen_part_id = sp.id
           WHERE sp.accession_id = ?
           ORDER BY s.slide_number''',
        [accessionId],
      );

      // Load WSIs
      final wsis = await dbProvider.db.rawQuery(
        '''SELECT w.*, s.slide_id
           FROM wsis w
           JOIN slides s ON w.slide_id = s.id
           JOIN blocks b ON s.block_id = b.id
           JOIN specimen_parts sp ON b.specimen_part_id = sp.id
           WHERE sp.accession_id = ?
           ORDER BY w.scan_date DESC''',
        [accessionId],
      );

      // Load existing report if any
      final reports = await dbProvider.db.rawQuery(
        'SELECT * FROM reports WHERE accession_id = ? ORDER BY report_version DESC LIMIT 1',
        [accessionId],
      );

      setState(() {
        _slides = slides;
        _wsis = wsis;
        if (reports.isNotEmpty) {
          _existingReport = reports.first;
          _diagnosisController.text = reports.first['diagnosis'] ?? '';
          _microscopicDescriptionController.text = reports.first['microscopic_description'] ?? '';
          _grossDescriptionController.text = reports.first['gross_description'] ?? '';
          _clinicalInformationController.text = reports.first['clinical_information'] ?? '';
          _clinicianCallLogController.text = reports.first['clinician_call_log'] ?? '';
          _reportType = reports.first['report_type'] ?? 'final';
        }
      });

      // Update order status to 'under_review' if not already
      if (caseData['status'] != 'under_review') {
        final user = context.read<AuthProvider>().user!;
        final orderIdValue = caseData['order_id'];
        final orderId = _toInt(orderIdValue);
        if (orderId == 0) {
          throw Exception('Invalid order ID');
        }
        final userIdValue = user.id;
        final userId = _toInt(userIdValue, defaultValue: 1);
        await dbProvider.updateOrderStatus(orderId, 'under_review', userId);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading case details: $e')),
        );
      }
    }
  }

  Future<void> _saveReport({bool signAndLock = false}) async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_selectedCase == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a case first')),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final user = context.read<AuthProvider>().user!;
      final dbProvider = context.read<DatabaseProvider>();
      
      // Safely convert IDs to int
      final accessionIdValue = _selectedCase!['id'];
      final accessionId = _toInt(accessionIdValue);
      if (accessionId == 0) {
        throw Exception('Invalid accession ID');
      }
      
      final orderIdValue = _selectedCase!['order_id'];
      final orderId = _toInt(orderIdValue);
      if (orderId == 0) {
        throw Exception('Invalid order ID');
      }
      
      final userIdValue = user.id;
      final userId = _toInt(userIdValue, defaultValue: 1);

      // Determine report version
      int reportVersion = 1;
      if (_existingReport != null) {
        final existingVersion = _existingReport!['report_version'];
        reportVersion = _toInt(existingVersion, defaultValue: 0) + 1;
      }

      // Create or update report
      final reportData = {
        'order_id': orderId,
        'accession_id': accessionId,
        'report_version': reportVersion,
        'report_type': _reportType,
        'diagnosis': _diagnosisController.text.trim(),
        'microscopic_description': _microscopicDescriptionController.text.trim(),
        'gross_description': _grossDescriptionController.text.trim(),
        'clinical_information': _clinicalInformationController.text.trim(),
        'clinician_call_log': _clinicianCallLogController.text.trim(),
        'signed_by': signAndLock ? userId : null,
        'signed_date': signAndLock ? DateTime.now().toIso8601String() : null,
        'is_locked': signAndLock ? 1 : 0,
        'created_by': userId,
        'updated_at': DateTime.now().toIso8601String(),
      };

      if (_existingReport == null) {
        reportData['created_at'] = DateTime.now().toIso8601String();
        await dbProvider.db.insert('reports', reportData);
      } else {
        final existingReportIdValue = _existingReport!['id'];
        final existingReportId = _toInt(existingReportIdValue);
        if (existingReportId == 0) {
          throw Exception('Invalid report ID');
        }
        await dbProvider.db.update(
          'reports',
          reportData,
          where: 'id = ?',
          whereArgs: [existingReportId],
        );
      }

      // Update order status
      if (signAndLock) {
        await dbProvider.updateOrderStatus(orderId, 'reported', userId);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(signAndLock
                ? 'Report signed and locked successfully'
                : 'Report saved successfully'),
            backgroundColor: Colors.green,
          ),
        );

        // Reload case to get updated report
        await _selectCase(_selectedCase!);
        _loadCasesForReview();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving report: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _generatePDF(BuildContext context) async {
    if (_selectedCase == null || _existingReport == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a case with a saved report'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    try {
      final dbProvider = context.read<DatabaseProvider>();
      final deliveryService = ReportDeliveryService();

      // Load patient and order data
      final orderId = _toInt(_selectedCase!['order_id']);
      final order = await dbProvider.getOrder(orderId);
      
      if (order == null) {
        throw Exception('Order not found');
      }

      // Get patient data
      final patientId = _toInt(order['patient_id']);
      final patients = await dbProvider.db.query(
        'patients',
        where: 'id = ?',
        whereArgs: [patientId],
      );

      if (patients.isEmpty) {
        throw Exception('Patient not found');
      }

      // Get pathologist data if signed
      Map<String, dynamic>? pathologist;
      if (_existingReport!['signed_by'] != null) {
        final pathologistId = _toInt(_existingReport!['signed_by']);
        final pathologists = await dbProvider.db.query(
          'users',
          where: 'id = ?',
          whereArgs: [pathologistId],
        );
        if (pathologists.isNotEmpty) {
          pathologist = pathologists.first;
        }
      }

      // Show loading dialog
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(
          child: CircularProgressIndicator(),
        ),
      );

      // Generate PDF
      final result = await deliveryService.generatePDF(
        report: _existingReport!,
        patient: patients.first,
        order: order,
        pathologist: pathologist,
      );

      // Close loading dialog
      if (mounted) Navigator.of(context).pop();

      if (result['success'] == true) {
        // Show success and options
        _showPDFOptions(context, result);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(result['message'] ?? 'Error generating PDF'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        Navigator.of(context).pop(); // Close loading dialog if open
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error generating PDF: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showPDFOptions(BuildContext context, Map<String, dynamic> result) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('PDF Generated Successfully'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('PDF has been generated. What would you like to do?'),
            const SizedBox(height: 16),
            Text(
              'File: ${result['fileName']}',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.of(context).pop();
              PDFService().sharePDF(
                result['pdfBytes'] as Uint8List,
                result['fileName'] as String,
              );
            },
            icon: const Icon(Icons.print),
            label: const Text('Print/Share'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.of(context).pop();
              _showDeliveryOptions(context, result);
            },
            icon: const Icon(Icons.send),
            label: const Text('Send Report'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue.shade700,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  void _showDeliveryOptions(BuildContext context, Map<String, dynamic> pdfResult) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Send Report'),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Choose delivery method:'),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  _DeliveryOptionButton(
                    icon: Icons.email,
                    label: 'Email',
                    color: Colors.blue,
                    onPressed: () => _handleEmailDelivery(context, pdfResult),
                  ),
                  _DeliveryOptionButton(
                    icon: Icons.message,
                    label: 'SMS',
                    color: Colors.green,
                    onPressed: () => _handleSMSDelivery(context),
                  ),
                  _DeliveryOptionButton(
                    icon: Icons.chat,
                    label: 'WhatsApp',
                    color: Colors.teal,
                    onPressed: () => _handleWhatsAppDelivery(context),
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }

  Future<void> _handleEmailDelivery(BuildContext context, Map<String, dynamic> pdfResult) async {
    Navigator.of(context).pop(); // Close delivery options dialog
    
    final emailController = TextEditingController();
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Send via Email'),
        content: TextField(
          controller: emailController,
          decoration: const InputDecoration(
            labelText: 'Recipient Email',
            hintText: 'doctor@clinic.com',
            border: OutlineInputBorder(),
          ),
          keyboardType: TextInputType.emailAddress,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (emailController.text.isNotEmpty) {
                Navigator.of(context).pop();
                await _sendEmail(context, emailController.text, pdfResult);
              }
            },
            child: const Text('Send'),
          ),
        ],
      ),
    );
  }

  Future<void> _sendEmail(BuildContext context, String email, Map<String, dynamic> pdfResult) async {
    try {
      final dbProvider = context.read<DatabaseProvider>();
      final deliveryService = ReportDeliveryService();

      final orderId = _toInt(_selectedCase!['order_id']);
      final order = await dbProvider.getOrder(orderId);
      
      final patientId = _toInt(order!['patient_id']);
      final patients = await dbProvider.db.query(
        'patients',
        where: 'id = ?',
        whereArgs: [patientId],
      );

      Map<String, dynamic>? pathologist;
      if (_existingReport!['signed_by'] != null) {
        final pathologistId = _toInt(_existingReport!['signed_by']);
        final pathologists = await dbProvider.db.query(
          'users',
          where: 'id = ?',
          whereArgs: [pathologistId],
        );
        if (pathologists.isNotEmpty) {
          pathologist = pathologists.first;
        }
      }

      final result = await deliveryService.deliverViaEmail(
        report: _existingReport!,
        patient: patients.first,
        order: order,
        recipientEmail: email,
        pathologist: pathologist,
      );

      if (result['success'] == true) {
        // Record delivery
        final user = context.read<AuthProvider>().user!;
        final userId = _toInt(user.id, defaultValue: 1);
        await deliveryService.recordDelivery(
          dbProvider: dbProvider,
          reportId: _toInt(_existingReport!['id']),
          channel: 'email',
          userId: userId,
          recipient: email,
          status: 'sent',
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(result['message'] ?? 'Email opened'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(result['message'] ?? 'Error sending email'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _handleSMSDelivery(BuildContext context) async {
    Navigator.of(context).pop();
    
    final phoneController = TextEditingController();
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Send via SMS'),
        content: TextField(
          controller: phoneController,
          decoration: const InputDecoration(
            labelText: 'Phone Number',
            hintText: '+1234567890',
            border: OutlineInputBorder(),
          ),
          keyboardType: TextInputType.phone,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (phoneController.text.isNotEmpty) {
                Navigator.of(context).pop();
                await _sendSMS(context, phoneController.text);
              }
            },
            child: const Text('Send'),
          ),
        ],
      ),
    );
  }

  Future<void> _sendSMS(BuildContext context, String phone) async {
    try {
      final dbProvider = context.read<DatabaseProvider>();
      final deliveryService = ReportDeliveryService();

      final orderId = _toInt(_selectedCase!['order_id']);
      final order = await dbProvider.getOrder(orderId);
      
      final patientId = _toInt(order!['patient_id']);
      final patients = await dbProvider.db.query(
        'patients',
        where: 'id = ?',
        whereArgs: [patientId],
      );

      final result = await deliveryService.deliverViaSMS(
        report: _existingReport!,
        patient: patients.first,
        order: order,
        phoneNumber: phone,
      );

      if (result['success'] == true) {
        final user = context.read<AuthProvider>().user!;
        final userId = _toInt(user.id, defaultValue: 1);
        await deliveryService.recordDelivery(
          dbProvider: dbProvider,
          reportId: _toInt(_existingReport!['id']),
          channel: 'sms',
          userId: userId,
          recipient: phone,
          status: 'sent',
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('SMS client opened'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _handleWhatsAppDelivery(BuildContext context) async {
    Navigator.of(context).pop();
    
    final phoneController = TextEditingController();
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Send via WhatsApp'),
        content: TextField(
          controller: phoneController,
          decoration: const InputDecoration(
            labelText: 'Phone Number',
            hintText: '1234567890 (with country code)',
            border: OutlineInputBorder(),
          ),
          keyboardType: TextInputType.phone,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (phoneController.text.isNotEmpty) {
                Navigator.of(context).pop();
                await _sendWhatsApp(context, phoneController.text);
              }
            },
            child: const Text('Send'),
          ),
        ],
      ),
    );
  }

  Future<void> _sendWhatsApp(BuildContext context, String phone) async {
    try {
      final dbProvider = context.read<DatabaseProvider>();
      final deliveryService = ReportDeliveryService();

      final orderId = _toInt(_selectedCase!['order_id']);
      final order = await dbProvider.getOrder(orderId);
      
      final patientId = _toInt(order!['patient_id']);
      final patients = await dbProvider.db.query(
        'patients',
        where: 'id = ?',
        whereArgs: [patientId],
      );

      final result = await deliveryService.deliverViaWhatsApp(
        report: _existingReport!,
        patient: patients.first,
        order: order,
        phoneNumber: phone,
      );

      if (result['success'] == true) {
        final user = context.read<AuthProvider>().user!;
        final userId = _toInt(user.id, defaultValue: 1);
        await deliveryService.recordDelivery(
          dbProvider: dbProvider,
          reportId: _toInt(_existingReport!['id']),
          channel: 'whatsapp',
          userId: userId,
          recipient: phone,
          status: 'sent',
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('WhatsApp opened'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Pathologist Review'),
        backgroundColor: Colors.blue.shade900,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.home),
            onPressed: () => context.go('/'),
            tooltip: 'Dashboard',
          ),
          if (_selectedCase != null && _existingReport != null)
            IconButton(
              icon: const Icon(Icons.picture_as_pdf),
              onPressed: () => _generatePDF(context),
              tooltip: 'Generate PDF',
            ),
        ],
      ),
      drawer: const AppDrawer(),
      body: Row(
        children: [
          // Left Panel - Cases for Review
          Expanded(
            flex: 2,
            child: _CasesListPanel(
              cases: _casesForReview,
              selectedCase: _selectedCase,
              isLoading: _isLoading,
              onSelectCase: _selectCase,
              onRefresh: _loadCasesForReview,
            ),
          ),
          const SizedBox(width: 1),
          // Right Panel - Case Details & Report
          Expanded(
            flex: 3,
            child: _selectedCase == null
                ? _EmptyStatePanel()
                : _CaseReviewPanel(
                    caseData: _selectedCase!,
                    slides: _slides,
                    wsis: _wsis,
                    existingReport: _existingReport,
                    formKey: _formKey,
                    diagnosisController: _diagnosisController,
                    microscopicDescriptionController: _microscopicDescriptionController,
                    grossDescriptionController: _grossDescriptionController,
                    clinicalInformationController: _clinicalInformationController,
                    clinicianCallLogController: _clinicianCallLogController,
                    reportType: _reportType,
                    onReportTypeChanged: (value) => setState(() => _reportType = value ?? 'final'),
                    isSaving: _isSaving,
                    onSave: () => _saveReport(signAndLock: false),
                    onSignAndLock: () => _saveReport(signAndLock: true),
                  ),
          ),
        ],
      ),
    );
  }
}

class _CasesListPanel extends StatelessWidget {
  final List<Map<String, dynamic>> cases;
  final Map<String, dynamic>? selectedCase;
  final bool isLoading;
  final Function(Map<String, dynamic>) onSelectCase;
  final VoidCallback onRefresh;

  const _CasesListPanel({
    required this.cases,
    required this.selectedCase,
    required this.isLoading,
    required this.onSelectCase,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.purple.shade50,
              border: Border(
                bottom: BorderSide(color: Colors.grey.shade200),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.medical_services, color: Colors.purple.shade700),
                    const SizedBox(width: 12),
                    const Text(
                      'Cases for Review',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1a202c),
                      ),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.refresh),
                  onPressed: onRefresh,
                  tooltip: 'Refresh',
                ),
              ],
            ),
          ),
          Expanded(
            child: isLoading
                ? const Center(child: CircularProgressIndicator())
                : cases.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.check_circle_outline, size: 64, color: Colors.grey.shade300),
                            const SizedBox(height: 16),
                            const Text(
                              'No cases ready for review',
                              style: TextStyle(fontSize: 16, color: Colors.grey),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Cases with status "stained", "scanned", or "under_review" will appear here',
                              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(8),
                        itemCount: cases.length,
                        itemBuilder: (context, index) {
                          final caseData = cases[index];
                          final isSelected = selectedCase?['id'] == caseData['id'];
                          return _CaseListItem(
                            caseData: caseData,
                            isSelected: isSelected,
                            onTap: () => onSelectCase(caseData),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

class _CaseListItem extends StatelessWidget {
  final Map<String, dynamic> caseData;
  final bool isSelected;
  final VoidCallback onTap;

  const _CaseListItem({
    required this.caseData,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final patientName = '${caseData['first_name'] ?? ''} ${caseData['last_name'] ?? ''}'.trim();
    final orderNumber = caseData['order_number']?.toString() ?? 'N/A';
    final accessionId = caseData['accession_id']?.toString() ?? 'N/A';
    final priority = caseData['priority']?.toString() ?? 'routine';

    Color priorityColor = Colors.grey;
    Color priorityTextColor = Colors.grey.shade900;
    if (priority == 'urgent') {
      priorityColor = Colors.orange;
      priorityTextColor = Colors.orange.shade900;
    }
    if (priority == 'stat') {
      priorityColor = Colors.red;
      priorityTextColor = Colors.red.shade900;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: isSelected ? Colors.purple.shade50 : Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isSelected ? Colors.purple.shade300 : Colors.grey.shade200,
          width: isSelected ? 2 : 1,
        ),
        boxShadow: isSelected
            ? [
                BoxShadow(
                  color: Colors.purple.shade100,
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ]
            : null,
      ),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: isSelected ? Colors.purple.shade700 : Colors.purple.shade100,
          child: Icon(
            Icons.folder,
            color: isSelected ? Colors.white : Colors.purple.shade700,
            size: 20,
          ),
        ),
        title: Text(
          orderNumber,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: isSelected ? Colors.purple.shade900 : Colors.grey.shade800,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(
              patientName,
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey.shade700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Acc: $accessionId',
              style: TextStyle(
                fontSize: 11,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
        trailing: priority != 'routine'
            ? Chip(
                label: Text(
                  priority.toUpperCase(),
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                    color: priorityTextColor,
                  ),
                ),
                backgroundColor: priorityColor.withOpacity(0.2),
                padding: EdgeInsets.zero,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              )
            : null,
        onTap: onTap,
      ),
    );
  }
}

class _EmptyStatePanel extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFF5F7FA),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.medical_services_outlined, size: 80, color: Colors.grey.shade300),
            const SizedBox(height: 24),
            const Text(
              'Select a case to begin review',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: Color(0xFF1a202c),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Choose a case from the left panel to view slides and create a report',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey.shade600,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _CaseReviewPanel extends StatelessWidget {
  final Map<String, dynamic> caseData;
  final List<Map<String, dynamic>> slides;
  final List<Map<String, dynamic>> wsis;
  final Map<String, dynamic>? existingReport;
  final GlobalKey<FormState> formKey;
  final TextEditingController diagnosisController;
  final TextEditingController microscopicDescriptionController;
  final TextEditingController grossDescriptionController;
  final TextEditingController clinicalInformationController;
  final TextEditingController clinicianCallLogController;
  final String reportType;
  final Function(String?) onReportTypeChanged;
  final bool isSaving;
  final VoidCallback onSave;
  final VoidCallback onSignAndLock;

  const _CaseReviewPanel({
    required this.caseData,
    required this.slides,
    required this.wsis,
    required this.existingReport,
    required this.formKey,
    required this.diagnosisController,
    required this.microscopicDescriptionController,
    required this.grossDescriptionController,
    required this.clinicalInformationController,
    required this.clinicianCallLogController,
    required this.reportType,
    required this.onReportTypeChanged,
    required this.isSaving,
    required this.onSave,
    required this.onSignAndLock,
  });

  @override
  Widget build(BuildContext context) {
    final patientName = '${caseData['first_name'] ?? ''} ${caseData['last_name'] ?? ''}'.trim();
    final patientId = caseData['patient_id']?.toString() ?? 'N/A';
    final orderNumber = caseData['order_number']?.toString() ?? 'N/A';
    final accessionId = caseData['accession_id']?.toString() ?? 'N/A';
    final isLocked = existingReport?['is_locked'] == 1;

    return Container(
      color: const Color(0xFFF5F7FA),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Case Header
              _CaseHeaderCard(
                patientName: patientName,
                patientId: patientId,
                orderNumber: orderNumber,
                accessionId: accessionId,
                testType: caseData['test_type']?.toString() ?? 'N/A',
                isLocked: isLocked,
              ),
              const SizedBox(height: 24),

              // Slides & WSIs
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _SlidesCard(slides: slides),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _WSIsCard(wsis: wsis),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Report Form
              _ReportFormCard(
                diagnosisController: diagnosisController,
                microscopicDescriptionController: microscopicDescriptionController,
                grossDescriptionController: grossDescriptionController,
                clinicalInformationController: clinicalInformationController,
                clinicianCallLogController: clinicianCallLogController,
                reportType: reportType,
                onReportTypeChanged: onReportTypeChanged,
                isLocked: isLocked,
              ),
              const SizedBox(height: 24),

              // Action Buttons
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: isSaving || isLocked ? null : onSave,
                      icon: const Icon(Icons.save),
                      label: const Text('Save Draft'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue.shade700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: isSaving || isLocked ? null : onSignAndLock,
                      icon: const Icon(Icons.verified),
                      label: const Text('Sign & Lock'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green.shade700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (isLocked) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.green.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.lock, color: Colors.green.shade700, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        'Report is signed and locked. No further edits allowed.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.green.shade900,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CaseHeaderCard extends StatelessWidget {
  final String patientName;
  final String patientId;
  final String orderNumber;
  final String accessionId;
  final String testType;
  final bool isLocked;

  const _CaseHeaderCard({
    required this.patientName,
    required this.patientId,
    required this.orderNumber,
    required this.accessionId,
    required this.testType,
    required this.isLocked,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.shade100,
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.purple.shade50,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.person, color: Colors.purple.shade700, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      patientName,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1a202c),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Patient ID: $patientId',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              if (isLocked)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.green.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.verified, color: Colors.green.shade700, size: 16),
                      const SizedBox(width: 4),
                      Text(
                        'SIGNED',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Colors.green.shade900,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const Divider(height: 32),
          Row(
            children: [
              Expanded(
                child: _HeaderInfoItem(
                  icon: Icons.description,
                  label: 'Order',
                  value: orderNumber,
                ),
              ),
              Expanded(
                child: _HeaderInfoItem(
                  icon: Icons.assignment,
                  label: 'Accession',
                  value: accessionId,
                ),
              ),
              Expanded(
                child: _HeaderInfoItem(
                  icon: Icons.science,
                  label: 'Test Type',
                  value: testType,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeaderInfoItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _HeaderInfoItem({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: Colors.grey.shade600),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: Colors.grey.shade500,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SlidesCard extends StatelessWidget {
  final List<Map<String, dynamic>> slides;

  const _SlidesCard({required this.slides});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.slideshow, color: Colors.blue.shade700, size: 20),
              const SizedBox(width: 8),
              const Text(
                'Slides',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              Chip(
                label: Text('${slides.length}'),
                backgroundColor: Colors.blue.shade50,
                padding: EdgeInsets.zero,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (slides.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'No slides available',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
              ),
            )
          else
            ...slides.map((slide) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.blue.shade200),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.slideshow, size: 16, color: Colors.blue.shade700),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                slide['slide_id']?.toString() ?? 'N/A',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                '${slide['staining_type'] ?? 'N/A'} â€¢ ${slide['qc_status'] ?? 'pending'}',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                )),
        ],
      ),
    );
  }
}

class _WSIsCard extends StatelessWidget {
  final List<Map<String, dynamic>> wsis;

  const _WSIsCard({required this.wsis});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.image, color: Colors.teal.shade700, size: 20),
              const SizedBox(width: 8),
              const Text(
                'Whole Slide Images',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              Chip(
                label: Text('${wsis.length}'),
                backgroundColor: Colors.teal.shade50,
                padding: EdgeInsets.zero,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (wsis.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'No WSIs available',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
              ),
            )
          else
            ...wsis.map((wsi) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.teal.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.teal.shade200),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.image, size: 16, color: Colors.teal.shade700),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                wsi['slide_id']?.toString() ?? 'N/A',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                '${wsi['magnification'] ?? 'N/A'}x â€¢ ${wsi['focus_score'] ?? 'N/A'}',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.open_in_new, size: 16),
                          onPressed: () {
                            final wsiPath = wsi['wsi_path']?.toString() ?? wsi['wsi_url']?.toString();
                            if (wsiPath != null && wsiPath.isNotEmpty) {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (context) => WSIViewerScreen(
                                    wsiPath: wsiPath,
                                    slideId: wsi['slide_id']?.toString(),
                                    wsiMetadata: wsi,
                                  ),
                                ),
                              );
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('WSI file path not available'),
                                  backgroundColor: Colors.orange,
                                ),
                              );
                            }
                          },
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                      ],
                    ),
                  ),
                )),
        ],
      ),
    );
  }
}

class _ReportFormCard extends StatelessWidget {
  final TextEditingController diagnosisController;
  final TextEditingController microscopicDescriptionController;
  final TextEditingController grossDescriptionController;
  final TextEditingController clinicalInformationController;
  final TextEditingController clinicianCallLogController;
  final String reportType;
  final Function(String?) onReportTypeChanged;
  final bool isLocked;

  const _ReportFormCard({
    required this.diagnosisController,
    required this.microscopicDescriptionController,
    required this.grossDescriptionController,
    required this.clinicalInformationController,
    required this.clinicianCallLogController,
    required this.reportType,
    required this.onReportTypeChanged,
    required this.isLocked,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.shade100,
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.description, color: Colors.purple.shade700, size: 24),
              const SizedBox(width: 12),
              const Text(
                'Pathology Report',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1a202c),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          // Report Type
          Row(
            children: [
              const Text(
                'Report Type:',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: reportType,
                  decoration: InputDecoration(
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'preliminary', child: Text('Preliminary')),
                    DropdownMenuItem(value: 'final', child: Text('Final')),
                    DropdownMenuItem(value: 'amended', child: Text('Amended')),
                    DropdownMenuItem(value: 'addendum', child: Text('Addendum')),
                  ],
                  onChanged: isLocked ? null : onReportTypeChanged,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          // Diagnosis
          TextFormField(
            controller: diagnosisController,
            decoration: InputDecoration(
              labelText: 'Diagnosis *',
              hintText: 'Enter diagnosis',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              prefixIcon: const Icon(Icons.medical_services),
            ),
            maxLines: 3,
            readOnly: isLocked,
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Diagnosis is required';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          // Microscopic Description
          TextFormField(
            controller: microscopicDescriptionController,
            decoration: InputDecoration(
              labelText: 'Microscopic Description',
              hintText: 'Enter microscopic findings',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              prefixIcon: const Icon(Icons.visibility),
            ),
            maxLines: 5,
            readOnly: isLocked,
          ),
          const SizedBox(height: 16),
          // Gross Description
          TextFormField(
            controller: grossDescriptionController,
            decoration: InputDecoration(
              labelText: 'Gross Description',
              hintText: 'Enter gross findings',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              prefixIcon: const Icon(Icons.cut),
            ),
            maxLines: 4,
            readOnly: isLocked,
          ),
          const SizedBox(height: 16),
          // Clinical Information
          TextFormField(
            controller: clinicalInformationController,
            decoration: InputDecoration(
              labelText: 'Clinical Information',
              hintText: 'Enter clinical history and information',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              prefixIcon: const Icon(Icons.info),
            ),
            maxLines: 3,
            readOnly: isLocked,
          ),
          const SizedBox(height: 16),
          // Clinician Call Log
          TextFormField(
            controller: clinicianCallLogController,
            decoration: InputDecoration(
              labelText: 'Clinician Call Log',
              hintText: 'Record any calls or communications with clinician',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              prefixIcon: const Icon(Icons.phone),
            ),
            maxLines: 3,
            readOnly: isLocked,
          ),
        ],
      ),
    );
  }
}

class _DeliveryOptionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onPressed;

  const _DeliveryOptionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon),
      label: Text(label),
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
    );
  }
}
