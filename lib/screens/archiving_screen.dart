import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../widgets/app_drawer.dart';
import '../providers/database_provider.dart';
import '../providers/auth_provider.dart';

class ArchivingScreen extends StatefulWidget {
  const ArchivingScreen({super.key});

  @override
  State<ArchivingScreen> createState() => _ArchivingScreenState();
}

class _ArchivingScreenState extends State<ArchivingScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  
  // Archiving form controllers
  final TextEditingController _archiveSlideIdController = TextEditingController();
  final TextEditingController _archiveBlockIdController = TextEditingController();
  final TextEditingController _boxNumberController = TextEditingController();
  final TextEditingController _cabinetNumberController = TextEditingController();
  final TextEditingController _roomNumberController = TextEditingController();
  final TextEditingController _shelfNumberController = TextEditingController();
  
  // Disposal form controllers
  final TextEditingController _disposalSlideIdController = TextEditingController();
  final TextEditingController _disposalBlockIdController = TextEditingController();
  final TextEditingController _disposalReasonController = TextEditingController();
  final TextEditingController _retentionPeriodController = TextEditingController();
  String _disposalMethod = 'incineration';
  DateTime? _disposalDate;
  
  List<Map<String, dynamic>> _archivedItems = [];
  List<Map<String, dynamic>> _disposalLogs = [];
  bool _isLoading = false;

  // Helper function to safely convert ID to int
  int _toInt(dynamic value, {int defaultValue = 0}) {
    if (value == null) return defaultValue;
    if (value is int) return value;
    if (value is String) return int.tryParse(value) ?? defaultValue;
    return int.tryParse(value.toString()) ?? defaultValue;
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(_handleTabChange);
    _loadArchivedItems();
    _loadDisposalLogs();
  }

  @override
  void dispose() {
    _tabController.removeListener(_handleTabChange);
    _tabController.dispose();
    _searchController.dispose();
    _archiveSlideIdController.dispose();
    _archiveBlockIdController.dispose();
    _boxNumberController.dispose();
    _cabinetNumberController.dispose();
    _roomNumberController.dispose();
    _shelfNumberController.dispose();
    _disposalSlideIdController.dispose();
    _disposalBlockIdController.dispose();
    _disposalReasonController.dispose();
    _retentionPeriodController.dispose();
    super.dispose();
  }

  void _handleTabChange() {
    if (_tabController.indexIsChanging) {
      setState(() {
        _searchController.clear();
      });
    }
  }

  Future<void> _loadArchivedItems() async {
    setState(() => _isLoading = true);
    try {
      final dbProvider = context.read<DatabaseProvider>();
      final items = await dbProvider.db.rawQuery(
        '''SELECT al.*, 
                  s.slide_id, b.block_id,
                  o.order_number, p.first_name, p.last_name,
                  u.full_name as archived_by_name
           FROM archive_locations al
           LEFT JOIN slides s ON al.slide_id = s.id
           LEFT JOIN blocks b ON al.block_id = b.id
           LEFT JOIN specimen_parts sp ON b.specimen_part_id = sp.id
           LEFT JOIN accessions a ON sp.accession_id = a.id
           LEFT JOIN orders o ON a.order_id = o.id
           LEFT JOIN patients p ON o.patient_id = p.id
           LEFT JOIN users u ON al.archived_by = u.id
           ORDER BY al.archived_date DESC
           LIMIT 100''',
      );
      setState(() {
        _archivedItems = items;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading archived items: $e')),
        );
      }
    }
  }

  Future<void> _loadDisposalLogs() async {
    try {
      final dbProvider = context.read<DatabaseProvider>();
      final logs = await dbProvider.db.rawQuery(
        '''SELECT dl.*,
                  s.slide_id, b.block_id,
                  o.order_number, p.first_name, p.last_name,
                  u.full_name as disposal_officer_name
           FROM disposal_logs dl
           LEFT JOIN slides s ON dl.slide_id = s.id
           LEFT JOIN blocks b ON dl.block_id = b.id
           LEFT JOIN specimen_parts sp ON b.specimen_part_id = sp.id
           LEFT JOIN accessions a ON sp.accession_id = a.id
           LEFT JOIN orders o ON a.order_id = o.id
           LEFT JOIN patients p ON o.patient_id = p.id
           LEFT JOIN users u ON dl.disposal_officer = u.id
           ORDER BY dl.disposal_date DESC
           LIMIT 100''',
      );
      setState(() => _disposalLogs = logs);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading disposal logs: $e')),
        );
      }
    }
  }

  Future<void> _archiveItem() async {
    if (_archiveSlideIdController.text.isEmpty && _archiveBlockIdController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter either Slide ID or Block ID'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_boxNumberController.text.isEmpty && 
        _cabinetNumberController.text.isEmpty && 
        _roomNumberController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter at least one location identifier'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    try {
      final user = context.read<AuthProvider>().user!;
      final dbProvider = context.read<DatabaseProvider>();

      // Find slide or block
      int? slideId;
      int? blockId;

      if (_archiveSlideIdController.text.isNotEmpty) {
        final slideIdInput = _archiveSlideIdController.text.trim();
        final slides = await dbProvider.db.rawQuery(
          'SELECT id FROM slides WHERE slide_id = ?',
          [slideIdInput],
        );
        if (slides.isEmpty) {
          // Check if it might be a Block ID instead (doesn't end with -number)
          final mightBeBlockId = !slideIdInput.contains('-') || 
                                 !RegExp(r'-\d+$').hasMatch(slideIdInput);
          
          String errorMessage = 'Slide not found: $slideIdInput';
          
          if (mightBeBlockId) {
            // Check if it exists as a block
            final blocks = await dbProvider.db.rawQuery(
              'SELECT id FROM blocks WHERE block_id = ?',
              [slideIdInput],
            );
            if (blocks.isNotEmpty) {
              errorMessage += '\n\n⚠️ This appears to be a Block ID, not a Slide ID!\n';
              errorMessage += 'Please enter it in the "Block ID" field instead.\n';
              errorMessage += '\nBlock ID format: XP-26-000002-BLK-010 (no number at end)\n';
              errorMessage += 'Slide ID format: XP-26-000002-BLK-010-1 (ends with -number)';
            } else {
              errorMessage += '\n\nMake sure:\n';
              errorMessage += '1. The slide has been created in the Sectioning workflow\n';
              errorMessage += '2. You entered the correct Slide ID format\n';
              errorMessage += '   Slide ID: XP-26-000002-BLK-010-1 (has number suffix)\n';
              errorMessage += '   Block ID: XP-26-000002-BLK-010 (no number suffix)';
            }
          } else {
            errorMessage += '\n\nMake sure:\n';
            errorMessage += '1. The slide has been created in the Sectioning workflow\n';
            errorMessage += '2. You entered the correct Slide ID format (e.g., XP-26-000002-BLK-010-1)';
          }
          
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(errorMessage),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 7),
            ),
          );
          return;
        }
        slideId = _toInt(slides.first['id']);
        if (slideId == 0) {
          throw Exception('Invalid slide ID');
        }
      }

      if (_archiveBlockIdController.text.isNotEmpty) {
        final blockIdInput = _archiveBlockIdController.text.trim();
        final blocks = await dbProvider.db.rawQuery(
          'SELECT id FROM blocks WHERE block_id = ?',
          [blockIdInput],
        );
        if (blocks.isEmpty) {
          // Check if it might be a Slide ID instead (ends with -number)
          final mightBeSlideId = blockIdInput.contains('-') && 
                                 RegExp(r'-\d+$').hasMatch(blockIdInput);
          
          String errorMessage = 'Block not found: $blockIdInput';
          
          if (mightBeSlideId) {
            // Check if it exists as a slide
            final slides = await dbProvider.db.rawQuery(
              'SELECT id FROM slides WHERE slide_id = ?',
              [blockIdInput],
            );
            if (slides.isNotEmpty) {
              errorMessage += '\n\n⚠️ This appears to be a Slide ID, not a Block ID!\n';
              errorMessage += 'Please enter it in the "Slide ID" field instead.\n';
              errorMessage += '\nBlock ID format: XP-26-000002-BLK-010 (no number at end)\n';
              errorMessage += 'Slide ID format: XP-26-000002-BLK-010-1 (ends with -number)';
            } else {
              errorMessage += '\n\nMake sure:\n';
              errorMessage += '1. The block has been created in the Grossing workflow\n';
              errorMessage += '2. You entered the correct Block ID format\n';
              errorMessage += '   Block ID: XP-26-000002-BLK-010 (no number suffix)\n';
              errorMessage += '   Slide ID: XP-26-000002-BLK-010-1 (has number suffix)';
            }
          } else {
            errorMessage += '\n\nMake sure:\n';
            errorMessage += '1. The block has been created in the Grossing workflow\n';
            errorMessage += '2. You entered the correct Block ID format (e.g., XP-26-000002-BLK-010)';
          }
          
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(errorMessage),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 7),
            ),
          );
          return;
        }
        blockId = _toInt(blocks.first['id']);
        if (blockId == 0) {
          throw Exception('Invalid block ID');
        }
      }

      // Safely convert user ID to int
      final userIdValue = user.id;
      final userId = _toInt(userIdValue, defaultValue: 1);

      // Create archive record
      await dbProvider.db.insert('archive_locations', {
        'slide_id': slideId,
        'block_id': blockId,
        'box_number': _boxNumberController.text.trim().isEmpty ? null : _boxNumberController.text.trim(),
        'cabinet_number': _cabinetNumberController.text.trim().isEmpty ? null : _cabinetNumberController.text.trim(),
        'room_number': _roomNumberController.text.trim().isEmpty ? null : _roomNumberController.text.trim(),
        'shelf_number': _shelfNumberController.text.trim().isEmpty ? null : _shelfNumberController.text.trim(),
        'archived_by': userId,
      });

      // Update order status if applicable
      if (slideId != null || blockId != null) {
        // Find associated order
        String query = '''
          SELECT o.id FROM orders o
          JOIN accessions a ON o.id = a.order_id
          JOIN specimen_parts sp ON a.id = sp.accession_id
          JOIN blocks b ON sp.id = b.specimen_part_id
          WHERE 1=1
        ''';
        List<Object?> params = [];
        
        if (blockId != null) {
          query += ' AND b.id = ?';
          params.add(blockId);
        } else if (slideId != null) {
          query += ' AND EXISTS (SELECT 1 FROM slides s WHERE s.id = ? AND s.block_id = b.id)';
          params.add(slideId);
        }
        
        final orders = await dbProvider.db.rawQuery(query, params);
        if (orders.isNotEmpty) {
          final orderIdValue = orders.first['id'];
          final orderId = _toInt(orderIdValue);
          if (orderId != 0) {
            await dbProvider.updateOrderStatus(orderId, 'archived', userId);
          }
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Item archived successfully'),
            backgroundColor: Colors.green,
          ),
        );

        // Clear form
        _archiveSlideIdController.clear();
        _archiveBlockIdController.clear();
        _boxNumberController.clear();
        _cabinetNumberController.clear();
        _roomNumberController.clear();
        _shelfNumberController.clear();

        _loadArchivedItems();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error archiving item: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _disposeItem() async {
    if (_disposalSlideIdController.text.isEmpty && _disposalBlockIdController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter either Slide ID or Block ID'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_disposalDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select disposal date'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    try {
      final user = context.read<AuthProvider>().user!;
      final dbProvider = context.read<DatabaseProvider>();

      // Find slide or block
      int? slideId;
      int? blockId;

      if (_disposalSlideIdController.text.isNotEmpty) {
        final slides = await dbProvider.db.rawQuery(
          'SELECT id FROM slides WHERE slide_id = ?',
          [_disposalSlideIdController.text.trim()],
        );
        if (slides.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Slide not found: ${_disposalSlideIdController.text.trim()}\n\nMake sure:\n1. The slide has been created in the Sectioning workflow\n2. You entered the correct Slide ID format'),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 5),
            ),
          );
          return;
        }
        slideId = _toInt(slides.first['id']);
        if (slideId == 0) {
          throw Exception('Invalid slide ID');
        }
      }

      if (_disposalBlockIdController.text.isNotEmpty) {
        final blocks = await dbProvider.db.rawQuery(
          'SELECT id FROM blocks WHERE block_id = ?',
          [_disposalBlockIdController.text.trim()],
        );
        if (blocks.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Block not found: ${_disposalBlockIdController.text.trim()}\n\nMake sure:\n1. The block has been created in the Grossing workflow\n2. You entered the correct Block ID format'),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 5),
            ),
          );
          return;
        }
        blockId = _toInt(blocks.first['id']);
        if (blockId == 0) {
          throw Exception('Invalid block ID');
        }
      }

      // Safely convert user ID to int
      final userIdValue = user.id;
      final userId = _toInt(userIdValue, defaultValue: 1);

      // Create disposal record
      await dbProvider.db.insert('disposal_logs', {
        'slide_id': slideId,
        'block_id': blockId,
        'disposal_method': _disposalMethod,
        'disposal_date': _disposalDate!.toIso8601String(),
        'disposal_officer': userId,
        'disposal_reason': _disposalReasonController.text.trim().isEmpty 
            ? null 
            : _disposalReasonController.text.trim(),
        'retention_period_years': _retentionPeriodController.text.trim().isEmpty
            ? null
            : int.tryParse(_retentionPeriodController.text.trim()),
      });

      // Update order status if applicable
      if (slideId != null || blockId != null) {
        String query = '''
          SELECT o.id FROM orders o
          JOIN accessions a ON o.id = a.order_id
          JOIN specimen_parts sp ON a.id = sp.accession_id
          JOIN blocks b ON sp.id = b.specimen_part_id
          WHERE 1=1
        ''';
        List<Object?> params = [];
        
        if (blockId != null) {
          query += ' AND b.id = ?';
          params.add(blockId);
        } else if (slideId != null) {
          query += ' AND EXISTS (SELECT 1 FROM slides s WHERE s.id = ? AND s.block_id = b.id)';
          params.add(slideId);
        }
        
        final orders = await dbProvider.db.rawQuery(query, params);
        if (orders.isNotEmpty) {
          final orderIdValue = orders.first['id'];
          final orderId = _toInt(orderIdValue);
          if (orderId != 0) {
            await dbProvider.updateOrderStatus(orderId, 'disposed', userId);
          }
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Disposal logged successfully'),
            backgroundColor: Colors.green,
          ),
        );

        // Clear form
        _disposalSlideIdController.clear();
        _disposalBlockIdController.clear();
        _disposalReasonController.clear();
        _retentionPeriodController.clear();
        _disposalDate = null;
        _disposalMethod = 'incineration';

        _loadDisposalLogs();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error logging disposal: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  List<Map<String, dynamic>> get _filteredArchivedItems {
    if (_searchController.text.isEmpty) return _archivedItems;
    
    final searchTerm = _searchController.text.toLowerCase();
    return _archivedItems.where((item) {
      final slideId = item['slide_id']?.toString().toLowerCase() ?? '';
      final blockId = item['block_id']?.toString().toLowerCase() ?? '';
      final orderNumber = item['order_number']?.toString().toLowerCase() ?? '';
      final patientName = '${item['first_name'] ?? ''} ${item['last_name'] ?? ''}'.toLowerCase();
      final boxNumber = item['box_number']?.toString().toLowerCase() ?? '';
      final cabinetNumber = item['cabinet_number']?.toString().toLowerCase() ?? '';
      
      return slideId.contains(searchTerm) ||
          blockId.contains(searchTerm) ||
          orderNumber.contains(searchTerm) ||
          patientName.contains(searchTerm) ||
          boxNumber.contains(searchTerm) ||
          cabinetNumber.contains(searchTerm);
    }).toList();
  }

  List<Map<String, dynamic>> get _filteredDisposalLogs {
    if (_searchController.text.isEmpty) return _disposalLogs;
    
    final searchTerm = _searchController.text.toLowerCase();
    return _disposalLogs.where((log) {
      final slideId = log['slide_id']?.toString().toLowerCase() ?? '';
      final blockId = log['block_id']?.toString().toLowerCase() ?? '';
      final orderNumber = log['order_number']?.toString().toLowerCase() ?? '';
      final patientName = '${log['first_name'] ?? ''} ${log['last_name'] ?? ''}'.toLowerCase();
      final method = log['disposal_method']?.toString().toLowerCase() ?? '';
      
      return slideId.contains(searchTerm) ||
          blockId.contains(searchTerm) ||
          orderNumber.contains(searchTerm) ||
          patientName.contains(searchTerm) ||
          method.contains(searchTerm);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Archiving & Disposal'),
        backgroundColor: Colors.blue.shade900,
        foregroundColor: Colors.white,
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.white,
          tabs: const [
            Tab(icon: Icon(Icons.archive), text: 'Archiving'),
            Tab(icon: Icon(Icons.delete_forever), text: 'Disposal'),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.home),
            onPressed: () => context.go('/'),
            tooltip: 'Dashboard',
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              if (_tabController.index == 0) {
                _loadArchivedItems();
              } else {
                _loadDisposalLogs();
              }
            },
            tooltip: 'Refresh',
          ),
        ],
      ),
      drawer: const AppDrawer(),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildArchivingTab(),
          _buildDisposalTab(),
        ],
      ),
    );
  }

  Widget _buildArchivingTab() {
    return Row(
      children: [
        // Left Panel - Archive Form
        Expanded(
          flex: 2,
          child: _ArchiveFormPanel(
            slideIdController: _archiveSlideIdController,
            blockIdController: _archiveBlockIdController,
            boxNumberController: _boxNumberController,
            cabinetNumberController: _cabinetNumberController,
            roomNumberController: _roomNumberController,
            shelfNumberController: _shelfNumberController,
            onArchive: _archiveItem,
          ),
        ),
        const SizedBox(width: 1),
        // Right Panel - Archived Items List
        Expanded(
          flex: 3,
          child: _ArchivedItemsPanel(
            searchController: _searchController,
            items: _filteredArchivedItems,
            isLoading: _isLoading,
            onRefresh: _loadArchivedItems,
          ),
        ),
      ],
    );
  }

  Widget _buildDisposalTab() {
    return Row(
      children: [
        // Left Panel - Disposal Form
        Expanded(
          flex: 2,
          child: _DisposalFormPanel(
            slideIdController: _disposalSlideIdController,
            blockIdController: _disposalBlockIdController,
            reasonController: _disposalReasonController,
            retentionPeriodController: _retentionPeriodController,
            disposalMethod: _disposalMethod,
            disposalDate: _disposalDate,
            onMethodChanged: (value) => setState(() => _disposalMethod = value),
            onDateSelected: (date) => setState(() => _disposalDate = date),
            onDispose: _disposeItem,
          ),
        ),
        const SizedBox(width: 1),
        // Right Panel - Disposal Logs
        Expanded(
          flex: 3,
          child: _DisposalLogsPanel(
            searchController: _searchController,
            logs: _filteredDisposalLogs,
            onRefresh: _loadDisposalLogs,
          ),
        ),
      ],
    );
  }
}

