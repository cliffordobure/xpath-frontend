import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/auth_provider.dart';
import '../../models/sample.dart';
import '../../models/aliquot.dart';
import '../../utils/role_helper.dart';

class SampleDetailsScreen extends StatelessWidget {
  final String sampleId;

  const SampleDetailsScreen({
    super.key,
    required this.sampleId,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sample Details'),
        backgroundColor: Colors.blue.shade900,
        foregroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/inventory');
            }
          },
          tooltip: 'Back',
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.home),
            onPressed: () => context.go('/'),
            tooltip: 'Dashboard',
          ),
        ],
      ),
      body: FutureBuilder<Sample?>(
        future: context.read<InventoryProvider>().getSampleById(sampleId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData) {
            return const Center(child: Text('Sample not found'));
          }

          final sample = snapshot.data!;
          return _SampleDetailsView(sample: sample);
        },
      ),
    );
  }
}

class _SampleDetailsView extends StatefulWidget {
  final Sample sample;

  const _SampleDetailsView({required this.sample});

  @override
  State<_SampleDetailsView> createState() => _SampleDetailsViewState();
}

class _SampleDetailsViewState extends State<_SampleDetailsView> {
  List<Aliquot>? _aliquots;

  @override
  void initState() {
    super.initState();
    _loadAliquots();
  }

  Future<void> _loadAliquots() async {
    final aliquots = await context
        .read<InventoryProvider>()
        .getAliquotsBySampleId(widget.sample.id!);
    setState(() {
      _aliquots = aliquots;
    });
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Sample Info Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Sample Information',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _InfoRow(label: 'Sample ID', value: widget.sample.sampleId),
                  _InfoRow(
                    label: 'Sample Type',
                    value: widget.sample.sampleType,
                  ),
                  if (widget.sample.patientId != null)
                    _InfoRow(
                      label: 'Patient ID',
                      value: widget.sample.patientId!,
                    ),
                  if (widget.sample.collectionDate != null)
                    _InfoRow(
                      label: 'Collection Date',
                      value: widget.sample.collectionDate!,
                    ),
                  if (widget.sample.receivedDate != null)
                    _InfoRow(
                      label: 'Received Date',
                      value: widget.sample.receivedDate!,
                    ),
                  _InfoRow(
                    label: 'Status',
                    value: widget.sample.status,
                  ),
                  if (widget.sample.notes != null)
                    _InfoRow(
                      label: 'Notes',
                      value: widget.sample.notes!,
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          // Aliquots Section
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Aliquots',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (RoleHelper.canManageSamples(context.watch<AuthProvider>().user?.role))
                TextButton.icon(
                  onPressed: () => _showAddAliquotDialog(context),
                  icon: const Icon(Icons.add),
                  label: const Text('Add Aliquot'),
                ),
            ],
          ),
          if (_aliquots == null)
            const Center(child: CircularProgressIndicator())
          else if (_aliquots!.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Center(
                  child: Text('No aliquots for this sample'),
                ),
              ),
            )
          else
            ..._aliquots!.map((aliquot) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text(aliquot.aliquotId),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (aliquot.location != 'Not stored')
                          Text('Location: ${aliquot.location}'),
                        if (aliquot.volume != null)
                          Text(
                            'Volume: ${aliquot.volume} ${aliquot.volumeUnit ?? 'mL'}',
                          ),
                        Text('Status: ${aliquot.status}'),
                      ],
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.edit),
                      onPressed: () {
                        // TODO: Edit aliquot
                      },
                    ),
                  ),
                )),
        ],
      ),
    );
  }

  void _showAddAliquotDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => _AddAliquotDialog(
        sampleId: widget.sample.id!.toString(),
        onAdded: () => _loadAliquots(),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              '$label:',
              style: TextStyle(
                fontWeight: FontWeight.w500,
                color: Colors.grey.shade700,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w400),
            ),
          ),
        ],
      ),
    );
  }
}

class _AddAliquotDialog extends StatefulWidget {
  final String sampleId;
  final VoidCallback onAdded;

  const _AddAliquotDialog({
    required this.sampleId,
    required this.onAdded,
  });

  @override
  State<_AddAliquotDialog> createState() => _AddAliquotDialogState();
}

class _AddAliquotDialogState extends State<_AddAliquotDialog> {
  final _formKey = GlobalKey<FormState>();
  final _aliquotIdController = TextEditingController();
  final _volumeController = TextEditingController();
  final _freezerController = TextEditingController();
  final _rackController = TextEditingController();
  final _boxController = TextEditingController();
  final _positionController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _aliquotIdController.dispose();
    _volumeController.dispose();
    _freezerController.dispose();
    _rackController.dispose();
    _boxController.dispose();
    _positionController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final provider = context.read<InventoryProvider>();
      final aliquot = await provider.createAliquot(
        sampleId: widget.sampleId,
        aliquotId: _aliquotIdController.text,
        volume: _volumeController.text.isEmpty
            ? null
            : double.tryParse(_volumeController.text),
        volumeUnit: 'mL',
        freezer: _freezerController.text.isEmpty
            ? null
            : _freezerController.text,
        rack: _rackController.text.isEmpty ? null : _rackController.text,
        box: _boxController.text.isEmpty ? null : _boxController.text,
        position: _positionController.text.isEmpty
            ? null
            : _positionController.text,
      );

      if (aliquot != null && mounted) {
        Navigator.of(context).pop();
        widget.onAdded();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Aliquot created successfully')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add Aliquot'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _aliquotIdController,
                decoration: const InputDecoration(
                  labelText: 'Aliquot ID *',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Required';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _volumeController,
                decoration: const InputDecoration(
                  labelText: 'Volume (mL)',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _freezerController,
                decoration: const InputDecoration(
                  labelText: 'Freezer',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _rackController,
                decoration: const InputDecoration(
                  labelText: 'Rack',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _boxController,
                decoration: const InputDecoration(
                  labelText: 'Box',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _positionController,
                decoration: const InputDecoration(
                  labelText: 'Position',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _isLoading ? null : _handleSubmit,
          child: _isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Create'),
        ),
      ],
    );
  }
}
