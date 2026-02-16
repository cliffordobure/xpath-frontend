import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../models/workflow_template.dart';
import '../../../utils/role_helper.dart';

class TaskBuilderScreen extends StatefulWidget {
  final WorkflowTemplate? template;
  final Function(List<WorkflowTask>)? onTasksBuilt;

  const TaskBuilderScreen({
    super.key,
    this.template,
    this.onTasksBuilt,
  });

  @override
  State<TaskBuilderScreen> createState() => _TaskBuilderScreenState();
}

class _TaskBuilderScreenState extends State<TaskBuilderScreen> {
  List<WorkflowTask> _tasks = [];
  int _nextOrder = 1;

  @override
  void initState() {
    super.initState();
    if (widget.template != null) {
      _tasks = List.from(widget.template!.tasks);
      _nextOrder = _tasks.isEmpty ? 1 : _tasks.map((t) => t.order).reduce((a, b) => a > b ? a : b) + 1;
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;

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
        title: const Text('Task Builder'),
        backgroundColor: Colors.blue.shade900,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => _showAddTaskDialog(context),
            tooltip: 'Add Task',
          ),
        ],
      ),
      body: Column(
        children: [
          // Instructions
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.blue.shade50,
            child: Row(
              children: [
                Icon(Icons.info_outline, color: Colors.blue.shade700),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Build workflow tasks in order. Drag to reorder. Tasks will be executed sequentially.',
                    style: TextStyle(color: Colors.blue.shade900),
                  ),
                ),
              ],
            ),
          ),
          // Tasks List
          Expanded(
            child: _tasks.isEmpty
                ? _EmptyState()
                : ReorderableListView(
                    padding: const EdgeInsets.all(16),
                    onReorder: (oldIndex, newIndex) {
                      setState(() {
                        if (newIndex > oldIndex) newIndex--;
                        final item = _tasks.removeAt(oldIndex);
                        _tasks.insert(newIndex, item);
                        // Update order numbers
                        for (int i = 0; i < _tasks.length; i++) {
                          _tasks[i] = WorkflowTask(
                            id: _tasks[i].id,
                            name: _tasks[i].name,
                            type: _tasks[i].type,
                            order: i + 1,
                            required: _tasks[i].required,
                            config: _tasks[i].config,
                            description: _tasks[i].description,
                          );
                        }
                      });
                    },
                    children: _tasks.asMap().entries.map((entry) {
                      final task = entry.value;
                      return _TaskListItem(
                        key: ValueKey('task_${task.order}_${entry.key}'),
                        task: task,
                        onEdit: () => _showEditTaskDialog(context, task),
                        onDelete: () => _deleteTask(task),
                      );
                    }).toList(),
                  ),
          ),
          // Save Button (always show when there are tasks or when standalone)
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
                  onPressed: () {
                    // Validate tasks before saving
                    if (_tasks.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Please add at least one task before saving'),
                          duration: Duration(seconds: 2),
                        ),
                      );
                      return;
                    }
                    
                    // Call callback if provided (for other use cases)
                    if (widget.onTasksBuilt != null) {
                      widget.onTasksBuilt!(_tasks);
                    }
                    // Return tasks to previous screen
                    Navigator.of(context).pop(_tasks);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _tasks.isEmpty 
                        ? Colors.grey.shade400 
                        : Colors.blue.shade900,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: Text(
                    _tasks.isEmpty 
                        ? 'Add Tasks First' 
                        : 'Save ${_tasks.length} Task${_tasks.length != 1 ? 's' : ''}',
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _showAddTaskDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => _AddTaskDialog(
        order: _nextOrder,
        onTaskAdded: (task) {
          setState(() {
            _tasks.add(task);
            _nextOrder++;
          });
        },
      ),
    );
  }

  void _showEditTaskDialog(BuildContext context, WorkflowTask task) {
    showDialog(
      context: context,
      builder: (context) => _EditTaskDialog(
        task: task,
        onTaskUpdated: (updatedTask) {
          setState(() {
            final index = _tasks.indexWhere((t) => t.order == task.order);
            if (index != -1) {
              _tasks[index] = updatedTask;
            }
          });
        },
      ),
    );
  }

  void _deleteTask(WorkflowTask task) {
    setState(() {
      _tasks.removeWhere((t) => t.order == task.order);
      // Reorder remaining tasks
      _tasks.sort((a, b) => a.order.compareTo(b.order));
      for (int i = 0; i < _tasks.length; i++) {
        _tasks[i] = WorkflowTask(
          id: _tasks[i].id,
          name: _tasks[i].name,
          type: _tasks[i].type,
          order: i + 1,
          required: _tasks[i].required,
          config: _tasks[i].config,
          description: _tasks[i].description,
        );
      }
      _nextOrder = _tasks.isEmpty ? 1 : _tasks.length + 1;
    });
  }
}

