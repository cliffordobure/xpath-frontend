import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../widgets/app_drawer.dart';
import '../providers/database_provider.dart';
import '../providers/auth_provider.dart';
import '../services/pdf_service.dart';
import '../services/report_delivery_service.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _selectedFilter = 'all';
  String _selectedReportType = 'all';
  Map<String, dynamic>? _selectedReport;
  List<Map<String, dynamic>> _reports = [];
  List<Map<String, dynamic>> _deliveries = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadReports();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadReports() async {
    setState(() => _isLoading = true);
    try {
      final dbProvider = context.read<DatabaseProvider>();
      final reports = await dbProvider.db.rawQuery(
        '''SELECT r.*, o.order_number, a.accession_id, p.first_name, p.last_name, 
                  p.patient_id, u.full_name as signed_by_name
           FROM reports r
           JOIN orders o ON r.order_id = o.id
           JOIN accessions a ON r.accession_id = a.id
           JOIN patients p ON o.patient_id = p.id
           LEFT JOIN users u ON r.signed_by = u.id
           ORDER BY r.signed_date DESC, r.created_at DESC
           LIMIT 100''',
      );
      setState(() {
        _reports = reports;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading reports: $e')),
        );
      }
    }
  }

  Future<void> _selectReport(Map<String, dynamic> report) async {
    setState(() => _selectedReport = report);
    try {
      final dbProvider = context.read<DatabaseProvider>();
      final deliveries = await dbProvider.db.rawQuery(
        '''SELECT rd.*, u.full_name as created_by_name
           FROM report_deliveries rd
           LEFT JOIN users u ON rd.created_by = u.id
           WHERE rd.report_id = ?
           ORDER BY rd.created_at DESC''',
        [report['id']],
      );
      setState(() => _deliveries = deliveries);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading deliveries: $e')),
        );
      }
    }
  }

  Future<void> _deliverReport(String channel) async {
    if (_selectedReport == null) return;

    try {
      final user = context.read<AuthProvider>().user!;
      final dbProvider = context.read<DatabaseProvider>();

      await dbProvider.db.insert('report_deliveries', {
        'report_id': _selectedReport!['id'],
        'delivery_channel': channel,
        'delivery_status': 'pending',
        'recipient': null,
        'delivery_date': null,
        'delivery_metadata': null,
        'created_by': user.id,
      });

      // Update order status to 'released' if not already
      if (_selectedReport!['order_id'] != null) {
        await dbProvider.updateOrderStatus(
          _selectedReport!['order_id'],
          'released',
          user.id,
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Report delivery initiated via $channel'),
            backgroundColor: Colors.green,
          ),
        );
        await _selectReport(_selectedReport!);
        _loadReports();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error delivering report: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _generatePDF() async {
    if (_selectedReport == null) return;

    try {
      final dbProvider = context.read<DatabaseProvider>();
      final deliveryService = ReportDeliveryService();

      // Load patient and order data
      final orderId = _selectedReport!['order_id'];
      final order = await dbProvider.getOrder(orderId);
      
      if (order == null) {
        throw Exception('Order not found');
      }

      // Get patient data
      final patientId = order['patient_id'];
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
      if (_selectedReport!['signed_by'] != null) {
        final pathologistId = _selectedReport!['signed_by'];
        final pathologists = await dbProvider.db.query(
          'users',
          where: 'id = ?',
          whereArgs: [pathologistId],
        );
        if (pathologists.isNotEmpty) {
          pathologist = pathologists.first;
        }
      }

      // Show loading
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      );

      // Generate PDF
      final result = await deliveryService.generatePDF(
        report: _selectedReport!,
        patient: patients.first,
        order: order,
        pathologist: pathologist,
      );

      if (mounted) Navigator.of(context).pop();

      if (result['success'] == true) {
        // Show PDF options
        PDFService().sharePDF(
          result['pdfBytes'] as Uint8List,
          result['fileName'] as String,
        );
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
        Navigator.of(context).pop(); // Close loading if open
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  List<Map<String, dynamic>> get _filteredReports {
    var filtered = _reports;

    // Filter by search term
    if (_searchController.text.isNotEmpty) {
      final searchTerm = _searchController.text.toLowerCase();
      filtered = filtered.where((report) {
        final orderNumber = report['order_number']?.toString().toLowerCase() ?? '';
        final patientName = '${report['first_name'] ?? ''} ${report['last_name'] ?? ''}'.toLowerCase();
        final accessionId = report['accession_id']?.toString().toLowerCase() ?? '';
        final diagnosis = report['diagnosis']?.toString().toLowerCase() ?? '';
        return orderNumber.contains(searchTerm) ||
            patientName.contains(searchTerm) ||
            accessionId.contains(searchTerm) ||
            diagnosis.contains(searchTerm);
      }).toList();
    }

    // Filter by status
    if (_selectedFilter != 'all') {
      if (_selectedFilter == 'signed') {
        filtered = filtered.where((r) => r['is_locked'] == 1).toList();
      } else if (_selectedFilter == 'unsigned') {
        filtered = filtered.where((r) => r['is_locked'] == 0).toList();
      }
    }

    // Filter by report type
    if (_selectedReportType != 'all') {
      filtered = filtered.where((r) => r['report_type'] == _selectedReportType).toList();
    }

    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Reports'),
        backgroundColor: Colors.blue.shade900,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.home),
            onPressed: () => context.go('/'),
            tooltip: 'Dashboard',
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadReports,
            tooltip: 'Refresh',
          ),
        ],
      ),
      drawer: const AppDrawer(),
      body: Row(
        children: [
          // Left Panel - Reports List
          Expanded(
            flex: 2,
            child: _ReportsListPanel(
              searchController: _searchController,
              selectedFilter: _selectedFilter,
              selectedReportType: _selectedReportType,
              reports: _filteredReports,
              selectedReport: _selectedReport,
              isLoading: _isLoading,
              onFilterChanged: (value) => setState(() => _selectedFilter = value),
              onReportTypeChanged: (value) => setState(() => _selectedReportType = value),
              onSelectReport: _selectReport,
            ),
          ),
          const SizedBox(width: 1),
          // Right Panel - Report Details & Delivery
          Expanded(
            flex: 3,
            child: _selectedReport == null
                ? _EmptyStatePanel()
                : _ReportDetailsPanel(
                    report: _selectedReport!,
                    deliveries: _deliveries,
                    onDeliver: _deliverReport,
                    onGeneratePDF: _generatePDF,
                  ),
          ),
        ],
      ),
    );
  }
}

