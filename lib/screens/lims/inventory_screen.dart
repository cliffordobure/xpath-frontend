import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../providers/inventory_provider.dart';
import '../../models/aliquot.dart';
import '../../providers/auth_provider.dart';
import '../../utils/role_helper.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<InventoryProvider>().loadAliquots();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<InventoryProvider>();
    final aliquots = provider.filteredAliquots;
    final selectedCount = provider.selectedAliquots.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Inventory'),
        backgroundColor: Colors.blue.shade900,
        foregroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/');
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
          if (selectedCount > 0 && RoleHelper.canRunWorkflows(context.watch<AuthProvider>().user?.role))
            TextButton.icon(
              onPressed: () {
                context.push('/workflow/select', extra: {
                  'aliquots': provider.selectedAliquots,
                });
              },
              icon: const Icon(Icons.play_arrow),
              label: Text('Run Workflow ($selectedCount)'),
              style: TextButton.styleFrom(foregroundColor: Colors.white),
            ),
          if (RoleHelper.canManageSamples(context.watch<AuthProvider>().user?.role))
            IconButton(
              icon: const Icon(Icons.add),
              onPressed: () => _showAddSampleDialog(context),
              tooltip: 'Add Sample',
            ),
        ],
      ),
      body: Column(
        children: [
          // Search and Filter Bar
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.white,
            child: Column(
              children: [
                TextField(
                  decoration: InputDecoration(
                    hintText: 'Search by Aliquot ID, Freezer, Rack...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: provider.searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              provider.setSearchQuery('');
                            },
                          )
                        : null,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onChanged: (value) {
                    provider.setSearchQuery(value);
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        decoration: InputDecoration(
                          labelText: 'Status',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 16,
                          ),
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: null,
                            child: Text('All Status'),
                          ),
                          const DropdownMenuItem(
                            value: 'available',
                            child: Text('Available'),
                          ),
                          const DropdownMenuItem(
                            value: 'in_use',
                            child: Text('In Use'),
                          ),
                          const DropdownMenuItem(
                            value: 'reserved',
                            child: Text('Reserved'),
                          ),
                          const DropdownMenuItem(
                            value: 'disposed',
                            child: Text('Disposed'),
                          ),
                        ],
                        onChanged: (value) {
                          provider.setFilterStatus(value);
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      onPressed: () {
                        provider.loadAliquots();
                      },
                      icon: const Icon(Icons.refresh),
                      label: const Text('Refresh'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // Aliquots List
          Expanded(
            child: provider.isLoading
                ? const Center(child: CircularProgressIndicator())
                : aliquots.isEmpty
                    ? _EmptyState()
                    : ListView.builder(
                        itemCount: aliquots.length,
                        itemBuilder: (context, index) {
                          final aliquot = aliquots[index];
                          final isSelected = provider.selectedAliquots
                              .any((a) => a.id == aliquot.id);
                          return _AliquotListItem(
                            aliquot: aliquot,
                            isSelected: isSelected,
                            onTap: () {
                              provider.toggleAliquotSelection(aliquot);
                            },
                            onDetails: () {
                              context.push(
                                '/inventory/sample/${aliquot.sampleId.toString()}',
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

  void _showAddSampleDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => _AddSampleDialog(),
    );
  }
}

class _AliquotListItem extends StatelessWidget {
  final Aliquot aliquot;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onDetails;

  const _AliquotListItem({
    required this.aliquot,
    required this.isSelected,
    required this.onTap,
    required this.onDetails,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Checkbox(
                value: isSelected,
                onChanged: (_) => onTap(),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          aliquot.aliquotId,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: _getStatusColor(aliquot.status).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            aliquot.status.toUpperCase(),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: _getStatusColor(aliquot.status),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (aliquot.location != 'Not stored')
                      Row(
                        children: [
                          Icon(Icons.location_on, size: 16, color: Colors.grey.shade600),
                          const SizedBox(width: 4),
                          Text(
                            aliquot.location,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    if (aliquot.volume != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'Volume: ${aliquot.volume} ${aliquot.volumeUnit ?? 'mL'}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.info_outline),
                onPressed: onDetails,
                tooltip: 'View Details',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'available':
        return Colors.green;
      case 'in_use':
        return Colors.orange;
      case 'reserved':
        return Colors.blue;
      case 'disposed':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }
}

class _EmptyState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.inventory_2_outlined,
            size: 64,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 16),
          Text(
            'No aliquots found',
            style: TextStyle(
              fontSize: 18,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Add samples to get started',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade500,
            ),
          ),
        ],
      ),
    );
  }
}

class _AddSampleDialog extends StatefulWidget {
  @override
  State<_AddSampleDialog> createState() => _AddSampleDialogState();
}

class _AddSampleDialogState extends State<_AddSampleDialog> {
  final _formKey = GlobalKey<FormState>();
  final _sampleIdController = TextEditingController();
  final _sampleTypeController = TextEditingController();
  final _patientIdController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _sampleIdController.dispose();
    _sampleTypeController.dispose();
    _patientIdController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final provider = context.read<InventoryProvider>();
      final sample = await provider.createSample(
        sampleId: _sampleIdController.text,
        sampleType: _sampleTypeController.text,
        patientId: _patientIdController.text.isEmpty
            ? null
            : _patientIdController.text,
        receivedDate: DateTime.now().toIso8601String(),
      );

      if (sample != null && mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sample created successfully')),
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
      title: const Text('Add New Sample'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _sampleIdController,
                decoration: const InputDecoration(
                  labelText: 'Sample ID *',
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
                controller: _sampleTypeController,
                decoration: const InputDecoration(
                  labelText: 'Sample Type *',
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
                controller: _patientIdController,
                decoration: const InputDecoration(
                  labelText: 'Patient ID (Optional)',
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
