import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../../providers/workflow_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../models/workflow_template.dart';
import '../../../utils/role_helper.dart';
import 'task_builder_screen.dart';

class WorkflowTemplateManagementScreen extends StatefulWidget {
  const WorkflowTemplateManagementScreen({super.key});

  @override
  State<WorkflowTemplateManagementScreen> createState() =>
      _WorkflowTemplateManagementScreenState();
}

class _WorkflowTemplateManagementScreenState
    extends State<WorkflowTemplateManagementScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<WorkflowProvider>().loadTemplates(activeOnly: false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WorkflowProvider>();
    final user = context.watch<AuthProvider>().user;
    final templates = provider.templates;

    // Check if user has permission
    if (!RoleHelper.canManageWorkflows(user?.role)) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Access Denied'),
          backgroundColor: Colors.red.shade900,
          foregroundColor: Colors.white,
        ),
        body: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.lock, size: 64, color: Colors.red),
              SizedBox(height: 16),
              Text(
                'You do not have permission to access this page',
                style: TextStyle(fontSize: 18),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Workflow Templates'),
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
          if (RoleHelper.canManageWorkflows(user?.role))
            IconButton(
              icon: const Icon(Icons.add),
              onPressed: () => _showCreateTemplateDialog(context),
              tooltip: 'Create Template',
            ),
        ],
      ),
      body: provider.isLoading
          ? const Center(child: CircularProgressIndicator())
          : templates.isEmpty
              ? _EmptyState()
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: templates.length,
                  itemBuilder: (context, index) {
                    final template = templates[index];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        title: Text(template.name),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Type: ${template.displayName}'),
                            Text('Tasks: ${template.tasks.length}'),
                            if (template.description != null)
                              Text(template.description!),
                          ],
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              template.active ? Icons.check_circle : Icons.cancel,
                              color: template.active ? Colors.green : Colors.grey,
                            ),
                            IconButton(
                              icon: const Icon(Icons.edit),
                              onPressed: () {
                                _showEditTemplateDialog(context, template);
                              },
                            ),
                          ],
                        ),
                        onTap: () {
                          _showTemplateDetails(context, template);
                        },
                      ),
                    );
                  },
                ),
    );
  }

  void _showCreateTemplateDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => const _CreateTemplateDialog(),
    );
  }

  void _showEditTemplateDialog(BuildContext context, WorkflowTemplate template) {
    showDialog(
      context: context,
      builder: (context) => _EditTemplateDialog(template: template),
    );
  }

  void _showTemplateDetails(BuildContext context, WorkflowTemplate template) {
    showDialog(
      context: context,
      builder: (context) => _TemplateDetailsDialog(template: template),
    );
  }
}

class _CreateTemplateDialog extends StatefulWidget {
  const _CreateTemplateDialog();

  @override
  State<_CreateTemplateDialog> createState() => _CreateTemplateDialogState();
}

class _CreateTemplateDialogState extends State<_CreateTemplateDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  WorkflowType? _selectedType;
  final _descriptionController = TextEditingController();
  List<WorkflowTask> _tasks = [];
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate() || _selectedType == null) return;

    // Validate tasks
    if (_tasks.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please add at least one task to the workflow'),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final provider = context.read<WorkflowProvider>();
      final template = await provider.createTemplate(
        name: _nameController.text,
        type: _selectedType!,
        description: _descriptionController.text.isEmpty
            ? null
            : _descriptionController.text,
        tasks: _tasks,
      );

      if (mounted) {
        if (template != null) {
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Template created successfully')),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Failed to create template. Please try again.'),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error creating template: $e'),
            duration: const Duration(seconds: 5),
          ),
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
      title: const Text('Create Workflow Template'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Template Name *',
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
              DropdownButtonFormField<WorkflowType>(
                decoration: const InputDecoration(
                  labelText: 'Workflow Type *',
                  border: OutlineInputBorder(),
                ),
                items: WorkflowType.values.map((type) {
                  return DropdownMenuItem(
                    value: type,
                    child: Text(_getWorkflowTypeName(type)),
                  );
                }).toList(),
                value: _selectedType,
                onChanged: (value) {
                  setState(() {
                    _selectedType = value;
                  });
                },
                validator: (value) {
                  if (value == null) {
                    return 'Required';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _descriptionController,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  border: OutlineInputBorder(),
                ),
                maxLines: 3,
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () async {
                  // Navigate to task builder with existing tasks
                  final tasks = await Navigator.of(context).push<List<WorkflowTask>>(
                    MaterialPageRoute(
                      builder: (context) => TaskBuilderScreen(
                        template: _tasks.isNotEmpty
                            ? WorkflowTemplate(
                                name: '',
                                type: _selectedType ?? WorkflowType.checkIn,
                                tasks: List.from(_tasks), // Create a copy
                                createdAt: DateTime.now(),
                              )
                            : null,
                        // Don't use onTasksBuilt callback when using Navigator.push with return value
                      ),
                    ),
                  );
                  // Always update tasks, even if empty (user might have cleared them)
                  if (tasks != null) {
                    setState(() {
                      _tasks = tasks;
                    });
                  }
                },
                icon: const Icon(Icons.build),
                label: Text(_tasks.isEmpty
                    ? 'Build Tasks'
                    : 'Edit Tasks (${_tasks.length})'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue.shade100,
                  foregroundColor: Colors.blue.shade900,
                ),
              ),
              if (_tasks.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  '${_tasks.length} task${_tasks.length != 1 ? 's' : ''} configured',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.green.shade700,
                  ),
                ),
              ],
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

class _EditTemplateDialog extends StatelessWidget {
  final WorkflowTemplate template;

  const _EditTemplateDialog({required this.template});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit Template'),
      content: const Text('Template editing coming soon'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

class _TemplateDetailsDialog extends StatelessWidget {
  final WorkflowTemplate template;

  const _TemplateDetailsDialog({required this.template});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(template.name),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (template.description != null) ...[
              Text(
                template.description!,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
            ],
            Text('Type: ${template.displayName}'),
            Text('Status: ${template.active ? "Active" : "Inactive"}'),
            Text('Tasks: ${template.tasks.length}'),
            const SizedBox(height: 16),
            const Text(
              'Tasks:',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            ...template.tasks.map((task) => Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(
                    children: [
                      Text('${task.order}. '),
                      Expanded(child: Text(task.name)),
                      if (task.required)
                        const Icon(Icons.star, size: 16, color: Colors.orange),
                    ],
                  ),
                )),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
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
            Icons.work_outline,
            size: 64,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 16),
          Text(
            'No templates yet',
            style: TextStyle(
              fontSize: 18,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }
}