class _ReportsListPanel extends StatelessWidget {
  final TextEditingController searchController;
  final String selectedFilter;
  final String selectedReportType;
  final List<Map<String, dynamic>> reports;
  final Map<String, dynamic>? selectedReport;
  final bool isLoading;
  final Function(String) onFilterChanged;
  final Function(String) onReportTypeChanged;
  final Function(Map<String, dynamic>) onSelectReport;

  const _ReportsListPanel({
    required this.searchController,
    required this.selectedFilter,
    required this.selectedReportType,
    required this.reports,
    required this.selectedReport,
    required this.isLoading,
    required this.onFilterChanged,
    required this.onReportTypeChanged,
    required this.onSelectReport,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      child: Column(
        children: [
          // Search Bar
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: searchController,
              decoration: InputDecoration(
                hintText: 'Search by Order #, Patient, Accession, or Diagnosis...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          searchController.clear();
                          // Trigger rebuild
                        },
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              onChanged: (_) {
                // Trigger rebuild when search changes
              },
            ),
          ),

          // Filters
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: selectedFilter,
                    decoration: InputDecoration(
                      labelText: 'Status',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'all', child: Text('All')),
                      DropdownMenuItem(value: 'signed', child: Text('Signed')),
                      DropdownMenuItem(value: 'unsigned', child: Text('Unsigned')),
                    ],
                    onChanged: (value) => onFilterChanged(value!),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: selectedReportType,
                    decoration: InputDecoration(
                      labelText: 'Type',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'all', child: Text('All')),
                      DropdownMenuItem(value: 'preliminary', child: Text('Preliminary')),
                      DropdownMenuItem(value: 'final', child: Text('Final')),
                      DropdownMenuItem(value: 'amended', child: Text('Amended')),
                      DropdownMenuItem(value: 'addendum', child: Text('Addendum')),
                    ],
                    onChanged: (value) => onReportTypeChanged(value!),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 8),

          // Reports List
          Expanded(
            child: isLoading
                ? const Center(child: CircularProgressIndicator())
                : reports.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.description_outlined, size: 64, color: Colors.grey.shade300),
                            const SizedBox(height: 16),
                            const Text(
                              'No reports found',
                              style: TextStyle(fontSize: 16, color: Colors.grey),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(8),
                        itemCount: reports.length,
                        itemBuilder: (context, index) {
                          final report = reports[index];
                          final isSelected = selectedReport?['id'] == report['id'];
                          return _ReportListItem(
                            report: report,
                            isSelected: isSelected,
                            onTap: () => onSelectReport(report),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

class _ReportListItem extends StatelessWidget {
  final Map<String, dynamic> report;
  final bool isSelected;
  final VoidCallback onTap;

  const _ReportListItem({
    required this.report,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final patientName = '${report['first_name'] ?? ''} ${report['last_name'] ?? ''}'.trim();
    final orderNumber = report['order_number']?.toString() ?? 'N/A';
    final accessionId = report['accession_id']?.toString() ?? 'N/A';
    final reportType = report['report_type']?.toString() ?? 'final';
    final isLocked = report['is_locked'] == 1;
    final signedDate = report['signed_date']?.toString();

    MaterialColor typeColor = Colors.blue;
    Color typeTextColor = Colors.blue.shade900;
    Color typeBackgroundColor = Colors.blue.shade100;
    Color typeIconColor = Colors.blue.shade700;
    switch (reportType) {
      case 'preliminary':
        typeColor = Colors.orange;
        typeTextColor = Colors.orange.shade900;
        typeBackgroundColor = Colors.orange.shade100;
        typeIconColor = Colors.orange.shade700;
        break;
      case 'amended':
        typeColor = Colors.red;
        typeTextColor = Colors.red.shade900;
        typeBackgroundColor = Colors.red.shade100;
        typeIconColor = Colors.red.shade700;
        break;
      case 'addendum':
        typeColor = Colors.purple;
        typeTextColor = Colors.purple.shade900;
        typeBackgroundColor = Colors.purple.shade100;
        typeIconColor = Colors.purple.shade700;
        break;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: isSelected ? Colors.blue.shade50 : Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isSelected ? Colors.blue.shade300 : Colors.grey.shade200,
          width: isSelected ? 2 : 1,
        ),
        boxShadow: isSelected
            ? [
                BoxShadow(
                  color: Colors.blue.shade100,
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ]
            : null,
      ),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: isSelected ? Colors.blue.shade700 : typeBackgroundColor,
          child: Icon(
            isLocked ? Icons.verified : Icons.description,
            color: isSelected ? Colors.white : typeIconColor,
            size: 20,
          ),
        ),
        title: Text(
          orderNumber,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: isSelected ? Colors.blue.shade900 : Colors.grey.shade800,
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
            Row(
              children: [
                Chip(
                  label: Text(
                    reportType.toUpperCase(),
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      color: typeTextColor,
                    ),
                  ),
                  backgroundColor: typeColor.withOpacity(0.2),
                  padding: EdgeInsets.zero,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                if (isLocked) ...[
                  const SizedBox(width: 4),
                  Icon(Icons.verified, size: 12, color: Colors.green.shade700),
                ],
              ],
            ),
          ],
        ),
        trailing: signedDate != null
            ? Text(
                _formatDate(signedDate),
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.grey.shade600,
                ),
              )
            : null,
        onTap: onTap,
      ),
    );
  }

  String _formatDate(String dateString) {
    try {
      final date = DateTime.parse(dateString);
      final now = DateTime.now();
      final difference = now.difference(date);

      if (difference.inDays == 0) {
        return 'Today';
      } else if (difference.inDays == 1) {
        return 'Yesterday';
      } else if (difference.inDays < 7) {
        return '${difference.inDays}d ago';
      } else {
        return '${date.day}/${date.month}/${date.year}';
      }
    } catch (e) {
      return dateString;
    }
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
            Icon(Icons.description_outlined, size: 80, color: Colors.grey.shade300),
            const SizedBox(height: 24),
            const Text(
              'Select a report to view details',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: Color(0xFF1a202c),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Choose a report from the list to view full details and manage delivery',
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

class _ReportDetailsPanel extends StatelessWidget {
  final Map<String, dynamic> report;
  final List<Map<String, dynamic>> deliveries;
  final Function(String) onDeliver;
  final VoidCallback onGeneratePDF;

  const _ReportDetailsPanel({
    required this.report,
    required this.deliveries,
    required this.onDeliver,
    required this.onGeneratePDF,
  });

  @override
  Widget build(BuildContext context) {
    final patientName = '${report['first_name'] ?? ''} ${report['last_name'] ?? ''}'.trim();
    final patientId = report['patient_id']?.toString() ?? 'N/A';
    final orderNumber = report['order_number']?.toString() ?? 'N/A';
    final accessionId = report['accession_id']?.toString() ?? 'N/A';
    final isLocked = report['is_locked'] == 1;
    final reportType = report['report_type']?.toString() ?? 'final';

    return Container(
      color: const Color(0xFFF5F7FA),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Report Header
            _ReportHeaderCard(
              patientName: patientName,
              patientId: patientId,
              orderNumber: orderNumber,
              accessionId: accessionId,
              reportType: reportType,
              isLocked: isLocked,
              signedBy: report['signed_by_name']?.toString(),
              signedDate: report['signed_date']?.toString(),
            ),
            const SizedBox(height: 24),

            // Report Content
            _ReportContentCard(
              diagnosis: report['diagnosis']?.toString() ?? '',
              microscopicDescription: report['microscopic_description']?.toString() ?? '',
              grossDescription: report['gross_description']?.toString() ?? '',
              clinicalInformation: report['clinical_information']?.toString() ?? '',
              clinicianCallLog: report['clinician_call_log']?.toString() ?? '',
            ),
            const SizedBox(height: 24),

            // Delivery Actions
            _DeliveryActionsCard(
              isLocked: isLocked,
              onDeliver: onDeliver,
              onGeneratePDF: onGeneratePDF,
            ),
            const SizedBox(height: 24),

            // Delivery History
            _DeliveryHistoryCard(deliveries: deliveries),
          ],
        ),
      ),
    );
  }
}