class _TaskListItem extends StatelessWidget {
  final WorkflowTask task;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _TaskListItem({
    super.key,
    required this.task,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Colors.blue.shade100,
          child: Text(
            '${task.order}',
            style: TextStyle(
              color: Colors.blue.shade900,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        title: Text(
          task.name,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Type: ${_getTaskTypeName(task.type)}'),
            if (task.description != null) Text(task.description!),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: task.required
                        ? Colors.orange.shade50
                        : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    task.required ? 'Required' : 'Optional',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: task.required
                          ? Colors.orange.shade700
                          : Colors.grey.shade700,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.edit),
              onPressed: onEdit,
              tooltip: 'Edit',
            ),
            IconButton(
              icon: const Icon(Icons.delete, color: Colors.red),
              onPressed: onDelete,
              tooltip: 'Delete',
            ),
          ],
        ),
        isThreeLine: true,
      ),
    );
  }

  String _getTaskTypeName(TaskType type) {
    switch (type) {
      case TaskType.dataEntry:
        return 'Data Entry';
      case TaskType.qcScan:
        return 'QC Scan';
      case TaskType.positionChange:
        return 'Position Change';
      case TaskType.subAliquoting:
        return 'Sub-Aliquoting';
      case TaskType.pooling:
        return 'Pooling';
      case TaskType.review:
        return 'Review';
    }
  }
}

class _AddTaskDialog extends StatefulWidget {
  final int order;
  final Function(WorkflowTask) onTaskAdded;

  const _AddTaskDialog({
    required this.order,
    required this.onTaskAdded,
  });

  @override
  State<_AddTaskDialog> createState() => _AddTaskDialogState();
}

class _AddTaskDialogState extends State<_AddTaskDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  TaskType _selectedType = TaskType.dataEntry;
  bool _required = true;

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _handleSubmit() {
    if (!_formKey.currentState!.validate()) return;

    final task = WorkflowTask(
      name: _nameController.text,
      type: _selectedType,
      order: widget.order,
      required: _required,
      description: _descriptionController.text.isEmpty
          ? null
          : _descriptionController.text,
    );

    widget.onTaskAdded(task);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add Task'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Task Name *',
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
              DropdownButtonFormField<TaskType>(
                decoration: const InputDecoration(
                  labelText: 'Task Type *',
                  border: OutlineInputBorder(),
                ),
                value: _selectedType,
                items: TaskType.values.map((type) {
                  return DropdownMenuItem(
                    value: type,
                    child: Text(_getTaskTypeName(type)),
                  );
                }).toList(),
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _selectedType = value);
                  }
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
              CheckboxListTile(
                title: const Text('Required'),
                value: _required,
                onChanged: (value) {
                  setState(() => _required = value ?? true);
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _handleSubmit,
          child: const Text('Add'),
        ),
      ],
    );
  }

  String _getTaskTypeName(TaskType type) {
    switch (type) {
      case TaskType.dataEntry:
        return 'Data Entry';
      case TaskType.qcScan:
        return 'QC Scan';
      case TaskType.positionChange:
        return 'Position Change';
      case TaskType.subAliquoting:
        return 'Sub-Aliquoting';
      case TaskType.pooling:
        return 'Pooling';
      case TaskType.review:
        return 'Review';
    }
  }
}

class _EditTaskDialog extends StatefulWidget {
  final WorkflowTask task;
  final Function(WorkflowTask) onTaskUpdated;

  const _EditTaskDialog({
    required this.task,
    required this.onTaskUpdated,
  });

  @override
  State<_EditTaskDialog> createState() => _EditTaskDialogState();
}

class _EditTaskDialogState extends State<_EditTaskDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late TaskType _selectedType;
  late bool _required;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.task.name);
    _descriptionController =
        TextEditingController(text: widget.task.description ?? '');
    _selectedType = widget.task.type;
    _required = widget.task.required;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _handleSubmit() {
    if (!_formKey.currentState!.validate()) return;

    final updatedTask = WorkflowTask(
      id: widget.task.id,
      name: _nameController.text,
      type: _selectedType,
      order: widget.task.order,
      required: _required,
      description: _descriptionController.text.isEmpty
          ? null
          : _descriptionController.text,
    );

    widget.onTaskUpdated(updatedTask);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit Task'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Task Name *',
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
              DropdownButtonFormField<TaskType>(
                decoration: const InputDecoration(
                  labelText: 'Task Type *',
                  border: OutlineInputBorder(),
                ),
                value: _selectedType,
                items: TaskType.values.map((type) {
                  return DropdownMenuItem(
                    value: type,
                    child: Text(_getTaskTypeName(type)),
                  );
                }).toList(),
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _selectedType = value);
                  }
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
              CheckboxListTile(
                title: const Text('Required'),
                value: _required,
                onChanged: (value) {
                  setState(() => _required = value ?? true);
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _handleSubmit,
          child: const Text('Update'),
        ),
      ],
    );
  }

  String _getTaskTypeName(TaskType type) {
    switch (type) {
      case TaskType.dataEntry:
        return 'Data Entry';
      case TaskType.qcScan:
        return 'QC Scan';
      case TaskType.positionChange:
        return 'Position Change';
      case TaskType.subAliquoting:
        return 'Sub-Aliquoting';
      case TaskType.pooling:
        return 'Pooling';
      case TaskType.review:
        return 'Review';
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
            Icons.task_outlined,
            size: 64,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 16),
          Text(
            'No tasks yet',
            style: TextStyle(
              fontSize: 18,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Add tasks to build your workflow',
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
