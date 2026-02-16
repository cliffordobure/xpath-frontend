import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../widgets/app_drawer.dart';
import '../providers/database_provider.dart';
import '../providers/auth_provider.dart';
import 'digital_pathology/wsi_scanning_wizard.dart';
import 'digital_pathology/wsi_viewer_screen.dart';

class DigitalPathologyScreen extends StatefulWidget {
  const DigitalPathologyScreen({super.key});

  @override
  State<DigitalPathologyScreen> createState() => _DigitalPathologyScreenState();
}

class _DigitalPathologyScreenState extends State<DigitalPathologyScreen> {
  final TextEditingController _slideBarcodeController = TextEditingController();
  final TextEditingController _wsiPathController = TextEditingController();
  final TextEditingController _scannerIdController = TextEditingController();
  final TextEditingController _focusScoreController = TextEditingController();
  final TextEditingController _qcFlagsController = TextEditingController();
  String _magnification = '40';
  Map<String, dynamic>? _selectedSlide;
  bool _isProcessing = false;
  List<Map<String, dynamic>> _recentWSIs = [];

  @override
  void initState() {
    super.initState();
    _loadRecentWSIs();
  }

  @override
  void dispose() {
    _slideBarcodeController.dispose();
    _wsiPathController.dispose();
    _scannerIdController.dispose();
    _focusScoreController.dispose();
    _qcFlagsController.dispose();
    super.dispose();
  }

  Future<void> _loadRecentWSIs() async {
    final dbProvider = context.read<DatabaseProvider>();
    final wsis = await dbProvider.db.rawQuery(
      '''SELECT w.*, s.slide_id, b.block_id, a.accession_id
         FROM wsis w
         JOIN slides s ON w.slide_id = s.id
         JOIN blocks b ON s.block_id = b.id
         JOIN specimen_parts sp ON b.specimen_part_id = sp.id
         JOIN accessions a ON sp.accession_id = a.id
         ORDER BY w.scan_date DESC
         LIMIT 20''',
    );
    setState(() => _recentWSIs = wsis);
  }

  Future<void> _searchSlide() async {
    if (_slideBarcodeController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter or scan slide ID')),
      );
      return;
    }