class _ReportHeaderCard extends StatelessWidget {
  final String patientName;
  final String patientId;
  final String orderNumber;
  final String accessionId;
  final String reportType;
  final bool isLocked;
  final String? signedBy;
  final String? signedDate;

  const _ReportHeaderCard({
    required this.patientName,
    required this.patientId,
    required this.orderNumber,
    required this.accessionId,
    required this.reportType,
    required this.isLocked,
    this.signedBy,
    this.signedDate,
  });

  @override
  Widget build(BuildContext context) {
    MaterialColor typeColor = Colors.blue;
    switch (reportType) {
      case 'preliminary':
        typeColor = Colors.orange;
        break;
      case 'amended':
        typeColor = Colors.red;
        break;
      case 'addendum':
        typeColor = Colors.purple;
        break;
    }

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
                  color: typeColor.shade50,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.description, color: typeColor.shade700, size: 24),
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
                  icon: Icons.category,
                  label: 'Type',
                  value: reportType.toUpperCase(),
                ),
              ),
            ],
          ),
          if (signedBy != null && signedDate != null) ...[
            const Divider(height: 32),
            Row(
              children: [
                Icon(Icons.person, size: 16, color: Colors.grey.shade600),
                const SizedBox(width: 8),
                Text(
                  'Signed by: $signedBy',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade700,
                  ),
                ),
                const SizedBox(width: 16),
                Icon(Icons.calendar_today, size: 16, color: Colors.grey.shade600),
                const SizedBox(width: 8),
                Text(
                  _formatDate(signedDate!),
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade700,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  String _formatDate(String dateString) {
    try {
      final date = DateTime.parse(dateString);
      return '${date.day}/${date.month}/${date.year} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return dateString;
    }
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

class _ReportContentCard extends StatelessWidget {
  final String diagnosis;
  final String microscopicDescription;
  final String grossDescription;
  final String clinicalInformation;
  final String clinicianCallLog;

  const _ReportContentCard({
    required this.diagnosis,
    required this.microscopicDescription,
    required this.grossDescription,
    required this.clinicalInformation,
    required this.clinicianCallLog,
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
          const Text(
            'Report Content',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1a202c),
            ),
          ),
          const SizedBox(height: 20),
          if (diagnosis.isNotEmpty) ...[
            _ContentSection(
              title: 'Diagnosis',
              content: diagnosis,
              icon: Icons.medical_services,
            ),
            const SizedBox(height: 16),
          ],
          if (microscopicDescription.isNotEmpty) ...[
            _ContentSection(
              title: 'Microscopic Description',
              content: microscopicDescription,
              icon: Icons.visibility,
            ),
            const SizedBox(height: 16),
          ],
          if (grossDescription.isNotEmpty) ...[
            _ContentSection(
              title: 'Gross Description',
              content: grossDescription,
              icon: Icons.cut,
            ),
            const SizedBox(height: 16),
          ],
          if (clinicalInformation.isNotEmpty) ...[
            _ContentSection(
              title: 'Clinical Information',
              content: clinicalInformation,
              icon: Icons.info,
            ),
            const SizedBox(height: 16),
          ],
          if (clinicianCallLog.isNotEmpty) ...[
            _ContentSection(
              title: 'Clinician Call Log',
              content: clinicianCallLog,
              icon: Icons.phone,
            ),
          ],
        ],
      ),
    );
  }
}