class _ArchiveFormPanel extends StatelessWidget {
  final TextEditingController slideIdController;
  final TextEditingController blockIdController;
  final TextEditingController boxNumberController;
  final TextEditingController cabinetNumberController;
  final TextEditingController roomNumberController;
  final TextEditingController shelfNumberController;
  final VoidCallback onArchive;

  const _ArchiveFormPanel({
    required this.slideIdController,
    required this.blockIdController,
    required this.boxNumberController,
    required this.cabinetNumberController,
    required this.roomNumberController,
    required this.shelfNumberController,
    required this.onArchive,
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
                    color: Colors.blueGrey.shade50,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.archive, color: Colors.blueGrey.shade700, size: 28),
                ),
                const SizedBox(width: 12),
                const Text(
                  'Archive Item',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1a202c),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),
            const Text(
              'Item Identification',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1a202c),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: slideIdController,
              decoration: InputDecoration(
                labelText: 'Slide ID (Optional)',
                hintText: 'Scan or enter Slide ID',
                prefixIcon: const Icon(Icons.slideshow),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.qr_code_scanner),
                  onPressed: () {
                    // TODO: Integrate barcode scanner
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Barcode scanner coming soon!')),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: blockIdController,
              decoration: InputDecoration(
                labelText: 'Block ID (Optional)',
                hintText: 'Scan or enter Block ID',
                prefixIcon: const Icon(Icons.crop),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.qr_code_scanner),
                  onPressed: () {
                    // TODO: Integrate barcode scanner
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Barcode scanner coming soon!')),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Enter at least one: Slide ID or Block ID',
              style: TextStyle(
                fontSize: 11,
                color: Colors.grey.shade600,
                fontStyle: FontStyle.italic,
              ),
            ),
            const SizedBox(height: 32),
            const Text(
              'Archive Location',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1a202c),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Enter at least one location identifier',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: boxNumberController,
              decoration: InputDecoration(
                labelText: 'Box Number',
                hintText: 'e.g., BOX-001',
                prefixIcon: const Icon(Icons.inventory_2),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: cabinetNumberController,
              decoration: InputDecoration(
                labelText: 'Cabinet Number',
                hintText: 'e.g., CAB-05',
                prefixIcon: const Icon(Icons.storage),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: roomNumberController,
              decoration: InputDecoration(
                labelText: 'Room Number',
                hintText: 'e.g., ROOM-201',
                prefixIcon: const Icon(Icons.room),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: shelfNumberController,
              decoration: InputDecoration(
                labelText: 'Shelf Number',
                hintText: 'e.g., SHELF-03',
                prefixIcon: const Icon(Icons.shelves),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: onArchive,
                icon: const Icon(Icons.archive, color: Colors.white),
                label: const Text(
                  'Archive Item',
                  style: TextStyle(fontSize: 16, color: Colors.white),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blueGrey.shade700,
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 5,
                ),
              ),
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blueGrey.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.blueGrey.shade200),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, color: Colors.blueGrey.shade700),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Archiving',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.blueGrey.shade900,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Archive slides and blocks with location details for future retrieval. Order status will be updated to "archived".',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.blueGrey.shade900,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ArchivedItemsPanel extends StatelessWidget {
  final TextEditingController searchController;
  final List<Map<String, dynamic>> items;
  final bool isLoading;
  final VoidCallback onRefresh;

  const _ArchivedItemsPanel({
    required this.searchController,
    required this.items,
    required this.isLoading,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFF5F7FA),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: searchController,
              decoration: InputDecoration(
                hintText: 'Search by Slide ID, Block ID, Order #, Patient, or Location...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () => searchController.clear(),
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              onChanged: (_) {
                // Trigger rebuild
              },
            ),
          ),
          Expanded(
            child: isLoading
                ? const Center(child: CircularProgressIndicator())
                : items.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.archive_outlined, size: 64, color: Colors.grey.shade300),
                            const SizedBox(height: 16),
                            const Text(
                              'No archived items found',
                              style: TextStyle(fontSize: 16, color: Colors.grey),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(8),
                        itemCount: items.length,
                        itemBuilder: (context, index) {
                          final item = items[index];
                          return _ArchivedItemCard(item: item);
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

class _ArchivedItemCard extends StatelessWidget {
  final Map<String, dynamic> item;

  const _ArchivedItemCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final slideId = item['slide_id']?.toString() ?? 'N/A';
    final blockId = item['block_id']?.toString() ?? 'N/A';
    final orderNumber = item['order_number']?.toString() ?? 'N/A';
    final patientName = '${item['first_name'] ?? ''} ${item['last_name'] ?? ''}'.trim();
    final boxNumber = item['box_number']?.toString();
    final cabinetNumber = item['cabinet_number']?.toString();
    final roomNumber = item['room_number']?.toString();
    final shelfNumber = item['shelf_number']?.toString();
    final archivedDate = item['archived_date']?.toString();
    final archivedBy = item['archived_by_name']?.toString() ?? 'Unknown';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.shade100,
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
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.blueGrey.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.archive, color: Colors.blueGrey.shade700, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      orderNumber,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      patientName,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (slideId != 'N/A')
                _InfoChip(icon: Icons.slideshow, label: 'Slide', value: slideId),
              if (blockId != 'N/A') ...[
                const SizedBox(width: 8),
                _InfoChip(icon: Icons.crop, label: 'Block', value: blockId),
              ],
            ],
          ),
          const SizedBox(height: 12),
          if (boxNumber != null || cabinetNumber != null || roomNumber != null || shelfNumber != null) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (boxNumber != null)
                  _LocationChip(icon: Icons.inventory_2, label: 'Box', value: boxNumber),
                if (cabinetNumber != null)
                  _LocationChip(icon: Icons.storage, label: 'Cabinet', value: cabinetNumber),
                if (roomNumber != null)
                  _LocationChip(icon: Icons.room, label: 'Room', value: roomNumber),
                if (shelfNumber != null)
                  _LocationChip(icon: Icons.shelves, label: 'Shelf', value: shelfNumber),
              ],
            ),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              Icon(Icons.person, size: 14, color: Colors.grey.shade600),
              const SizedBox(width: 4),
              Text(
                'Archived by: $archivedBy',
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.grey.shade600,
                ),
              ),
              if (archivedDate != null) ...[
                const SizedBox(width: 16),
                Icon(Icons.calendar_today, size: 14, color: Colors.grey.shade600),
                const SizedBox(width: 4),
                Text(
                  _formatDate(archivedDate),
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  String _formatDate(String dateString) {
    try {
      final date = DateTime.parse(dateString);
      return '${date.day}/${date.month}/${date.year}';
    } catch (e) {
      return dateString;
    }
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoChip({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue.shade200),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.blue.shade700),
          const SizedBox(width: 4),
          Text(
            '$label: $value',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.blue.shade900,
            ),
          ),
        ],
      ),
    );
  }
}

