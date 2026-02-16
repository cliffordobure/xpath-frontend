import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../providers/workflow_provider.dart';
import '../../providers/auth_provider.dart';
import '../../models/workflow_template.dart';
import '../../models/aliquot.dart';

class WorkflowSelectionScreen extends StatefulWidget {
  final List<Aliquot>? aliquots;

  const WorkflowSelectionScreen({
    super.key,
    this.aliquots,
  });

  @override
  State<WorkflowSelectionScreen> createState() =>
      _WorkflowSelectionScreenState();
}

class _WorkflowSelectionScreenState extends State<WorkflowSelectionScreen> {
  WorkflowType? _selectedType;
  WorkflowTemplate? _selectedTemplate;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<WorkflowProvider>().loadTemplates();
    });
  }

  @override
  Widget build(BuildContext context) {
    final workflowProvider = context.watch<WorkflowProvider>();
    final aliquots = widget.aliquots ?? [];
    final templates = _selectedType != null
        ? workflowProvider.getTemplatesByType(_selectedType!)
        : workflowProvider.templates;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Select Workflow'),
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
      ),
      body: Column(
        children: [
          // Selected Aliquots Summary
          if (aliquots.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              color: Colors.blue.shade50,
              child: Row(
                children: [
                  Icon(Icons.inventory_2, color: Colors.blue.shade700),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '${aliquots.length} aliquot${aliquots.length != 1 ? 's' : ''} selected',
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        color: Colors.blue.shade900,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.go('/inventory');
                      }
                    },
                    child: const Text('Change'),
                  ),
                ],
              ),
            ),
          // Workflow Type Selection
          Container(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Workflow Type',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: WorkflowType.values.map((type) {
                    final isSelected = _selectedType == type;
                    return FilterChip(
                      label: Text(_getWorkflowTypeName(type)),
                      selected: isSelected,
                      onSelected: (selected) {
                        setState(() {
                          _selectedType = selected ? type : null;
                          _selectedTemplate = null;
                        });
                      },
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          const Divider(),
          // Template Selection
          Expanded(
            child: workflowProvider.isLoading
                ? const Center(child: CircularProgressIndicator())
                : templates.isEmpty
                    ? _EmptyState(
                        hasType: _selectedType != null,
                        onClearFilter: () {
                          setState(() {
                            _selectedType = null;
                          });
                        },
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: templates.length,
                        itemBuilder: (context, index) {
                          final template = templates[index];
                          final isSelected = _selectedTemplate?.id == template.id;
                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            child: RadioListTile<WorkflowTemplate>(
                              title: Text(template.name),
                              subtitle: template.description != null
                                  ? Text(template.description!)
                                  : null,
                              value: template,
                              groupValue: _selectedTemplate,
                              onChanged: (value) {
                                setState(() {
                                  _selectedTemplate = value;
                                });
                              },
                              secondary: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    '${template.tasks.length}',
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const Text(
                                    'tasks',
                                    style: TextStyle(fontSize: 10),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
          // Start Button
          if (_selectedTemplate != null)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.shade300,
                    blurRadius: 10,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async => await _startWorkflow(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue.shade900,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: const Text('Start Workflow'),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _startWorkflow(BuildContext context) async {
    if (_selectedTemplate == null) return;
    if (widget.aliquots == null || widget.aliquots!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select aliquots first'),
        ),
      );
      return;
    }

    final user = context.read<AuthProvider>().user;
    final execution = await context.read<WorkflowProvider>().startExecution(
          templateId: _selectedTemplate!.id!.toString(),
          aliquotIds: widget.aliquots!.map((a) => a.id!.toString()).toList(),
          userId: user?.id,
          userName: user?.username,
        );

    if (execution != null && context.mounted) {
      context.push('/workflow/execute/${execution.id}');
    }
  }

  String _getWorkflowTypeName(WorkflowType type) {
    switch (type) {
      case WorkflowType.checkIn:
        return 'Check In';
      case WorkflowType.checkOut:
        return 'Check Out';
      case WorkflowType.subAliquoting:
        return 'Sub-Aliquoting';
      case WorkflowType.pooling:
        return 'Pooling';
      case WorkflowType.shipping:
        return 'Shipping';
      case WorkflowType.qualityControl:
        return 'Quality Control';
      case WorkflowType.transfer:
        return 'Transfer';
    }
  }
}

class _EmptyState extends StatelessWidget {
  final bool hasType;
  final VoidCallback onClearFilter;

  const _EmptyState({
    required this.hasType,
    required this.onClearFilter,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.work_outline,
              size: 64,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 16),
            Text(
              hasType
                  ? 'No templates found for this workflow type'
                  : 'Select a workflow type to continue',
              style: TextStyle(
                fontSize: 18,
                color: Colors.grey.shade600,
              ),
              textAlign: TextAlign.center,
            ),
            if (hasType) ...[
              const SizedBox(height: 16),
              TextButton(
                onPressed: onClearFilter,
                child: const Text('Clear Filter'),
              ),
            ],
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/inventory');
                }
              },
              icon: const Icon(Icons.arrow_back),
              label: const Text('Go Back'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.grey.shade200,
                foregroundColor: Colors.grey.shade800,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