class _ContentSection extends StatelessWidget {
  final String title;
  final String content;
  final IconData icon;

  const _ContentSection({
    required this.title,
    required this.content,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: Colors.blue.shade700),
            const SizedBox(width: 8),
            Text(
              title,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Color(0xFF1a202c),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Text(
            content,
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey.shade800,
              height: 1.5,
            ),
          ),
        ),
      ],
    );
  }
}

class _DeliveryActionsCard extends StatelessWidget {
  final bool isLocked;
  final Function(String) onDeliver;
  final VoidCallback onGeneratePDF;

  const _DeliveryActionsCard({
    required this.isLocked,
    required this.onDeliver,
    required this.onGeneratePDF,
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
          const Text(
            'Deliver Report',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1a202c),
            ),
          ),
          const SizedBox(height: 16),
          if (!isLocked)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.orange.shade200),
              ),
              child: Row(
                children: [
                  Icon(Icons.warning, color: Colors.orange.shade700, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Report must be signed before delivery',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.orange.shade900,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else ...[
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _DeliveryButton(
                  icon: Icons.picture_as_pdf,
                  label: 'Generate PDF',
                  color: Colors.red as MaterialColor,
                  onPressed: onGeneratePDF,
                ),
                _DeliveryButton(
                  icon: Icons.email,
                  label: 'Email',
                  color: Colors.blue as MaterialColor,
                  onPressed: () => onDeliver('email'),
                ),
                _DeliveryButton(
                  icon: Icons.message,
                  label: 'SMS',
                  color: Colors.green as MaterialColor,
                  onPressed: () => onDeliver('sms'),
                ),
                _DeliveryButton(
                  icon: Icons.chat,
                  label: 'WhatsApp',
                  color: Colors.teal as MaterialColor,
                  onPressed: () => onDeliver('whatsapp'),
                ),
                _DeliveryButton(
                  icon: Icons.public,
                  label: 'Portal',
                  color: Colors.purple as MaterialColor,
                  onPressed: () => onDeliver('portal'),
                ),
                _DeliveryButton(
                  icon: Icons.api,
                  label: 'EMR API',
                  color: Colors.orange as MaterialColor,
                  onPressed: () => onDeliver('emr_api'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _DeliveryButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final MaterialColor color;
  final VoidCallback onPressed;

  const _DeliveryButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: ElevatedButton.styleFrom(
        backgroundColor: color.shade700,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
    );
  }
}

class _DeliveryHistoryCard extends StatelessWidget {
  final List<Map<String, dynamic>> deliveries;

  const _DeliveryHistoryCard({required this.deliveries});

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
          const Text(
            'Delivery History',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1a202c),
            ),
          ),
          const SizedBox(height: 16),
          if (deliveries.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'No deliveries yet',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey.shade600,
                ),
              ),
            )
          else
            ...deliveries.map((delivery) => _DeliveryItem(delivery: delivery)),
        ],
      ),
    );
  }
}

