import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/database_provider.dart';
import '../../providers/auth_provider.dart';

/// WSI Scanning Wizard - Step-by-step workflow for scanning slides
class WSIScanningWizard extends StatefulWidget {
  final Map<String, dynamic> slide;

  const WSIScanningWizard({
    super.key,
    required this.slide,
  });

  @override
  State<WSIScanningWizard> createState() => _WSIScanningWizardState();
}

class _WSIScanningWizardState extends State<WSIScanningWizard> {
  int _currentStep = 0;
  final PageController _pageController = PageController();

  // Step 1: Slide Verification
  bool _slideVerified = false;

  // Step 2: Scanner Setup
  final TextEditingController _scannerIdController = TextEditingController();
  String _magnification = '40';
  String _scanMode = 'standard'; // standard, fast, high_quality

  // Step 3: Scanning Progress
  double _scanProgress = 0.0;
  bool _isScanning = false;
  String _scanStatus = 'Ready to scan';
  String? _generatedWSIPath;
  
  // Saving state
  bool _isSaving = false;

  // Step 4: Quality Control
  final TextEditingController _focusScoreController = TextEditingController();
  final TextEditingController _qcNotesController = TextEditingController();
  String _qcStatus = 'pending'; // pending, passed, failed
  final List<String> _qcFlags = [];

