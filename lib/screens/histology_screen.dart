import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../widgets/app_drawer.dart';
import '../providers/database_provider.dart';
import '../providers/auth_provider.dart';

class HistologyScreen extends StatefulWidget {
  const HistologyScreen({super.key});

  @override
  State<HistologyScreen> createState() => _HistologyScreenState();
}

class _HistologyScreenState extends State<HistologyScreen> {
  int _selectedTab = 0;
  final List<String> _tabs = ['Grossing', 'Processing', 'Embedding', 'Sectioning', 'Staining'];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Histology Workflow'),
        backgroundColor: Colors.blue.shade900,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.home),
            onPressed: () => context.go('/'),
            tooltip: 'Dashboard',
          ),
        ],
      ),
      drawer: const AppDrawer(),
      body: Column(
        children: [
          // Tabs
          Container(
            color: Colors.white,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: List.generate(_tabs.length, (index) {
                  return _WorkflowTab(
                    label: _tabs[index],
                    icon: _getTabIcon(index),
                    isSelected: _selectedTab == index,
                    onTap: () => setState(() => _selectedTab = index),
                  );
                }),
              ),
            ),
          ),
          // Content
          Expanded(
            child: IndexedStack(
              index: _selectedTab,
              children: [
                _GrossingTab(),
                _ProcessingTab(),
                _EmbeddingTab(),
                _SectioningTab(),
                _StainingTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  IconData _getTabIcon(int index) {
    switch (index) {
      case 0:
        return Icons.cut;
      case 1:
        return Icons.settings;
      case 2:
        return Icons.crop;
      case 3:
        return Icons.content_cut;
      case 4:
        return Icons.palette;
      default:
        return Icons.science;
    }
  }
}

class _WorkflowTab extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  const _WorkflowTab({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        decoration: BoxDecoration(
          color: isSelected ? Colors.blue.shade50 : Colors.transparent,
          border: Border(
            bottom: BorderSide(
              color: isSelected ? Colors.blue.shade700 : Colors.transparent,
              width: 3,
            ),
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: isSelected ? Colors.blue.shade700 : Colors.grey.shade600,
              size: 20,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                color: isSelected ? Colors.blue.shade700 : Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GrossingTab extends StatefulWidget {
  @override
  State<_GrossingTab> createState() => _GrossingTabState();
}

class _GrossingTabState extends State<_GrossingTab> {
  final TextEditingController _accessionIdController = TextEditingController();
  final TextEditingController _grossDescriptionController = TextEditingController();
  final TextEditingController _numberOfBlocksController = TextEditingController(text: '1');
  Map<String, dynamic>? _selectedAccession;
  bool _isProcessing = false;

  // Helper function to safely convert ID to int
  int _toInt(dynamic value, {int defaultValue = 0}) {
    if (value == null) return defaultValue;
    if (value is int) return value;
    if (value is String) return int.tryParse(value) ?? defaultValue;
    return int.tryParse(value.toString()) ?? defaultValue;
  }

  @override
  void dispose() {
    _accessionIdController.dispose();
    _grossDescriptionController.dispose();
    _numberOfBlocksController.dispose();
    super.dispose();
  }

  Future<void> _searchAccession() async {
    if (_accessionIdController.text.isEmpty) return;

    try {
      final dbProvider = context.read<DatabaseProvider>();
      final accessions = await dbProvider.db.rawQuery(
        '''SELECT a.*, o.order_number, o.test_type, p.first_name, p.last_name
           FROM accessions a
           JOIN orders o ON a.order_id = o.id
           JOIN patients p ON o.patient_id = p.id
           WHERE a.accession_id LIKE ?''',
        ['%${_accessionIdController.text}%'],
      );

      if (accessions.isNotEmpty) {
        setState(() => _selectedAccession = accessions.first);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Accession not found')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  Future<void> _saveGrossing() async {
    if (_selectedAccession == null || _grossDescriptionController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select accession and enter gross description')),
      );
      return;
    }

    setState(() => _isProcessing = true);

    try {
      final user = context.read<AuthProvider>().user!;
      final dbProvider = context.read<DatabaseProvider>();
      final numberOfBlocks = int.tryParse(_numberOfBlocksController.text) ?? 1;

      // Safely convert IDs to int
      final accessionIdValue = _selectedAccession!['id'];
      final accessionIdInt = _toInt(accessionIdValue);
      if (accessionIdInt == 0) {
        throw Exception('Invalid accession ID');
      }

      final userIdValue = user.id;
      final userId = _toInt(userIdValue, defaultValue: 1);

      final orderIdValue = _selectedAccession!['order_id'];
      final orderId = _toInt(orderIdValue);
      if (orderId == 0) {
        throw Exception('Invalid order ID');
      }

      // Get or create specimen part
      final specimenParts = await dbProvider.db.rawQuery(
        'SELECT id FROM specimen_parts WHERE accession_id = ? LIMIT 1',
        [accessionIdInt],
      );
      
      int specimenPartId;
      if (specimenParts.isEmpty) {
        // Create a default specimen part if none exists
        final accessionId = _selectedAccession!['accession_id']?.toString() ?? 'UNKNOWN';
        final partId = await dbProvider.db.insert('specimen_parts', {
          'part_id': '$accessionId-PART-001',
          'accession_id': accessionIdInt,
          'part_label': 'Main Specimen',
          'description': 'Primary tissue specimen',
          'created_by': userId,
        });
        specimenPartId = partId;
      } else {
        specimenPartId = _toInt(specimenParts.first['id']);
      }

      // Check if blocks already exist for this specimen part
      final existingBlocks = await dbProvider.db.rawQuery(
        'SELECT block_id FROM blocks WHERE specimen_part_id = ?',
        [specimenPartId],
      );
      
      final existingBlockIds = existingBlocks.map((b) => b['block_id'] as String).toSet();

      // Create blocks only if they don't already exist
      final accessionId = _selectedAccession!['accession_id']?.toString() ?? 'UNKNOWN';
      for (int i = 1; i <= numberOfBlocks; i++) {
        final blockId = '$accessionId-BLK-${i.toString().padLeft(3, '0')}';
        
        // Only insert if block doesn't exist
        if (!existingBlockIds.contains(blockId)) {
          await dbProvider.db.insert('blocks', {
            'block_id': blockId,
            'specimen_part_id': specimenPartId,
            'block_number': i,
            'created_by': userId,
          });
        }
      }

      // Check if grossing record already exists
      final existingGrossingRecords = await dbProvider.db.rawQuery(
        'SELECT id FROM grossing_records WHERE accession_id = ? AND specimen_part_id = ?',
        [accessionIdInt, specimenPartId],
      );

      if (existingGrossingRecords.isNotEmpty) {
        // Update existing grossing record
        await dbProvider.db.update(
          'grossing_records',
          {
            'gross_description': _grossDescriptionController.text,
            'number_of_blocks': numberOfBlocks,
            'grossed_by': userId,
            'grossed_date': DateTime.now().toIso8601String(),
          },
          where: 'id = ?',
          whereArgs: [_toInt(existingGrossingRecords.first['id'])],
        );
      } else {
        // Create new grossing record
        await dbProvider.db.insert('grossing_records', {
          'accession_id': accessionIdInt,
          'specimen_part_id': specimenPartId,
          'gross_description': _grossDescriptionController.text,
          'number_of_blocks': numberOfBlocks,
          'grossed_by': userId,
          'grossed_date': DateTime.now().toIso8601String(),
        });
      }

      // Update order status
      await dbProvider.updateOrderStatus(
        orderId,
        'grossed',
        userId,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Grossing record saved successfully'),
            backgroundColor: Colors.green,
          ),
        );

        setState(() {
          _selectedAccession = null;
          _accessionIdController.clear();
          _grossDescriptionController.clear();
          _numberOfBlocksController.text = '1';
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: _GrossingForm(
            accessionIdController: _accessionIdController,
            grossDescriptionController: _grossDescriptionController,
            numberOfBlocksController: _numberOfBlocksController,
            selectedAccession: _selectedAccession,
            isProcessing: _isProcessing,
            onSearch: _searchAccession,
            onSave: _saveGrossing,
          ),
        ),
        const SizedBox(width: 1),
        Expanded(
          flex: 3,
          child: _GrossingWorklist(),
        ),
      ],
    );
  }
}

class _GrossingForm extends StatelessWidget {
  final TextEditingController accessionIdController;
  final TextEditingController grossDescriptionController;
  final TextEditingController numberOfBlocksController;
  final Map<String, dynamic>? selectedAccession;
  final bool isProcessing;
  final VoidCallback onSearch;
  final VoidCallback onSave;

  const _GrossingForm({
    required this.accessionIdController,
    required this.grossDescriptionController,
    required this.numberOfBlocksController,
    required this.selectedAccession,
    required this.isProcessing,
    required this.onSearch,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.purple.shade50,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.cut, color: Colors.purple.shade700, size: 28),
                ),
                const SizedBox(width: 12),
                const Text(
                  'Grossing',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1a202c),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),
            _FormField(
              label: 'Scan Accession ID *',
              child: TextField(
                controller: accessionIdController,
                decoration: InputDecoration(
                  hintText: 'Scan or enter accession ID',
                  prefixIcon: const Icon(Icons.qr_code),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.search),
                    onPressed: onSearch,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
                onSubmitted: (_) => onSearch(),
              ),
            ),
            if (selectedAccession != null) ...[
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.purple.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.purple.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      selectedAccession!['accession_id']?.toString() ?? 'N/A',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.purple.shade700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${selectedAccession!['first_name']} ${selectedAccession!['last_name']}',
                      style: TextStyle(color: Colors.grey.shade700),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 24),
            _FormField(
              label: 'Gross Description *',
              child: TextField(
                controller: grossDescriptionController,
                decoration: InputDecoration(
                  hintText: 'Enter gross description or dictation notes...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  contentPadding: const EdgeInsets.all(16),
                ),
                maxLines: 6,
              ),
            ),
            const SizedBox(height: 24),
            _FormField(
              label: 'Number of Blocks',
              child: TextField(
                controller: numberOfBlocksController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  hintText: '1',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
              ),
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: isProcessing || selectedAccession == null ? null : onSave,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.purple.shade700,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: isProcessing
                    ? const CircularProgressIndicator()
                    : const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.save),
                          SizedBox(width: 8),
                          Text('Save Grossing Record'),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GrossingWorklist extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFF5F7FA),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.white,
            child: const Text(
              'Grossing Worklist',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1a202c),
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: context.read<DatabaseProvider>().db.rawQuery(
                '''SELECT a.*, o.order_number, o.test_type, p.first_name, p.last_name
                   FROM accessions a
                   JOIN orders o ON a.order_id = o.id
                   JOIN patients p ON o.patient_id = p.id
                   WHERE o.status = 'accessioned'
                   ORDER BY a.received_date ASC
                   LIMIT 50''',
              ),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final accessions = snapshot.data ?? [];

                if (accessions.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.check_circle_outline, size: 48, color: Colors.grey.shade300),
                        const SizedBox(height: 12),
                        Text(
                          'No accessions pending grossing',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: accessions.length,
                  itemBuilder: (context, index) {
                    final accession = accessions[index];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.grey.shade200,
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                accession['accession_id']?.toString() ?? 'N/A',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.purple.shade50,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'PENDING',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.purple.shade700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${accession['first_name']} ${accession['last_name']}',
                            style: TextStyle(color: Colors.grey.shade700),
                          ),
                          Text(
                            accession['test_type']?.toString() ?? 'N/A',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ProcessingTab extends StatefulWidget {
  @override
  State<_ProcessingTab> createState() => _ProcessingTabState();
}

class _ProcessingTabState extends State<_ProcessingTab> {
  final TextEditingController _accessionIdController = TextEditingController();
  final TextEditingController _processorIdController = TextEditingController();
  final TextEditingController _reagentLotsController = TextEditingController();
  final TextEditingController _programNameController = TextEditingController();
  DateTime? _startTime;
  DateTime? _endTime;
  Map<String, dynamic>? _selectedAccession;
  bool _isProcessing = false;

  // Helper function to safely convert ID to int
  int _toInt(dynamic value, {int defaultValue = 0}) {
    if (value == null) return defaultValue;
    if (value is int) return value;
    if (value is String) return int.tryParse(value) ?? defaultValue;
    return int.tryParse(value.toString()) ?? defaultValue;
  }

  @override
  void dispose() {
    _accessionIdController.dispose();
    _processorIdController.dispose();
    _reagentLotsController.dispose();
    _programNameController.dispose();
    super.dispose();
  }

  Future<void> _saveProcessing() async {
    if (_selectedAccession == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an accession')),
      );
      return;
    }

    setState(() => _isProcessing = true);

    try {
      final user = context.read<AuthProvider>().user!;
      final dbProvider = context.read<DatabaseProvider>();

      // Safely convert IDs to int
      final accessionIdValue = _selectedAccession!['id'];
      final accessionIdInt = _toInt(accessionIdValue);
      if (accessionIdInt == 0) {
        throw Exception('Invalid accession ID');
      }

      final userIdValue = user.id;
      final userId = _toInt(userIdValue, defaultValue: 1);

      final orderIdValue = _selectedAccession!['order_id'];
      final orderId = _toInt(orderIdValue);
      if (orderId == 0) {
        throw Exception('Invalid order ID');
      }

      await dbProvider.db.insert('processing_records', {
        'accession_id': accessionIdInt,
        'processor_id': _processorIdController.text.isEmpty ? null : _processorIdController.text,
        'start_time': _startTime?.toIso8601String(),
        'end_time': _endTime?.toIso8601String(),
        'reagent_lots': _reagentLotsController.text.isEmpty ? null : _reagentLotsController.text,
        'program_name': _programNameController.text.isEmpty ? null : _programNameController.text,
        'created_by': userId,
      });

      await dbProvider.updateOrderStatus(
        orderId,
        'processing',
        userId,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Processing record saved'),
            backgroundColor: Colors.green,
          ),
        );
        _resetForm();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  Future<void> _searchAccession() async {
    if (_accessionIdController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter accession ID')),
      );
      return;
    }

    try {
      final dbProvider = context.read<DatabaseProvider>();
      final accessions = await dbProvider.db.rawQuery(
        '''SELECT a.*, o.order_number, o.test_type, o.id as order_id, p.first_name, p.last_name
           FROM accessions a
           JOIN orders o ON a.order_id = o.id
           JOIN patients p ON o.patient_id = p.id
           WHERE a.accession_id LIKE ?''',
        ['%${_accessionIdController.text.trim()}%'],
      );

      if (accessions.isNotEmpty) {
        setState(() => _selectedAccession = accessions.first);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Accession found: ${accessions.first['accession_id']}'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        setState(() => _selectedAccession = null);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Accession not found'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  void _resetForm() {
    setState(() {
      _selectedAccession = null;
      _accessionIdController.clear();
      _processorIdController.clear();
      _reagentLotsController.clear();
      _programNameController.clear();
      _startTime = null;
      _endTime = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: Container(
            color: Colors.white,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade50,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(Icons.settings, color: Colors.orange.shade700, size: 28),
                      ),
                      const SizedBox(width: 12),
                      const Text(
                        'Processing',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1a202c),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),
                  _FormField(
                    label: 'Scan Accession ID *',
                    child: TextField(
                      controller: _accessionIdController,
                      decoration: InputDecoration(
                        hintText: 'Scan or enter accession ID',
                        prefixIcon: const Icon(Icons.qr_code),
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.search),
                          onPressed: _searchAccession,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onSubmitted: (_) => _searchAccession(),
                    ),
                  ),
                  const SizedBox(height: 24),
                  _FormField(
                    label: 'Processor ID',
                    child: TextField(
                      controller: _processorIdController,
                      decoration: InputDecoration(
                        hintText: 'Enter processor ID',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: _FormField(
                          label: 'Start Time',
                          child: InkWell(
                            onTap: () async {
                              final time = await showTimePicker(
                                context: context,
                                initialTime: TimeOfDay.now(),
                              );
                              if (time != null) {
                                setState(() {
                                  _startTime = DateTime(
                                    DateTime.now().year,
                                    DateTime.now().month,
                                    DateTime.now().day,
                                    time.hour,
                                    time.minute,
                                  );
                                });
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.grey.shade300),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.access_time, color: Colors.grey.shade600),
                                  const SizedBox(width: 8),
                                  Text(
                                    _startTime != null
                                        ? '${_startTime!.hour.toString().padLeft(2, '0')}:${_startTime!.minute.toString().padLeft(2, '0')}'
                                        : 'Select time',
                                    style: TextStyle(color: Colors.grey.shade700),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _FormField(
                          label: 'End Time',
                          child: InkWell(
                            onTap: () async {
                              final time = await showTimePicker(
                                context: context,
                                initialTime: TimeOfDay.now(),
                              );
                              if (time != null) {
                                setState(() {
                                  _endTime = DateTime(
                                    DateTime.now().year,
                                    DateTime.now().month,
                                    DateTime.now().day,
                                    time.hour,
                                    time.minute,
                                  );
                                });
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.grey.shade300),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.access_time, color: Colors.grey.shade600),
                                  const SizedBox(width: 8),
                                  Text(
                                    _endTime != null
                                        ? '${_endTime!.hour.toString().padLeft(2, '0')}:${_endTime!.minute.toString().padLeft(2, '0')}'
                                        : 'Select time',
                                    style: TextStyle(color: Colors.grey.shade700),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  _FormField(
                    label: 'Reagent Lots',
                    child: TextField(
                      controller: _reagentLotsController,
                      decoration: InputDecoration(
                        hintText: 'Enter reagent lot numbers',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  _FormField(
                    label: 'Program Name',
                    child: TextField(
                      controller: _programNameController,
                      decoration: InputDecoration(
                        hintText: 'Enter program name',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                  if (_selectedAccession != null) ...[
                    const SizedBox(height: 24),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.green.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.green.shade200),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.check_circle, color: Colors.green.shade700),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Accession Selected',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.green.shade900,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${_selectedAccession!['accession_id']} - ${_selectedAccession!['first_name']} ${_selectedAccession!['last_name']}',
                                  style: TextStyle(
                                    color: Colors.green.shade900,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              setState(() {
                                _selectedAccession = null;
                              });
                            },
                            color: Colors.green.shade700,
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 32),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: (_isProcessing || _selectedAccession == null) ? null : _saveProcessing,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.orange.shade700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: _isProcessing
                          ? const CircularProgressIndicator()
                          : const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.save),
                                SizedBox(width: 8),
                                Text('Save Processing Record'),
                              ],
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 1),
        Expanded(
          flex: 3,
          child: _ProcessingWorklist(
            onAccessionSelected: (accessionId) {
              _accessionIdController.text = accessionId;
              _searchAccession();
            },
          ),
        ),
      ],
    );
  }
}

class _ProcessingWorklist extends StatefulWidget {
  final Function(String) onAccessionSelected;

  const _ProcessingWorklist({required this.onAccessionSelected});

  @override
  State<_ProcessingWorklist> createState() => _ProcessingWorklistState();
}

class _ProcessingWorklistState extends State<_ProcessingWorklist> {
  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFF5F7FA),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.white,
            child: const Text(
              'Processing Worklist',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1a202c),
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: context.read<DatabaseProvider>().db.rawQuery(
                '''SELECT a.*, o.order_number, p.first_name, p.last_name
                   FROM accessions a
                   JOIN orders o ON a.order_id = o.id
                   JOIN patients p ON o.patient_id = p.id
                   WHERE o.status = 'grossed'
                   ORDER BY a.received_date ASC
                   LIMIT 50''',
              ),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final accessions = snapshot.data ?? [];

                if (accessions.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.check_circle_outline, size: 48, color: Colors.grey.shade300),
                        const SizedBox(height: 12),
                        Text(
                          'No accessions pending processing',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: accessions.length,
                  itemBuilder: (context, index) {
                    final accession = accessions[index];
                    return InkWell(
                      onTap: () {
                        final accessionId = accession['accession_id']?.toString() ?? '';
                        if (accessionId.isNotEmpty) {
                          widget.onAccessionSelected(accessionId);
                        }
                      },
                      child: _WorklistItem(
                        accessionId: accession['accession_id']?.toString() ?? 'N/A',
                        patientName: '${accession['first_name']} ${accession['last_name']}',
                        testType: accession['test_type']?.toString() ?? 'N/A',
                        color: Colors.orange,
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _EmbeddingTab extends StatefulWidget {
  @override
  State<_EmbeddingTab> createState() => _EmbeddingTabState();
}

class _EmbeddingTabState extends State<_EmbeddingTab> {
  final TextEditingController _blockBarcodeController = TextEditingController();
  bool _isProcessing = false;

  // Helper function to safely convert ID to int
  int _toInt(dynamic value, {int defaultValue = 0}) {
    if (value == null) return defaultValue;
    if (value is int) return value;
    if (value is String) return int.tryParse(value) ?? defaultValue;
    return int.tryParse(value.toString()) ?? defaultValue;
  }

  @override
  void dispose() {
    _blockBarcodeController.dispose();
    super.dispose();
  }

  Future<void> _processEmbedding() async {
    if (_blockBarcodeController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please scan block barcode')),
      );
      return;
    }

    setState(() => _isProcessing = true);

    try {
      final user = context.read<AuthProvider>().user!;
      final dbProvider = context.read<DatabaseProvider>();

      // Find block by barcode
      String searchTerm = _blockBarcodeController.text.trim();
      final blocks = await dbProvider.db.rawQuery(
        'SELECT * FROM blocks WHERE block_id = ?',
        [searchTerm],
      );

      if (blocks.isEmpty) {
        // Check if user entered an Order ID or Accession ID by mistake
        final orderCheck = await dbProvider.db.rawQuery(
          'SELECT id FROM orders WHERE order_number = ?',
          [searchTerm],
        );
        
        final accessionCheck = await dbProvider.db.rawQuery(
          'SELECT id FROM accessions WHERE accession_id = ?',
          [searchTerm],
        );
        
        String errorMessage = 'Block not found';
        if (orderCheck.isNotEmpty) {
          errorMessage = 'You entered an Order ID. Blocks are created during Grossing. Please complete Grossing first, then use the Block ID for Embedding.';
        } else if (accessionCheck.isNotEmpty) {
          errorMessage = 'You entered an Accession ID. Blocks are created during Grossing. Please complete Grossing first, then use the Block ID for Embedding.';
        } else {
          errorMessage = 'Block not found. Make sure you:\n1. Completed Grossing stage (blocks are created there)\n2. Are scanning the correct Block ID (not Order ID or Accession ID)';
        }
        throw Exception(errorMessage);
      }

      // Safely convert IDs to int
      final blockIdValue = blocks.first['id'];
      final blockId = _toInt(blockIdValue);
      if (blockId == 0) {
        throw Exception('Invalid block ID');
      }

      final userIdValue = user.id;
      final userId = _toInt(userIdValue, defaultValue: 1);

      final specimenPartIdValue = blocks.first['specimen_part_id'];
      final specimenPartId = _toInt(specimenPartIdValue);

      // Update block with embedding info
      await dbProvider.db.update(
        'blocks',
        {
          'embedding_date': DateTime.now().toIso8601String(),
          'embedded_by': userId,
        },
        where: 'id = ?',
        whereArgs: [blockId],
      );

      // Get accession to update order status
      final specimenParts = await dbProvider.db.rawQuery(
        'SELECT accession_id FROM specimen_parts WHERE id = ?',
        [specimenPartId],
      );

      if (specimenParts.isNotEmpty) {
        final accessionIdValue = specimenParts.first['accession_id'];
        final accessionId = _toInt(accessionIdValue);

        final accessions = await dbProvider.db.rawQuery(
          'SELECT order_id FROM accessions WHERE id = ?',
          [accessionId],
        );

        if (accessions.isNotEmpty) {
          final orderIdValue = accessions.first['order_id'];
          final orderId = _toInt(orderIdValue);
          if (orderId != 0) {
            await dbProvider.updateOrderStatus(
              orderId,
              'embedded',
              userId,
            );
          }
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Embedding recorded successfully'),
            backgroundColor: Colors.green,
          ),
        );
        _blockBarcodeController.clear();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: Container(
            color: Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.indigo.shade50,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(Icons.crop, color: Colors.indigo.shade700, size: 28),
                      ),
                      const SizedBox(width: 12),
                      const Text(
                        'Embedding',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1a202c),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),
                  _FormField(
                    label: 'Scan Block Barcode *',
                    child: TextField(
                      controller: _blockBarcodeController,
                      decoration: InputDecoration(
                        hintText: 'Scan or enter Block ID (not Order ID)',
                        prefixIcon: const Icon(Icons.qr_code),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onSubmitted: (_) => _processEmbedding(),
                      autofocus: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.blue.shade200),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.info_outline, color: Colors.blue.shade700, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Important',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blue.shade900,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Blocks are created during the Grossing stage. Make sure Grossing is completed first. Use the Block ID (e.g., BLK-001), not the Order ID or Accession ID.',
                                style: TextStyle(
                                  color: Colors.blue.shade900,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _isProcessing ? null : _processEmbedding,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.indigo.shade700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: _isProcessing
                          ? const CircularProgressIndicator()
                          : const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.check),
                                SizedBox(width: 8),
                                Text('Record Embedding'),
                              ],
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 1),
        Expanded(
          flex: 3,
          child: _EmbeddingWorklist(
            onBlockSelected: (blockId) {
              _blockBarcodeController.text = blockId;
            },
          ),
        ),
      ],
    );
  }
}

class _EmbeddingWorklist extends StatelessWidget {
  final Function(String) onBlockSelected;

  const _EmbeddingWorklist({required this.onBlockSelected});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFF5F7FA),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.white,
            child: const Text(
              'Embedding Worklist',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1a202c),
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: context.read<DatabaseProvider>().db.rawQuery(
                '''SELECT b.*, sp.part_id, a.accession_id
                   FROM blocks b
                   JOIN specimen_parts sp ON b.specimen_part_id = sp.id
                   JOIN accessions a ON sp.accession_id = a.id
                   WHERE b.embedding_date IS NULL
                   ORDER BY b.created_at ASC
                   LIMIT 50''',
              ),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final blocks = snapshot.data ?? [];

                if (blocks.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.check_circle_outline, size: 48, color: Colors.grey.shade300),
                        const SizedBox(height: 12),
                        Text(
                          'No blocks pending embedding',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: blocks.length,
                  itemBuilder: (context, index) {
                    final block = blocks[index];
                    final blockId = block['block_id']?.toString() ?? '';
                    return InkWell(
                      onTap: () {
                        if (blockId.isNotEmpty) {
                          onBlockSelected(blockId);
                        }
                      },
                      child: _WorklistItem(
                        accessionId: block['accession_id']?.toString() ?? 'N/A',
                        patientName: 'Block ${blockId}',
                        testType: 'Part: ${block['part_id']?.toString() ?? 'N/A'}',
                        color: Colors.indigo,
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SectioningTab extends StatefulWidget {
  @override
  State<_SectioningTab> createState() => _SectioningTabState();
}

class _SectioningTabState extends State<_SectioningTab> {
  final TextEditingController _blockBarcodeController = TextEditingController();
  final TextEditingController _microtomeIdController = TextEditingController();
  final TextEditingController _thicknessController = TextEditingController(text: '4');
  final TextEditingController _numberOfSlidesController = TextEditingController(text: '1');
  bool _isProcessing = false;

  // Helper function to safely convert ID to int
  int _toInt(dynamic value, {int defaultValue = 0}) {
    if (value == null) return defaultValue;
    if (value is int) return value;
    if (value is String) return int.tryParse(value) ?? defaultValue;
    return int.tryParse(value.toString()) ?? defaultValue;
  }

  @override
  void dispose() {
    _blockBarcodeController.dispose();
    _microtomeIdController.dispose();
    _thicknessController.dispose();
    _numberOfSlidesController.dispose();
    super.dispose();
  }

  Future<void> _processSectioning() async {
    if (_blockBarcodeController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please scan block barcode')),
      );
      return;
    }

    setState(() => _isProcessing = true);

    try {
      final user = context.read<AuthProvider>().user!;
      final dbProvider = context.read<DatabaseProvider>();

      // Find block
      final blocks = await dbProvider.db.rawQuery(
        'SELECT * FROM blocks WHERE block_id = ?',
        [_blockBarcodeController.text.trim()],
      );

      if (blocks.isEmpty) {
        throw Exception('Block not found');
      }

      final block = blocks.first;
      final numberOfSlides = int.tryParse(_numberOfSlidesController.text) ?? 1;

      // Safely convert IDs to int
      final blockIdValue = block['id'];
      final blockId = _toInt(blockIdValue);
      if (blockId == 0) {
        throw Exception('Invalid block ID');
      }

      final userIdValue = user.id;
      final userId = _toInt(userIdValue, defaultValue: 1);

      final specimenPartIdValue = block['specimen_part_id'];
      final specimenPartId = _toInt(specimenPartIdValue);

      // Check for existing slides for this block
      final existingSlides = await dbProvider.db.rawQuery(
        'SELECT slide_id, slide_number FROM slides WHERE block_id = ?',
        [blockId],
      );
      
      final existingSlideIds = existingSlides.map((s) => s['slide_id'] as String).toSet();
      final existingSlideNumbers = existingSlides.map((s) => _toInt(s['slide_number'])).toSet();
      
      // Find the next available slide number
      int nextSlideNumber = 1;
      if (existingSlideNumbers.isNotEmpty) {
        nextSlideNumber = (existingSlideNumbers.reduce((a, b) => a > b ? a : b)) + 1;
      }

      // Create slides only if they don't already exist
      final blockIdStr = block['block_id']?.toString() ?? '';
      for (int i = 0; i < numberOfSlides; i++) {
        final slideNumber = nextSlideNumber + i;
        final slideId = '$blockIdStr-$slideNumber';
        
        // Only insert if slide doesn't exist
        if (!existingSlideIds.contains(slideId)) {
          await dbProvider.db.insert('slides', {
            'slide_id': slideId,
            'block_id': blockId,
            'slide_number': slideNumber,
            'sectioning_date': DateTime.now().toIso8601String(),
            'sectioned_by': userId,
            'microtome_id': _microtomeIdController.text.isEmpty ? null : _microtomeIdController.text,
            'thickness_um': int.tryParse(_thicknessController.text),
            'created_by': userId,
          });
        }
      }

      // Update order status
      final specimenParts = await dbProvider.db.rawQuery(
        'SELECT accession_id FROM specimen_parts WHERE id = ?',
        [specimenPartId],
      );

      if (specimenParts.isNotEmpty) {
        final accessionIdValue = specimenParts.first['accession_id'];
        final accessionId = _toInt(accessionIdValue);

        final accessions = await dbProvider.db.rawQuery(
          'SELECT order_id FROM accessions WHERE id = ?',
          [accessionId],
        );

        if (accessions.isNotEmpty) {
          final orderIdValue = accessions.first['order_id'];
          final orderId = _toInt(orderIdValue);
          if (orderId != 0) {
            await dbProvider.updateOrderStatus(
              orderId,
              'sectioned',
              userId,
            );
          }
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Created $numberOfSlides slide(s) successfully'),
            backgroundColor: Colors.green,
          ),
        );
        _blockBarcodeController.clear();
        _microtomeIdController.clear();
        _thicknessController.text = '4';
        _numberOfSlidesController.text = '1';
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: Container(
            color: Colors.white,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.teal.shade50,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(Icons.content_cut, color: Colors.teal.shade700, size: 28),
                      ),
                      const SizedBox(width: 12),
                      const Text(
                        'Sectioning',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1a202c),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),
                  _FormField(
                    label: 'Scan Block Barcode *',
                    child: TextField(
                      controller: _blockBarcodeController,
                      decoration: InputDecoration(
                        hintText: 'Scan block barcode',
                        prefixIcon: const Icon(Icons.qr_code),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  _FormField(
                    label: 'Microtome ID',
                    child: TextField(
                      controller: _microtomeIdController,
                      decoration: InputDecoration(
                        hintText: 'Enter microtome ID',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: _FormField(
                          label: 'Thickness (μm)',
                          child: TextField(
                            controller: _thicknessController,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              hintText: '4',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _FormField(
                          label: 'Number of Slides',
                          child: TextField(
                            controller: _numberOfSlidesController,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              hintText: '1',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _isProcessing ? null : _processSectioning,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.teal.shade700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: _isProcessing
                          ? const CircularProgressIndicator()
                          : const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.add),
                                SizedBox(width: 8),
                                Text('Create Slides'),
                              ],
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 1),
        Expanded(
          flex: 3,
          child: _SectioningWorklist(),
        ),
      ],
    );
  }
}

class _SectioningWorklist extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFF5F7FA),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.white,
            child: const Text(
              'Sectioning Worklist',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1a202c),
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: context.read<DatabaseProvider>().db.rawQuery(
                '''SELECT b.*, sp.part_id, a.accession_id
                   FROM blocks b
                   JOIN specimen_parts sp ON b.specimen_part_id = sp.id
                   JOIN accessions a ON sp.accession_id = a.id
                   WHERE b.embedding_date IS NOT NULL
                   AND NOT EXISTS (
                     SELECT 1 FROM slides s WHERE s.block_id = b.id
                   )
                   ORDER BY b.embedding_date ASC
                   LIMIT 50''',
              ),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final blocks = snapshot.data ?? [];

                if (blocks.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.check_circle_outline, size: 48, color: Colors.grey.shade300),
                        const SizedBox(height: 12),
                        Text(
                          'No blocks pending sectioning',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: blocks.length,
                  itemBuilder: (context, index) {
                    final block = blocks[index];
                    return _WorklistItem(
                      accessionId: block['accession_id']?.toString() ?? 'N/A',
                      patientName: 'Block ${block['block_id']?.toString() ?? 'N/A'}',
                      testType: 'Part: ${block['part_id']?.toString() ?? 'N/A'}',
                      color: Colors.teal,
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _StainingTab extends StatefulWidget {
  @override
  State<_StainingTab> createState() => _StainingTabState();
}

class _StainingTabState extends State<_StainingTab> {
  final TextEditingController _slideBarcodeController = TextEditingController();
  final TextEditingController _stainingTypeController = TextEditingController(text: 'H&E');
  String _qcStatus = 'pending';
  final TextEditingController _qcNotesController = TextEditingController();
  bool _isProcessing = false;

  // Helper function to safely convert ID to int
  int _toInt(dynamic value, {int defaultValue = 0}) {
    if (value == null) return defaultValue;
    if (value is int) return value;
    if (value is String) return int.tryParse(value) ?? defaultValue;
    return int.tryParse(value.toString()) ?? defaultValue;
  }

  @override
  void dispose() {
    _slideBarcodeController.dispose();
    _stainingTypeController.dispose();
    _qcNotesController.dispose();
    super.dispose();
  }

  Future<void> _processStaining() async {
    if (_slideBarcodeController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please scan slide barcode')),
      );
      return;
    }

    setState(() => _isProcessing = true);

    try {
      final user = context.read<AuthProvider>().user!;
      final dbProvider = context.read<DatabaseProvider>();

      // Find slide
      final slides = await dbProvider.db.rawQuery(
        'SELECT * FROM slides WHERE slide_id = ?',
        [_slideBarcodeController.text.trim()],
      );

      if (slides.isEmpty) {
        throw Exception('Slide not found');
      }

      final slide = slides.first;

      // Safely convert IDs to int
      final slideIdValue = slide['id'];
      final slideId = _toInt(slideIdValue);
      if (slideId == 0) {
        throw Exception('Invalid slide ID');
      }

      final userIdValue = user.id;
      final userId = _toInt(userIdValue, defaultValue: 1);

      final blockIdValue = slide['block_id'];
      final blockId = _toInt(blockIdValue);

      // Update slide with staining info
      await dbProvider.db.update(
        'slides',
        {
          'staining_type': _stainingTypeController.text,
          'staining_date': DateTime.now().toIso8601String(),
          'stained_by': userId,
          'qc_status': _qcStatus,
          'qc_notes': _qcNotesController.text.isEmpty ? null : _qcNotesController.text,
        },
        where: 'id = ?',
        whereArgs: [slideId],
      );

      // Create QC log
      await dbProvider.db.insert('qc_logs', {
        'slide_id': slideId,
        'qc_type': 'staining',
        'qc_status': _qcStatus,
        'qc_notes': _qcNotesController.text.isEmpty ? null : _qcNotesController.text,
        'performed_by': userId,
        'performed_date': DateTime.now().toIso8601String(),
      });

      // Update order status if QC passed
      if (_qcStatus == 'passed') {
        final blocks = await dbProvider.db.rawQuery(
          'SELECT * FROM blocks WHERE id = ?',
          [blockId],
        );

        if (blocks.isNotEmpty) {
          final specimenPartIdValue = blocks.first['specimen_part_id'];
          final specimenPartId = _toInt(specimenPartIdValue);

          final specimenParts = await dbProvider.db.rawQuery(
            'SELECT accession_id FROM specimen_parts WHERE id = ?',
            [specimenPartId],
          );

          if (specimenParts.isNotEmpty) {
            final accessionIdValue = specimenParts.first['accession_id'];
            final accessionId = _toInt(accessionIdValue);

            final accessions = await dbProvider.db.rawQuery(
              'SELECT order_id FROM accessions WHERE id = ?',
              [accessionId],
            );

            if (accessions.isNotEmpty) {
              final orderIdValue = accessions.first['order_id'];
              final orderId = _toInt(orderIdValue);
              if (orderId != 0) {
                await dbProvider.updateOrderStatus(
                  orderId,
                  'stained',
                  userId,
                );
              }
            }
          }
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Staining ${_qcStatus == 'passed' ? 'completed' : 'recorded'}'),
            backgroundColor: _qcStatus == 'passed' ? Colors.green : Colors.orange,
          ),
        );
        _slideBarcodeController.clear();
        _stainingTypeController.text = 'H&E';
        _qcStatus = 'pending';
        _qcNotesController.clear();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: Container(
            color: Colors.white,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.pink.shade50,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(Icons.palette, color: Colors.pink.shade700, size: 28),
                      ),
                      const SizedBox(width: 12),
                      const Text(
                        'Staining',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1a202c),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),
                  _FormField(
                    label: 'Scan Slide Barcode *',
                    child: TextField(
                      controller: _slideBarcodeController,
                      decoration: InputDecoration(
                        hintText: 'Scan slide barcode',
                        prefixIcon: const Icon(Icons.qr_code),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  _FormField(
                    label: 'Staining Type',
                    child: DropdownButtonFormField<String>(
                      value: _stainingTypeController.text,
                      decoration: InputDecoration(
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'H&E', child: Text('H&E')),
                        DropdownMenuItem(value: 'IHC', child: Text('IHC')),
                        DropdownMenuItem(value: 'Special Stain', child: Text('Special Stain')),
                      ],
                      onChanged: (value) {
                        setState(() => _stainingTypeController.text = value ?? 'H&E');
                      },
                    ),
                  ),
                  const SizedBox(height: 24),
                  _FormField(
                    label: 'QC Status *',
                    child: DropdownButtonFormField<String>(
                      value: _qcStatus,
                      decoration: InputDecoration(
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'pending', child: Text('Pending')),
                        DropdownMenuItem(value: 'passed', child: Text('Passed')),
                        DropdownMenuItem(value: 'failed', child: Text('Failed')),
                        DropdownMenuItem(value: 'rejected', child: Text('Rejected')),
                      ],
                      onChanged: (value) => setState(() => _qcStatus = value ?? 'pending'),
                    ),
                  ),
                  const SizedBox(height: 24),
                  _FormField(
                    label: 'QC Notes',
                    child: TextField(
                      controller: _qcNotesController,
                      decoration: InputDecoration(
                        hintText: 'Enter QC notes if failed/rejected',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      maxLines: 3,
                    ),
                  ),
                  const SizedBox(height: 32),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _isProcessing ? null : _processStaining,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.pink.shade700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: _isProcessing
                          ? const CircularProgressIndicator()
                          : const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.check),
                                SizedBox(width: 8),
                                Text('Record Staining'),
                              ],
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 1),
        Expanded(
          flex: 3,
          child: _StainingWorklist(),
        ),
      ],
    );
  }
}

class _StainingWorklist extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFF5F7FA),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.white,
            child: const Text(
              'Staining Worklist',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1a202c),
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: context.read<DatabaseProvider>().db.rawQuery(
                '''SELECT s.*, b.block_id, a.accession_id
                   FROM slides s
                   JOIN blocks b ON s.block_id = b.id
                   JOIN specimen_parts sp ON b.specimen_part_id = sp.id
                   JOIN accessions a ON sp.accession_id = a.id
                   WHERE s.staining_date IS NULL
                   ORDER BY s.sectioning_date ASC
                   LIMIT 50''',
              ),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final slides = snapshot.data ?? [];

                if (slides.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.check_circle_outline, size: 48, color: Colors.grey.shade300),
                        const SizedBox(height: 12),
                        Text(
                          'No slides pending staining',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: slides.length,
                  itemBuilder: (context, index) {
                    final slide = slides[index];
                    return _WorklistItem(
                      accessionId: slide['accession_id']?.toString() ?? 'N/A',
                      patientName: 'Slide ${slide['slide_id']?.toString() ?? 'N/A'}',
                      testType: 'Block: ${slide['block_id']?.toString() ?? 'N/A'}',
                      color: Colors.pink,
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _WorklistItem extends StatelessWidget {
  final String accessionId;
  final String patientName;
  final String testType;
  final Color color;

  const _WorklistItem({
    required this.accessionId,
    required this.patientName,
    required this.testType,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.shade200,
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                accessionId,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'PENDING',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            patientName,
            style: TextStyle(color: Colors.grey.shade700),
          ),
          Text(
            testType,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }
}

class _FormField extends StatelessWidget {
  final String label;
  final Widget child;

  const _FormField({
    required this.label,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Colors.grey.shade700,
          ),
        ),
        const SizedBox(height: 8),
        child,
      ],
    );
  }
}