class _LocationChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _LocationChip({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green.shade200),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.green.shade700),
          const SizedBox(width: 4),
          Text(
            '$label: $value',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.green.shade900,
            ),
          ),
        ],
      ),
    );
  }
}

class _DisposalFormPanel extends StatelessWidget {
  final TextEditingController slideIdController;
  final TextEditingController blockIdController;
  final TextEditingController reasonController;
  final TextEditingController retentionPeriodController;
  final String disposalMethod;
  final DateTime? disposalDate;
  final Function(String) onMethodChanged;
  final Function(DateTime) onDateSelected;
  final VoidCallback onDispose;

  const _DisposalFormPanel({
    required this.slideIdController,
    required this.blockIdController,
    required this.reasonController,
    required this.retentionPeriodController,
    required this.disposalMethod,
    required this.disposalDate,
    required this.onMethodChanged,
    required this.onDateSelected,
    required this.onDispose,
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
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.delete_forever, color: Colors.red.shade700, size: 28),
                ),
                const SizedBox(width: 12),
                const Text(
                  'Log Disposal',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1a202c),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),
            const Text(
              'Item Identification',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1a202c),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: slideIdController,
              decoration: InputDecoration(
                labelText: 'Slide ID (Optional)',
                hintText: 'Scan or enter Slide ID',
                prefixIcon: const Icon(Icons.slideshow),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.qr_code_scanner),
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Barcode scanner coming soon!')),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: blockIdController,
              decoration: InputDecoration(
                labelText: 'Block ID (Optional)',
                hintText: 'Scan or enter Block ID',
                prefixIcon: const Icon(Icons.crop),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.qr_code_scanner),
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Barcode scanner coming soon!')),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Enter at least one: Slide ID or Block ID',
              style: TextStyle(
                fontSize: 11,
                color: Colors.grey.shade600,
                fontStyle: FontStyle.italic,
              ),
            ),
            const SizedBox(height: 32),
            const Text(
              'Disposal Details',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1a202c),
              ),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: disposalMethod,
              decoration: InputDecoration(
                labelText: 'Disposal Method *',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                prefixIcon: const Icon(Icons.delete),
              ),
              items: const [
                DropdownMenuItem(value: 'incineration', child: Text('Incineration')),
                DropdownMenuItem(value: 'autoclave', child: Text('Autoclave')),
                DropdownMenuItem(value: 'chemical', child: Text('Chemical')),
                DropdownMenuItem(value: 'other', child: Text('Other')),
              ],
              onChanged: (value) => onMethodChanged(value!),
            ),
            const SizedBox(height: 16),
            InkWell(
              onTap: () async {
                final date = await showDatePicker(
                  context: context,
                  initialDate: disposalDate ?? DateTime.now(),
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now(),
                );
                if (date != null) {
                  final time = await showTimePicker(
                    context: context,
                    initialTime: TimeOfDay.now(),
                  );
                  if (time != null) {
                    onDateSelected(DateTime(
                      date.year,
                      date.month,
                      date.day,
                      time.hour,
                      time.minute,
                    ));
                  }
                }
              },
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Disposal Date *',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  prefixIcon: const Icon(Icons.calendar_today),
                ),
                child: Text(
                  disposalDate != null
                      ? '${disposalDate!.day}/${disposalDate!.month}/${disposalDate!.year} ${disposalDate!.hour}:${disposalDate!.minute.toString().padLeft(2, '0')}'
                      : 'Select date and time',
                  style: TextStyle(
                    color: disposalDate != null ? Colors.black87 : Colors.grey.shade600,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: reasonController,
              decoration: InputDecoration(
                labelText: 'Disposal Reason (Optional)',
                hintText: 'Enter reason for disposal',
                prefixIcon: const Icon(Icons.note),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              maxLines: 3,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: retentionPeriodController,
              keyboardType: const TextInputType.numberWithOptions(),
              decoration: InputDecoration(
                labelText: 'Retention Period (Years) (Optional)',
                hintText: 'e.g., 10',
                prefixIcon: const Icon(Icons.schedule),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: onDispose,
                icon: const Icon(Icons.delete_forever, color: Colors.white),
                label: const Text(
                  'Log Disposal',
                  style: TextStyle(fontSize: 16, color: Colors.white),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red.shade700,
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 5,
                ),
              ),
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red.shade200),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.warning, color: Colors.red.shade700),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Disposal',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.red.shade900,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Log disposal of slides and blocks. This action updates order status to "disposed" and creates an immutable audit trail.',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.red.shade900,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DisposalLogsPanel extends StatelessWidget {
  final TextEditingController searchController;
  final List<Map<String, dynamic>> logs;
  final VoidCallback onRefresh;

  const _DisposalLogsPanel({
    required this.searchController,
    required this.logs,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFF5F7FA),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: searchController,
              decoration: InputDecoration(
                hintText: 'Search by Slide ID, Block ID, Order #, Patient, or Method...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () => searchController.clear(),
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              onChanged: (_) {
                // Trigger rebuild
              },
            ),
          ),
          Expanded(
            child: logs.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.delete_outline, size: 64, color: Colors.grey.shade300),
                        const SizedBox(height: 16),
                        const Text(
                          'No disposal logs found',
                          style: TextStyle(fontSize: 16, color: Colors.grey),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(8),
                    itemCount: logs.length,
                    itemBuilder: (context, index) {
                      final log = logs[index];
                      return _DisposalLogCard(log: log);
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _DisposalLogCard extends StatelessWidget {
  final Map<String, dynamic> log;

  const _DisposalLogCard({required this.log});

  @override
  Widget build(BuildContext context) {
    final slideId = log['slide_id']?.toString() ?? 'N/A';
    final blockId = log['block_id']?.toString() ?? 'N/A';
    final orderNumber = log['order_number']?.toString() ?? 'N/A';
    final patientName = '${log['first_name'] ?? ''} ${log['last_name'] ?? ''}'.trim();
    final method = log['disposal_method']?.toString() ?? 'unknown';
    final reason = log['disposal_reason']?.toString();
    final retentionPeriod = log['retention_period_years'];
    final disposalDate = log['disposal_date']?.toString();
    final officerName = log['disposal_officer_name']?.toString() ?? 'Unknown';

    MaterialColor methodColor = Colors.grey;
    switch (method) {
      case 'incineration':
        methodColor = Colors.orange;
        break;
      case 'autoclave':
        methodColor = Colors.blue;
        break;
      case 'chemical':
        methodColor = Colors.purple;
        break;
      case 'other':
        methodColor = Colors.grey;
        break;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.shade100,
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
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.delete_forever, color: Colors.red.shade700, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      orderNumber,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      patientName,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: methodColor.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: methodColor),
                ),
                child: Text(
                  method.toUpperCase(),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: methodColor.shade900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (slideId != 'N/A')
                _InfoChip(icon: Icons.slideshow, label: 'Slide', value: slideId),
              if (blockId != 'N/A') ...[
                const SizedBox(width: 8),
                _InfoChip(icon: Icons.crop, label: 'Block', value: blockId),
              ],
            ],
          ),
          if (reason != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.note, size: 16, color: Colors.grey.shade600),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      reason,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(Icons.person, size: 14, color: Colors.grey.shade600),
              const SizedBox(width: 4),
              Text(
                'Officer: $officerName',
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.grey.shade600,
                ),
              ),
              if (disposalDate != null) ...[
                const SizedBox(width: 16),
                Icon(Icons.calendar_today, size: 14, color: Colors.grey.shade600),
                const SizedBox(width: 4),
                Text(
                  _formatDate(disposalDate!),
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
              if (retentionPeriod != null) ...[
                const SizedBox(width: 16),
                Icon(Icons.schedule, size: 14, color: Colors.grey.shade600),
                const SizedBox(width: 4),
                Text(
                  'Retention: ${retentionPeriod} years',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ],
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