  @override
  void dispose() {
    _scannerIdController.dispose();
    _focusScoreController.dispose();
    _qcNotesController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  void _nextStep() {
    if (_currentStep < 4) {
      setState(() => _currentStep++);
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  void _previousStep() {
    if (_currentStep > 0) {
      setState(() => _currentStep--);
      _pageController.previousPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  void _verifySlide() {
    setState(() => _slideVerified = true);
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) _nextStep();
    });
  }

  Future<void> _startScanning() async {
    setState(() {
      _isScanning = true;
      _scanProgress = 0.0;
      _scanStatus = 'Initializing scanner...';
    });

    // Simulate scanning process
    await _simulateScanning();

    if (mounted) {
      setState(() {
        _isScanning = false;
        _scanStatus = 'Scan complete';
        _generatedWSIPath = _generateWSIPath();
      });
      _nextStep();
    }
  }

  Future<void> _simulateScanning() async {
    final steps = [
      'Loading slide into scanner...',
      'Calibrating focus...',
      'Scanning at ${_magnification}x magnification...',
      'Capturing image tiles...',
      'Stitching tiles...',
      'Applying compression...',
      'Generating WSI file...',
    ];

    for (int i = 0; i < steps.length; i++) {
      if (!mounted) break;
      setState(() {
        _scanStatus = steps[i];
        _scanProgress = (i + 1) / steps.length;
      });
      await Future.delayed(const Duration(milliseconds: 1500));
    }
  }

  String _generateWSIPath() {
    final slideId = widget.slide['slide_id']?.toString() ?? 'UNKNOWN';
    final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-').split('.')[0];
    return '/wsi/scans/${slideId}_$timestamp.svs';
  }

  void _toggleQCFlag(String flag) {
    setState(() {
      if (_qcFlags.contains(flag)) {
        _qcFlags.remove(flag);
      } else {
        _qcFlags.add(flag);
      }
    });
  }

  Future<void> _saveWSI() async {
    if (_qcStatus == 'pending') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please complete quality control review'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    if (_generatedWSIPath == null || _generatedWSIPath!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('WSI file path is missing. Please complete scanning step.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final user = context.read<AuthProvider>().user!;
      final dbProvider = context.read<DatabaseProvider>();

      // Convert user ID to int
      int userId;
      final userIdValue = user.id;
      if (userIdValue is int) {
        userId = userIdValue;
      } else if (userIdValue is String) {
        userId = int.tryParse(userIdValue) ?? 1;
      } else {
        userId = int.tryParse(userIdValue.toString()) ?? 1;
      }

      // Convert slide ID to int
      int slideId;
      final slideIdValue = widget.slide['id'];
      if (slideIdValue is int) {
        slideId = slideIdValue;
      } else if (slideIdValue is String) {
        slideId = int.tryParse(slideIdValue) ?? 0;
      } else {
        slideId = int.tryParse(slideIdValue.toString()) ?? 0;
      }

      if (slideId == 0) {
        throw Exception('Invalid slide ID');
      }

      // Create WSI record
      final wsiId = await dbProvider.db.insert('wsis', {
        'slide_id': slideId,
        'wsi_path': _generatedWSIPath,
        'scanner_id': _scannerIdController.text.isEmpty ? null : _scannerIdController.text,
        'magnification': int.tryParse(_magnification),
        'focus_score': _focusScoreController.text.isEmpty
            ? null
            : double.tryParse(_focusScoreController.text),
        'qc_flags': _qcFlags.isEmpty ? null : _qcFlags.join(', '),
        'scan_date': DateTime.now().toIso8601String(),
        'scanned_by': userId,
        'created_by': userId,
        'metadata': _buildMetadata(),
      });

      if (wsiId == 0) {
        throw Exception('Failed to create WSI record');
      }

      // Verify WSI was created
      final wsiCheck = await dbProvider.db.query(
        'wsis',
        where: 'id = ?',
        whereArgs: [wsiId],
      );

      if (wsiCheck.isEmpty) {
        throw Exception('WSI record was not created successfully');
      }

      // Update order status
      final orderId = widget.slide['order_id'];
      if (orderId == null) {
        throw Exception('Order ID not found in slide data');
      }

      int orderIdInt;
      if (orderId is int) {
        orderIdInt = orderId;
      } else if (orderId is String) {
        orderIdInt = int.tryParse(orderId) ?? 0;
      } else {
        orderIdInt = int.tryParse(orderId.toString()) ?? 0;
      }

      if (orderIdInt == 0) {
        throw Exception('Invalid order ID: $orderId');
      }

      // Update order status to 'scanned'
      await dbProvider.updateOrderStatus(
        orderIdInt,
        'scanned',
        userId,
      );

      // Verify order status was updated
      final orderCheck = await dbProvider.db.query(
        'orders',
        where: 'id = ?',
        whereArgs: [orderIdInt],
      );

      if (orderCheck.isNotEmpty) {
        final currentStatus = orderCheck.first['status']?.toString();
        if (currentStatus != 'scanned') {
          throw Exception('Order status was not updated. Current status: $currentStatus');
        }
      }

      // Show success message and close dialog
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('WSI saved successfully! Order status updated to "scanned". Case is now available for pathologist review.'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 3),
          ),
        );
        
        // Close the dialog and return success
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving WSI: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  String _buildMetadata() {
    return '''
{
  "scan_mode": "$_scanMode",
  "magnification": $_magnification,
  "qc_status": "$_qcStatus",
  "qc_flags": ${_qcFlags.isEmpty ? '[]' : '["${_qcFlags.join('", "')}"]'},
  "focus_score": ${_focusScoreController.text.isEmpty ? 'null' : _focusScoreController.text},
  "scan_timestamp": "${DateTime.now().toIso8601String()}"
}
    ''';
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(24),
      child: Container(
        width: 800,
        height: 700,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.teal.shade700,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(12),
                  topRight: Radius.circular(12),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.image, color: Colors.white, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'WSI Scanning Wizard',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                    Text(
                      'Slide: ${widget.slide['slide_id'] ?? 'N/A'}',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.white.withValues(alpha: 0.9),
                      ),
                    ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),

            // Progress Indicator
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Row(
                children: List.generate(5, (index) {
                  final isActive = index <= _currentStep;
                  final isCompleted = index < _currentStep;
                  return Expanded(
                    child: Row(
                      children: [
                        Expanded(
                          child: Container(
                            height: 3,
                            decoration: BoxDecoration(
                              color: isActive
                                  ? Colors.teal.shade700
                                  : Colors.grey.shade300,
                            ),
                          ),
                        ),
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isCompleted
                                ? Colors.teal.shade700
                                : isActive
                                    ? Colors.teal.shade700
                                    : Colors.grey.shade300,
                          ),
                          child: Center(
                            child: isCompleted
                                ? const Icon(Icons.check, color: Colors.white, size: 18)
                                : Text(
                                    '${index + 1}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                          ),
                        ),
                        if (index < 4)
                          Expanded(
                            child: Container(
                              height: 3,
                              decoration: BoxDecoration(
                                color: isActive
                                    ? Colors.teal.shade700
                                    : Colors.grey.shade300,
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                }),
              ),
            ),

            // Step Labels
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _StepLabel('Verify', 0),
                  _StepLabel('Setup', 1),
                  _StepLabel('Scan', 2),
                  _StepLabel('QC', 3),
                  _StepLabel('Review', 4),
                ],
              ),
            ),

            // Content
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _buildStep1Verify(),
                  _buildStep2Setup(),
                  _buildStep3Scanning(),
                  _buildStep4QC(),
                  _buildStep5Review(),
                ],
              ),
            ),

            // Navigation Buttons
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: Colors.grey.shade200)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (_currentStep > 0)
                    TextButton.icon(
                      onPressed: _previousStep,
                      icon: const Icon(Icons.arrow_back),
                      label: const Text('Previous'),
                    )
                  else
                    const SizedBox(),
                  if (_currentStep < 4)
                    ElevatedButton.icon(
                      onPressed: _canProceed() ? _nextStep : null,
                      icon: const Icon(Icons.arrow_forward),
                      label: const Text('Next'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.teal.shade700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 12,
                        ),
                      ),
                    )
                  else
                    ElevatedButton.icon(
                      onPressed: _isSaving ? null : _saveWSI,
                      icon: _isSaving
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : const Icon(Icons.save),
                      label: Text(_isSaving ? 'Saving...' : 'Save WSI'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green.shade700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 12,
                        ),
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

  bool _canProceed() {
    switch (_currentStep) {
      case 0:
        return _slideVerified;
      case 1:
        return _scannerIdController.text.isNotEmpty;
      case 2:
        return !_isScanning && _generatedWSIPath != null;
      case 3:
        return _qcStatus != 'pending';
      default:
        return true;
    }
  }

  Widget _buildStep1Verify() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.teal.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.verified_user, color: Colors.teal.shade700, size: 32),
              ),
              const SizedBox(width: 16),
              const Expanded(
                child: Text(
                  'Step 1: Verify Slide',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          _SlideInfoCard(slide: widget.slide),
          const SizedBox(height: 24),
          if (!_slideVerified)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _verifySlide,
                icon: const Icon(Icons.check_circle),
                label: const Text('Verify Slide'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal.shade700,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.green.shade200),
              ),
              child: Row(
                children: [
                  Icon(Icons.check_circle, color: Colors.green.shade700),
                  const SizedBox(width: 12),
                  const Text(
                    'Slide verified successfully',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStep2Setup() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.settings, color: Colors.blue.shade700, size: 32),
              ),
              const SizedBox(width: 16),
              const Expanded(
                child: Text(
                  'Step 2: Scanner Setup',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _scannerIdController,
            decoration: InputDecoration(
              labelText: 'Scanner ID *',
              hintText: 'Enter scanner identifier',
              prefixIcon: const Icon(Icons.scanner),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 24),
          DropdownButtonFormField<String>(
            initialValue: _magnification,
            decoration: InputDecoration(
              labelText: 'Magnification *',
              prefixIcon: const Icon(Icons.zoom_in),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            items: const [
              DropdownMenuItem(value: '10', child: Text('10x')),
              DropdownMenuItem(value: '20', child: Text('20x')),
              DropdownMenuItem(value: '40', child: Text('40x')),
              DropdownMenuItem(value: '60', child: Text('60x')),
            ],
            onChanged: (value) => setState(() => _magnification = value!),
          ),
          const SizedBox(height: 24),
          DropdownButtonFormField<String>(
            initialValue: _scanMode,
            decoration: InputDecoration(
              labelText: 'Scan Mode',
              prefixIcon: const Icon(Icons.speed),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            items: const [
              DropdownMenuItem(
                value: 'fast',
                child: Text('Fast (Lower quality, faster)'),
              ),
              DropdownMenuItem(
                value: 'standard',
                child: Text('Standard (Balanced)'),
              ),
              DropdownMenuItem(
                value: 'high_quality',
                child: Text('High Quality (Best quality, slower)'),
              ),
            ],
            onChanged: (value) => setState(() => _scanMode = value!),
          ),
        ],
      ),
    );
  }

  Widget _buildStep3Scanning() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.camera_alt, color: Colors.orange.shade700, size: 32),
              ),
              const SizedBox(width: 16),
              const Expanded(
                child: Text(
                  'Step 3: Scanning',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 32),
          if (!_isScanning && _generatedWSIPath == null)
            Center(
              child: Column(
                children: [
                  Icon(Icons.play_circle_filled, size: 80, color: Colors.teal.shade700),
                  const SizedBox(height: 16),
                  const Text(
                    'Ready to start scanning',
                    style: TextStyle(fontSize: 18),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: _startScanning,
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Start Scanning'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.teal.shade700,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 32,
                        vertical: 16,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else ...[
            Center(
              child: Column(
                children: [
                  SizedBox(
                    width: 200,
                    height: 200,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: 200,
                          height: 200,
                          child: CircularProgressIndicator(
                            value: _isScanning ? _scanProgress : 1.0,
                            strokeWidth: 8,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Colors.teal.shade700,
                            ),
                          ),
                        ),
                        Text(
                          '${(_scanProgress * 100).toInt()}%',
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            color: Colors.teal.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    _scanStatus,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (_generatedWSIPath != null) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.green.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.green.shade200),
                      ),
                      child: Column(
                        children: [
                          Icon(Icons.check_circle, color: Colors.green.shade700, size: 48),
                          const SizedBox(height: 8),
                          const Text(
                            'Scan Complete!',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _generatedWSIPath!,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStep4QC() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.purple.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.verified, color: Colors.purple.shade700, size: 32),
              ),
              const SizedBox(width: 16),
              const Expanded(
                child: Text(
                  'Step 4: Quality Control',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _focusScoreController,
            decoration: InputDecoration(
              labelText: 'Focus Score',
              hintText: '0.00 - 1.00',
              prefixIcon: const Icon(Icons.center_focus_strong),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
          const SizedBox(height: 24),
          const Text(
            'QC Status *',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: ChoiceChip(
                  label: const Text('Passed'),
                  selected: _qcStatus == 'passed',
                  onSelected: (selected) {
                    if (selected) setState(() => _qcStatus = 'passed');
                  },
                  selectedColor: Colors.green.shade100,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ChoiceChip(
                  label: const Text('Failed'),
                  selected: _qcStatus == 'failed',
                  onSelected: (selected) {
                    if (selected) setState(() => _qcStatus = 'failed');
                  },
                  selectedColor: Colors.red.shade100,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          const Text(
            'QC Flags',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              'Focus Issues',
              'Tissue Folds',
              'Artifacts',
              'Poor Staining',
              'Tissue Loss',
              'Contamination',
            ].map((flag) {
              final isSelected = _qcFlags.contains(flag);
              return FilterChip(
                label: Text(flag),
                selected: isSelected,
                onSelected: (_) => _toggleQCFlag(flag),
                selectedColor: Colors.orange.shade100,
              );
            }).toList(),
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _qcNotesController,
            decoration: InputDecoration(
              labelText: 'QC Notes',
              hintText: 'Additional quality control notes...',
              prefixIcon: const Icon(Icons.note),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            maxLines: 3,
          ),
        ],
      ),
    );
  }

  Widget _buildStep5Review() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.summarize, color: Colors.green.shade700, size: 32),
              ),
              const SizedBox(width: 16),
              const Expanded(
                child: Text(
                  'Step 5: Review & Save',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          _ReviewCard(
            title: 'Slide Information',
            items: {
              'Slide ID': widget.slide['slide_id']?.toString() ?? 'N/A',
              'Accession': widget.slide['accession_id']?.toString() ?? 'N/A',
              'Block': widget.slide['block_id']?.toString() ?? 'N/A',
            },
          ),
          const SizedBox(height: 16),
          _ReviewCard(
            title: 'Scan Settings',
            items: {
              'Scanner ID': _scannerIdController.text,
              'Magnification': '${_magnification}x',
              'Scan Mode': _scanMode,
            },
          ),
          const SizedBox(height: 16),
          _ReviewCard(
            title: 'Quality Control',
            items: {
              'QC Status': _qcStatus.toUpperCase(),
              'Focus Score': _focusScoreController.text.isEmpty
                  ? 'N/A'
                  : _focusScoreController.text,
              'QC Flags': _qcFlags.isEmpty ? 'None' : _qcFlags.join(', '),
            },
          ),
          const SizedBox(height: 16),
          _ReviewCard(
            title: 'WSI File',
            items: {
              'Path': _generatedWSIPath ?? 'N/A',
              'Scan Date': DateTime.now().toString().split('.')[0],
            },
          ),
        ],
      ),
    );
  }
}

class _StepLabel extends StatelessWidget {
  final String label;
  final int step;

  const _StepLabel(this.label, this.step);

  @override
  Widget build(BuildContext context) {
    final state = context.findAncestorStateOfType<_WSIScanningWizardState>();
    final isActive = state?._currentStep == step;
    return Text(
      label,
      style: TextStyle(
        fontSize: 12,
        fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
        color: isActive ? Colors.teal.shade700 : Colors.grey.shade600,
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
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.slideshow, color: Colors.teal.shade700, size: 24),
              const SizedBox(width: 12),
              Text(
                slide['slide_id']?.toString() ?? 'N/A',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _InfoItem(
                  icon: Icons.person,
                  label: 'Patient',
                  value: '${slide['first_name'] ?? ''} ${slide['last_name'] ?? ''}'.trim(),
                ),
              ),
              Expanded(
                child: _InfoItem(
                  icon: Icons.description,
                  label: 'Accession',
                  value: slide['accession_id']?.toString() ?? 'N/A',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _InfoItem(
                  icon: Icons.crop,
                  label: 'Block',
                  value: slide['block_id']?.toString() ?? 'N/A',
                ),
              ),
              Expanded(
                child: _InfoItem(
                  icon: Icons.palette,
                  label: 'Staining',
                  value: slide['staining_type']?.toString() ?? 'N/A',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoItem({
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
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.grey.shade600,
                ),
              ),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ReviewCard extends StatelessWidget {
  final String title;
  final Map<String, String> items;

  const _ReviewCard({
    required this.title,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
      ),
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
          const SizedBox(height: 12),
          ...items.entries.map((entry) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      entry.key,
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    Text(
                      entry.value,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              )),
        ],
      ),
    );
  }
}