    try {
      final dbProvider = context.read<DatabaseProvider>();
      final slides = await dbProvider.db.rawQuery(
        '''SELECT s.*, b.block_id, a.id as accession_table_id, a.accession_id, o.id as order_id, o.order_number, p.first_name, p.last_name
           FROM slides s
           JOIN blocks b ON s.block_id = b.id
           JOIN specimen_parts sp ON b.specimen_part_id = sp.id
           JOIN accessions a ON sp.accession_id = a.id
           JOIN orders o ON a.order_id = o.id
           JOIN patients p ON o.patient_id = p.id
           WHERE s.slide_id = ?''',
        [_slideBarcodeController.text.trim()],
      );

      if (slides.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Slide not found'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      setState(() => _selectedSlide = slides.first);
      
      // Open WSI Scanning Wizard
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => WSIScanningWizard(slide: slides.first),
      ).then((_) {
        // Reload recent WSIs after wizard closes
        _loadRecentWSIs();
        setState(() {
          _selectedSlide = null;
          _slideBarcodeController.clear();
        });
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  Future<void> _linkWSI() async {
    if (_selectedSlide == null || _wsiPathController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select slide and enter WSI path')),
      );
      return;
    }

    setState(() => _isProcessing = true);

    try {
      final user = context.read<AuthProvider>().user!;
      final dbProvider = context.read<DatabaseProvider>();

      // Create WSI record
      await dbProvider.db.insert('wsis', {
        'slide_id': _selectedSlide!['id'],
        'wsi_path': _wsiPathController.text,
        'scanner_id': _scannerIdController.text.isEmpty ? null : _scannerIdController.text,
        'magnification': int.tryParse(_magnification),
        'focus_score': _focusScoreController.text.isEmpty
            ? null
            : double.tryParse(_focusScoreController.text),
        'qc_flags': _qcFlagsController.text.isEmpty ? null : _qcFlagsController.text,
        'scan_date': DateTime.now().toIso8601String(),
        'scanned_by': user.id,
        'created_by': user.id,
      });

      // Update order status - use order_id directly from the slide query result
      final orderId = _selectedSlide!['order_id'];
      if (orderId != null) {
        final userIdValue = user.id;
        // Safely convert user ID to int
        int userId;
        if (userIdValue is int) {
          userId = userIdValue;
        } else if (userIdValue is String) {
          userId = int.tryParse(userIdValue) ?? 1;
        } else {
          userId = int.tryParse(userIdValue.toString()) ?? 1;
        }
        
        // Safely convert order ID to int
        int orderIdInt;
        if (orderId is int) {
          orderIdInt = orderId;
        } else if (orderId is String) {
          orderIdInt = int.tryParse(orderId) ?? 0;
        } else {
          orderIdInt = int.tryParse(orderId.toString()) ?? 0;
        }
        
        if (orderIdInt != 0) {
          await dbProvider.updateOrderStatus(
            orderIdInt,
            'scanned',
            userId,
          );
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('WSI linked successfully'),
            backgroundColor: Colors.green,
          ),
        );

        setState(() {
          _selectedSlide = null;
          _slideBarcodeController.clear();
          _wsiPathController.clear();
          _scannerIdController.clear();
          _focusScoreController.clear();
          _qcFlagsController.clear();
          _magnification = '40';
        });

        _loadRecentWSIs();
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
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Digital Pathology'),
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
            icon: const Icon(Icons.camera_alt),
            onPressed: () => _showScanningHelp(context),
            tooltip: 'WSI Scanning Guide',
          ),
          IconButton(
            icon: const Icon(Icons.image_search),
            onPressed: () => _showWSIViewer(context),
            tooltip: 'WSI Viewer',
          ),
        ],
      ),
      drawer: const AppDrawer(),
      body: Row(
        children: [
          // Left Panel - WSI Linking
          Expanded(
            flex: 2,
            child: _WSILinkingPanel(
              slideBarcodeController: _slideBarcodeController,
              wsiPathController: _wsiPathController,
              scannerIdController: _scannerIdController,
              focusScoreController: _focusScoreController,
              qcFlagsController: _qcFlagsController,
              magnification: _magnification,
              selectedSlide: _selectedSlide,
              isProcessing: _isProcessing,
              onSearch: _searchSlide,
              onMagnificationChanged: (value) => setState(() => _magnification = value),
              onLinkWSI: _linkWSI,
            ),
          ),
          const SizedBox(width: 1),
          // Right Panel - Scanned Slides & Recent WSIs
          Expanded(
            flex: 3,
            child: _SlidesAndWSIPanel(
              recentWSIs: _recentWSIs,
              onRefresh: _loadRecentWSIs,
            ),
          ),
        ],
      ),
    );
  }

  void _showWSIViewer(BuildContext context) {
    // Show dialog to select WSI or enter path
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Open WSI Viewer'),
        content: SizedBox(
          width: 500,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Enter WSI file path or URL:'),
              const SizedBox(height: 16),
              TextField(
                decoration: const InputDecoration(
                  hintText: 'e.g., /path/to/file.svs or https://server.com/wsi.svs',
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (path) {
                  if (path.isNotEmpty) {
                    Navigator.pop(context);
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => WSIViewerScreen(
                          wsiPath: path,
                        ),
                      ),
                    );
                  }
                },
              ),
              const SizedBox(height: 16),
              if (_recentWSIs.isNotEmpty) ...[
                const Divider(),
                const Text('Or select from recent:'),
                const SizedBox(height: 8),
                SizedBox(
                  height: 200,
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: _recentWSIs.length > 5 ? 5 : _recentWSIs.length,
                    itemBuilder: (context, index) {
                      final wsi = _recentWSIs[index];
                      final path = wsi['wsi_path']?.toString() ?? wsi['wsi_url']?.toString() ?? '';
                      return ListTile(
                        leading: const Icon(Icons.image),
                        title: Text(wsi['slide_id']?.toString() ?? 'Unknown'),
                        subtitle: Text(path.length > 50 ? '${path.substring(0, 50)}...' : path),
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (context) => WSIViewerScreen(
                                wsiPath: path,
                                slideId: wsi['slide_id']?.toString(),
                                wsiMetadata: wsi,
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }

  void _showScanningHelp(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.help_outline, color: Colors.teal.shade700),
            const SizedBox(width: 12),
            const Text('WSI Scanning Guide'),
          ],
        ),
        content: SingleChildScrollView(
          child: SizedBox(
            width: 600,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _HelpSection(
                  title: 'Step 1: Verify Slide',
                  content: 'Scan or enter the slide barcode. The system will verify the slide exists and is ready for scanning (QC status must be "passed").',
                ),
                _HelpSection(
                  title: 'Step 2: Scanner Setup',
                  content: 'Configure scanner settings:\n• Scanner ID: Enter the scanner identifier\n• Magnification: Select 10x, 20x, 40x, or 60x\n• Scan Mode: Choose Fast, Standard, or High Quality',
                ),
                _HelpSection(
                  title: 'Step 3: Scanning',
                  content: 'Click "Start Scanning" to begin. The system will simulate the scanning process:\n• Loading slide\n• Calibrating focus\n• Capturing image tiles\n• Stitching tiles\n• Generating WSI file',
                ),
                _HelpSection(
                  title: 'Step 4: Quality Control',
                  content: 'Review the scanned image:\n• Enter focus score (0.00-1.00)\n• Select QC status (Passed/Failed)\n• Flag any issues (focus, folds, artifacts, etc.)\n• Add QC notes if needed',
                ),
                _HelpSection(
                  title: 'Step 5: Review & Save',
                  content: 'Review all information before saving:\n• Verify slide information\n• Check scan settings\n• Confirm QC status\n• Click "Save WSI" to complete',
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.blue.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline, color: Colors.blue.shade700),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Note: WSI files are stored externally. Only metadata (path, settings, QC) is saved in the database.',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.blue.shade900,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

class _HelpSection extends StatelessWidget {
  final String title;
  final String content;

  const _HelpSection({
    required this.title,
    required this.content,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            content,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade700,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _WSILinkingPanel extends StatelessWidget {
  final TextEditingController slideBarcodeController;
  final TextEditingController wsiPathController;
  final TextEditingController scannerIdController;
  final TextEditingController focusScoreController;
  final TextEditingController qcFlagsController;
  final String magnification;
  final Map<String, dynamic>? selectedSlide;
  final bool isProcessing;
  final VoidCallback onSearch;
  final Function(String) onMagnificationChanged;
  final VoidCallback onLinkWSI;

  const _WSILinkingPanel({
    required this.slideBarcodeController,
    required this.wsiPathController,
    required this.scannerIdController,
    required this.focusScoreController,
    required this.qcFlagsController,
    required this.magnification,
    required this.selectedSlide,
    required this.isProcessing,
    required this.onSearch,
    required this.onMagnificationChanged,
    required this.onLinkWSI,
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
            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.teal.shade50,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.image, color: Colors.teal.shade700, size: 28),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Whole Slide Imaging (WSI)',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1a202c),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            
            // Quick Start Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.teal.shade50, Colors.teal.shade100],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.teal.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.auto_awesome, color: Colors.teal.shade700, size: 24),
                      const SizedBox(width: 12),
                      const Text(
                        'Step-by-Step WSI Scanning',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Use our guided wizard to scan slides with quality control checks at every step.',
                    style: TextStyle(fontSize: 14),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: onSearch,
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('Start WSI Scanning Wizard'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.teal.shade700,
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
            ),
            const SizedBox(height: 32),

            // Slide Barcode Input
            _FormField(
              label: 'Scan Slide ID / Barcode *',
              child: TextField(
                controller: slideBarcodeController,
                decoration: InputDecoration(
                  hintText: 'Scan or enter slide ID',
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
                autofocus: true,
              ),
            ),

            // Slide Info Card
            if (selectedSlide != null) ...[
              const SizedBox(height: 24),
              _SlideInfoCard(slide: selectedSlide!),
            ],

            const SizedBox(height: 24),

            // WSI Path
            _FormField(
              label: 'WSI Path / URL *',
              child: TextField(
                controller: wsiPathController,
                decoration: InputDecoration(
                  hintText: 'Path to WSI file or URL',
                  prefixIcon: const Icon(Icons.folder),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Note: File stays external. Only metadata is stored in database.',
              style: TextStyle(
                fontSize: 11,
                color: Colors.grey.shade600,
                fontStyle: FontStyle.italic,
              ),
            ),

            const SizedBox(height: 24),

            // Scanner Metadata
            const Text(
              'Scanner Metadata',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1a202c),
              ),
            ),
            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: _FormField(
                    label: 'Magnification',
                    child: DropdownButtonFormField<String>(
                      value: magnification,
                      decoration: InputDecoration(
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      ),
                      items: const [
                        DropdownMenuItem(value: '10', child: Text('10x')),
                        DropdownMenuItem(value: '20', child: Text('20x')),
                        DropdownMenuItem(value: '40', child: Text('40x')),
                        DropdownMenuItem(value: '60', child: Text('60x')),
                      ],
                      onChanged: (value) => onMagnificationChanged(value!),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _FormField(
                    label: 'Scanner ID',
                    child: TextField(
                      controller: scannerIdController,
                      decoration: InputDecoration(
                        hintText: 'Scanner identifier',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),

            Row(
              children: [
                Expanded(
                  child: _FormField(
                    label: 'Focus Score',
                    child: TextField(
                      controller: focusScoreController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        hintText: '0.00 - 1.00',
                        prefixIcon: const Icon(Icons.center_focus_strong),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),

            // QC Flags
            _FormField(
              label: 'QC Flags',
              child: TextField(
                controller: qcFlagsController,
                decoration: InputDecoration(
                  hintText: 'e.g., focus_issues, tissue_folds, artifacts',
                  prefixIcon: const Icon(Icons.flag),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  contentPadding: const EdgeInsets.all(16),
                ),
                maxLines: 2,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'AI results: focus issues, tissue folds, Ki67 quantification (coming soon)',
              style: TextStyle(
                fontSize: 11,
                color: Colors.grey.shade600,
                fontStyle: FontStyle.italic,
              ),
            ),

            const SizedBox(height: 32),

            // Link Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: isProcessing || selectedSlide == null || wsiPathController.text.isEmpty
                    ? null
                    : onLinkWSI,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal.shade700,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  elevation: 2,
                ),
                child: isProcessing
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.link),
                          SizedBox(width: 8),
                          Text(
                            'Link WSI',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
              ),
            ),

            const SizedBox(height: 24),

            // Info Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.teal.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.teal.shade200),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, color: Colors.teal.shade700),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Digital Pathology',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.teal.shade900,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'WSI files remain external. Only metadata (path, magnification, QC flags) is stored. AI analysis results can be linked here.',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.teal.shade900,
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

class _SlideInfoCard extends StatelessWidget {
  final Map<String, dynamic> slide;

  const _SlideInfoCard({required this.slide});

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
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.teal.shade50,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.slideshow, color: Colors.teal.shade700, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      slide['slide_id']?.toString() ?? 'N/A',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1a202c),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${slide['first_name'] ?? ''} ${slide['last_name'] ?? ''}'.trim(),
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Divider(color: Colors.grey.shade200),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _InfoRow(
                  icon: Icons.description_outlined,
                  label: 'Accession',
                  value: slide['accession_id']?.toString() ?? 'N/A',
                ),
              ),
              Expanded(
                child: _InfoRow(
                  icon: Icons.crop_outlined,
                  label: 'Block',
                  value: slide['block_id']?.toString() ?? 'N/A',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _InfoRow(
                  icon: Icons.palette_outlined,
                  label: 'Staining',
                  value: slide['staining_type']?.toString() ?? 'N/A',
                ),
              ),
              Expanded(
                child: _InfoRow(
                  icon: Icons.check_circle_outline,
                  label: 'QC Status',
                  value: (slide['qc_status']?.toString() ?? 'pending').toUpperCase(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoRow({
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

class _SlidesAndWSIPanel extends StatelessWidget {
  final List<Map<String, dynamic>> recentWSIs;
  final VoidCallback onRefresh;

  const _SlidesAndWSIPanel({
    required this.recentWSIs,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFF5F7FA),
      child: Column(
        children: [
          // Scanned Slides Section
          Expanded(
            flex: 1,
            child: _ScannedSlidesSection(),
          ),
          const SizedBox(height: 1),
          // Recent WSIs Section
          Expanded(
            flex: 1,
            child: _RecentWSIsSection(
              wsis: recentWSIs,
              onRefresh: onRefresh,
            ),
          ),
        ],
      ),
    );
  }
}

class _ScannedSlidesSection extends StatelessWidget {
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
              color: Colors.teal.shade50,
              border: Border(
                bottom: BorderSide(color: Colors.grey.shade200),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.slideshow, color: Colors.teal.shade700),
                const SizedBox(width: 12),
                const Text(
                  'Ready for Scanning',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1a202c),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: context.read<DatabaseProvider>().db.rawQuery(
                '''SELECT s.*, b.block_id, a.accession_id, o.order_number, p.first_name, p.last_name
                   FROM slides s
                   JOIN blocks b ON s.block_id = b.id
                   JOIN specimen_parts sp ON b.specimen_part_id = sp.id
                   JOIN accessions a ON sp.accession_id = a.id
                   JOIN orders o ON a.order_id = o.id
                   JOIN patients p ON o.patient_id = p.id
                   WHERE s.qc_status = 'passed'
                   AND NOT EXISTS (
                     SELECT 1 FROM wsis w WHERE w.slide_id = s.id
                   )
                   ORDER BY s.staining_date DESC
                   LIMIT 50''',
              ),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  return Center(child: Text('Error: ${snapshot.error}'));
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
                          'No slides ready for scanning',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(8),
                  itemCount: slides.length,
                  itemBuilder: (context, index) {
                    final slide = slides[index];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.teal.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.teal.shade200),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.slideshow, color: Colors.teal.shade700, size: 20),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  slide['slide_id']?.toString() ?? 'N/A',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${slide['first_name'] ?? ''} ${slide['last_name'] ?? ''}'.trim(),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.arrow_forward, color: Colors.teal.shade700, size: 20),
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

class _RecentWSIsSection extends StatelessWidget {
  final List<Map<String, dynamic>> wsis;
  final VoidCallback onRefresh;

  const _RecentWSIsSection({
    required this.wsis,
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
              color: Colors.blue.shade50,
              border: Border(
                bottom: BorderSide(color: Colors.grey.shade200),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.image, color: Colors.blue.shade700),
                    const SizedBox(width: 12),
                    const Text(
                      'Recent WSIs',
                      style: TextStyle(
                        fontSize: 16,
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
            child: wsis.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.image_outlined, size: 48, color: Colors.grey.shade300),
                        const SizedBox(height: 12),
                        Text(
                          'No WSIs linked yet',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(8),
                    itemCount: wsis.length,
                    itemBuilder: (context, index) {
                      final wsi = wsis[index];
                      return _WSIItem(wsi: wsi);
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _WSIItem extends StatelessWidget {
  final Map<String, dynamic> wsi;

  const _WSIItem({required this.wsi});

  @override
  Widget build(BuildContext context) {
    final magnification = wsi['magnification']?.toString() ?? 'N/A';
    final focusScore = wsi['focus_score']?.toString();
    final qcFlags = wsi['qc_flags']?.toString();
    final scanDate = wsi['scan_date']?.toString();

    return InkWell(
      onTap: () {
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
      borderRadius: BorderRadius.circular(8),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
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
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.image, color: Colors.blue.shade700, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      wsi['slide_id']?.toString() ?? 'N/A',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      wsi['accession_id']?.toString() ?? 'N/A',
                      style: TextStyle(
                        fontSize: 12,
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
              _WSIMetadataItem(
                icon: Icons.zoom_in,
                label: 'Mag',
                value: '${magnification}x',
              ),
              const SizedBox(width: 16),
              if (focusScore != null)
                _WSIMetadataItem(
                  icon: Icons.center_focus_strong,
                  label: 'Focus',
                  value: focusScore,
                ),
              if (qcFlags != null) ...[
                const SizedBox(width: 16),
                _WSIMetadataItem(
                  icon: Icons.flag,
                  label: 'QC',
                  value: qcFlags.length > 20 ? '${qcFlags.substring(0, 20)}...' : qcFlags,
                ),
              ],
            ],
          ),
          if (scanDate != null) ...[
            const SizedBox(height: 8),
            Text(
              _formatDate(scanDate),
              style: TextStyle(
                fontSize: 11,
                color: Colors.grey.shade500,
              ),
            ),
          ],
        ],
      ),
      ),
    );
  }

  String _formatDate(String dateString) {
    try {
      final date = DateTime.parse(dateString);
      final now = DateTime.now();
      final difference = now.difference(date);

      if (difference.inMinutes < 1) {
        return 'Just now';
      } else if (difference.inMinutes < 60) {
        return '${difference.inMinutes}m ago';
      } else if (difference.inHours < 24) {
        return '${difference.inHours}h ago';
      } else {
        return '${difference.inDays}d ago';
      }
    } catch (e) {
      return dateString;
    }
  }
}

class _WSIMetadataItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _WSIMetadataItem({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 14, color: Colors.grey.shade600),
        const SizedBox(width: 4),
        Text(
          '$label: ',
          style: TextStyle(
            fontSize: 11,
            color: Colors.grey.shade600,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: Colors.grey.shade700,
          ),
        ),
      ],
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