class _DeliveryItem extends StatelessWidget {
  final Map<String, dynamic> delivery;

  const _DeliveryItem({required this.delivery});

  @override
  Widget build(BuildContext context) {
    final channel = delivery['delivery_channel']?.toString() ?? 'unknown';
    final status = delivery['delivery_status']?.toString() ?? 'pending';
    final date = delivery['delivery_date']?.toString();

    MaterialColor statusColor = Colors.grey;
    IconData statusIcon = Icons.pending;
    switch (status) {
      case 'sent':
        statusColor = Colors.blue;
        statusIcon = Icons.send;
        break;
      case 'delivered':
        statusColor = Colors.green;
        statusIcon = Icons.check_circle;
        break;
      case 'failed':
        statusColor = Colors.red;
        statusIcon = Icons.error;
        break;
    }

    IconData channelIcon = Icons.send;
    switch (channel) {
      case 'email':
        channelIcon = Icons.email;
        break;
      case 'sms':
        channelIcon = Icons.message;
        break;
      case 'whatsapp':
        channelIcon = Icons.chat;
        break;
      case 'portal':
        channelIcon = Icons.public;
        break;
      case 'emr_api':
        channelIcon = Icons.api;
        break;
      case 'pdf':
        channelIcon = Icons.picture_as_pdf;
        break;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Icon(channelIcon, size: 20, color: Colors.grey.shade700),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  channel.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (date != null)
                  Text(
                    _formatDate(date),
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey.shade600,
                    ),
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: statusColor.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(statusIcon, size: 14, color: statusColor.shade700),
                const SizedBox(width: 4),
                Text(
                  status.toUpperCase(),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: statusColor.shade900,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(String dateString) {
    try {
      final date = DateTime.parse(dateString);
      return '${date.day}/${date.month}/${date.year} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return dateString;
    }
  }
}
