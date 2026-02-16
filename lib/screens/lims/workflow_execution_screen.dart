import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../providers/workflow_provider.dart';
import '../../providers/inventory_provider.dart';
import '../../models/workflow_template.dart';
import '../../models/workflow_execution.dart';

class WorkflowExecutionScreen extends StatefulWidget {
  final String executionId;

  const WorkflowExecutionScreen({
    super.key,
    required this.executionId,
  });

  @override
  State<WorkflowExecutionScreen> createState() =>
      _WorkflowExecutionScreenState();
}

class _WorkflowExecutionScreenState extends State<WorkflowExecutionScreen> {
  int _currentStep = 0;
  Map<String, dynamic> _stepData = {};
  final Map<int, GlobalKey<FormState>> _formKeys = {};

  @override
  void initState() {
    super.initState();
    _loadExecution();
  }

  Future<void> _loadExecution() async {
    final provider = context.read<WorkflowProvider>();
    await Future.wait([
      provider.loadExecutions(),
      provider.loadTemplates(activeOnly: false),
    ]);
    final execution = provider.executions.firstWhere(
      (e) => e.id?.toString() == widget.executionId,
      orElse: () => throw Exception('Execution not found'),
    );
    provider.setCurrentExecution(execution);
    setState(() {
      _currentStep = execution.currentStep;
      _stepData = execution.data ?? {};
    });
  }

  @override
  Widget build(BuildContext context) {
    final execution = context.watch<WorkflowProvider>().currentExecution;
    if (execution == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final template = context.read<WorkflowProvider>().getTemplateById(
          execution.templateId,
        );
    if (template == null) {
      return const Scaffold(
        body: Center(child: Text('Template not found')),
      );
    }

    final tasks = template.tasks;
    if (_currentStep >= tasks.length) {
      // All steps completed, show review
      return _ReviewStep(
        execution: execution,
        template: template,
        stepData: _stepData,
      );
    }

    final currentTask = tasks[_currentStep];
    if (!_formKeys.containsKey(_currentStep)) {
      _formKeys[_currentStep] = GlobalKey<FormState>();
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('${template.name} - Step ${_currentStep + 1}/${tasks.length}'),
        backgroundColor: Colors.blue.shade900,
        foregroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => _confirmCancel(context),
          tooltip: 'Back',
        ),
        actions: [
          TextButton(
            onPressed: () => _confirmCancel(context),
            child: const Text('Cancel', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
      body: Column(
        children: [
          // Progress Indicator
          _ProgressIndicator(
            currentStep: _currentStep,
            totalSteps: tasks.length,
            taskNames: tasks.map((t) => t.name).toList(),
          ),
          const Divider(),
          // Current Step Content
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: _buildStepContent(currentTask),
            ),
          ),
          // Navigation Buttons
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
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (_currentStep > 0)
                  OutlinedButton(
                    onPressed: () {
                      setState(() {
                        _currentStep--;
                      });
                    },
                    child: const Text('Previous'),
                  )
                else
                  const SizedBox(),
                ElevatedButton(
                  onPressed: () => _handleNext(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue.shade900,
                    foregroundColor: Colors.white,
                  ),
                  child: Text(
                    _currentStep == tasks.length - 1 ? 'Review' : 'Next',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepContent(WorkflowTask task) {
    switch (task.type) {
      case TaskType.dataEntry:
        return _DataEntryStep(
          task: task,
          formKey: _formKeys[_currentStep]!,
          initialData: _stepData['step_$_currentStep'] ?? {},
          onDataChanged: (data) {
            _stepData['step_$_currentStep'] = data;
          },
        );
      case TaskType.qcScan:
        return _QCScanStep(
          task: task,
          formKey: _formKeys[_currentStep]!,
          initialData: _stepData['step_$_currentStep'] ?? {},
          onDataChanged: (data) {
            _stepData['step_$_currentStep'] = data;
          },
        );
      case TaskType.positionChange:
        return _PositionChangeStep(
          task: task,
          formKey: _formKeys[_currentStep]!,
          initialData: _stepData['step_$_currentStep'] ?? {},
          onDataChanged: (data) {
            _stepData['step_$_currentStep'] = data;
          },
        );
      case TaskType.subAliquoting:
        return _SubAliquotingStep(
          task: task,
          formKey: _formKeys[_currentStep]!,
          initialData: _stepData['step_$_currentStep'] ?? {},
          onDataChanged: (data) {
            _stepData['step_$_currentStep'] = data;
          },
        );
      case TaskType.pooling:
        return _PoolingStep(
          task: task,
          formKey: _formKeys[_currentStep]!,
          initialData: _stepData['step_$_currentStep'] ?? {},
          onDataChanged: (data) {
            _stepData['step_$_currentStep'] = data;
          },
        );
      case TaskType.review:
        return _ReviewStep(
          execution: context.read<WorkflowProvider>().currentExecution!,
          template: context
              .read<WorkflowProvider>()
              .getTemplateById(
                context.read<WorkflowProvider>().currentExecution!.templateId,
              )!,
          stepData: _stepData,
        );
    }
  }

  Future<void> _handleNext() async {
    final formKey = _formKeys[_currentStep];
    if (formKey?.currentState?.validate() ?? false) {
      // Save step data
      await context.read<WorkflowProvider>().updateExecutionStep(
            widget.executionId.toString(),
            _currentStep,
            _stepData['step_$_currentStep'],
          );

      final tasks = context
          .read<WorkflowProvider>()
          .getTemplateById(
            context.read<WorkflowProvider>().currentExecution!.templateId,
          )!
          .tasks;

      if (_currentStep < tasks.length - 1) {
        setState(() {
          _currentStep++;
        });
      } else {
        // Move to review
        setState(() {
          _currentStep = tasks.length;
        });
      }
    }
  }

  void _confirmCancel(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Workflow?'),
        content: const Text(
          'Are you sure you want to cancel this workflow? All progress will be lost.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('No'),
          ),
          TextButton(
            onPressed: () {
              context.read<WorkflowProvider>().cancelExecution(widget.executionId.toString());
              Navigator.of(context).pop();
              context.go('/workflow/history');
            },
            child: const Text('Yes, Cancel'),
          ),
        ],
      ),
    );
  }
}

class _ProgressIndicator extends StatelessWidget {
  final int currentStep;
  final int totalSteps;
  final List<String> taskNames;

  const _ProgressIndicator({
    required this.currentStep,
    required this.totalSteps,
    required this.taskNames,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          LinearProgressIndicator(
            value: (currentStep + 1) / totalSteps,
            backgroundColor: Colors.grey.shade200,
            valueColor: AlwaysStoppedAnimation<Color>(Colors.blue.shade700),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: List.generate(totalSteps, (index) {
              final isCompleted = index < currentStep;
              final isCurrent = index == currentStep;
              return Chip(
                label: Text(
                  '${index + 1}. ${taskNames[index]}',
                  style: TextStyle(
                    fontSize: 11,
                    color: isCurrent || isCompleted
                        ? Colors.white
                        : Colors.grey.shade700,
                  ),
                ),
                backgroundColor: isCurrent
                    ? Colors.blue.shade700
                    : isCompleted
                        ? Colors.green
                        : Colors.grey.shade300,
              );
            }),
          ),
        ],
      ),
    );
  }
}

// Step Widgets
class _DataEntryStep extends StatefulWidget {
  final WorkflowTask task;
  final GlobalKey<FormState> formKey;
  final Map<String, dynamic> initialData;
  final ValueChanged<Map<String, dynamic>> onDataChanged;

  const _DataEntryStep({
    required this.task,
    required this.formKey,
    required this.initialData,
    required this.onDataChanged,
  });

  @override
  State<_DataEntryStep> createState() => _DataEntryStepState();
}

class _DataEntryStepState extends State<_DataEntryStep> {
  final Map<String, TextEditingController> _controllers = {};

  @override
  void initState() {
    super.initState();
    // Initialize controllers from initial data
    widget.initialData.forEach((key, value) {
      _controllers[key] = TextEditingController(text: value.toString());
    });
  }

  @override
  void dispose() {
    _controllers.values.forEach((c) => c.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: widget.formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.task.name,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (widget.task.description != null) ...[
            const SizedBox(height: 8),
            Text(
              widget.task.description!,
              style: TextStyle(color: Colors.grey.shade600),
            ),
          ],
          const SizedBox(height: 24),
          // Example fields - in real app, these would come from task config
          TextFormField(
            controller: _controllers['notes'] ??= TextEditingController(),
            decoration: const InputDecoration(
              labelText: 'Notes',
              border: OutlineInputBorder(),
            ),
            maxLines: 3,
            onChanged: (value) {
              widget.onDataChanged({
                ...widget.initialData,
                'notes': value,
              });
            },
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _controllers['operator'] ??= TextEditingController(),
            decoration: const InputDecoration(
              labelText: 'Operator Name',
              border: OutlineInputBorder(),
            ),
            onChanged: (value) {
              widget.onDataChanged({
                ...widget.initialData,
                'operator': value,
              });
            },
          ),
        ],
      ),
    );
  }
}

class _QCScanStep extends StatefulWidget {
  final WorkflowTask task;
  final GlobalKey<FormState> formKey;
  final Map<String, dynamic> initialData;
  final ValueChanged<Map<String, dynamic>> onDataChanged;

  const _QCScanStep({
    required this.task,
    required this.formKey,
    required this.initialData,
    required this.onDataChanged,
  });

  @override
  State<_QCScanStep> createState() => _QCScanStepState();
}

class _QCScanStepState extends State<_QCScanStep> {
  final List<String> _scannedIds = [];
  final _barcodeController = TextEditingController();

  @override
  void dispose() {
    _barcodeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final execution = context.read<WorkflowProvider>().currentExecution!;
    final aliquots = context
        .read<InventoryProvider>()
        .aliquots
        .where((a) => execution.aliquotIds.contains(a.id))
        .toList();
    final expectedIds = aliquots.map((a) => a.aliquotId).toList();

    return Form(
      key: widget.formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.task.name,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text('Scan barcodes to verify aliquots'),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _barcodeController,
                  decoration: const InputDecoration(
                    labelText: 'Barcode',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.qr_code_scanner),
                  ),
                  onFieldSubmitted: (value) {
                    if (value.isNotEmpty) {
                      setState(() {
                        if (!_scannedIds.contains(value)) {
                          _scannedIds.add(value);
                        }
                        _barcodeController.clear();
                        widget.onDataChanged({
                          ...widget.initialData,
                          'scanned_ids': _scannedIds,
                        });
                      });
                    }
                  },
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.add_circle),
                onPressed: () {
                  if (_barcodeController.text.isNotEmpty) {
                    setState(() {
                      if (!_scannedIds.contains(_barcodeController.text)) {
                        _scannedIds.add(_barcodeController.text);
                      }
                      _barcodeController.clear();
                      widget.onDataChanged({
                        ...widget.initialData,
                        'scanned_ids': _scannedIds,
                      });
                    });
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Expected Aliquots:',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          ...expectedIds.map((id) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Icon(
                    _scannedIds.contains(id)
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                    color: _scannedIds.contains(id) ? Colors.green : Colors.grey,
                  ),
                  title: Text(id),
                  subtitle: _scannedIds.contains(id)
                      ? const Text('Verified', style: TextStyle(color: Colors.green))
                      : const Text('Not scanned'),
                ),
              )),
          if (_scannedIds.length == expectedIds.length &&
              _scannedIds.every((id) => expectedIds.contains(id)))
            Container(
              margin: const EdgeInsets.only(top: 16),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.green),
              ),
              child: const Row(
                children: [
                  Icon(Icons.check_circle, color: Colors.green),
                  SizedBox(width: 8),
                  Text(
                    'All aliquots verified',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.green,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _PositionChangeStep extends StatefulWidget {
  final WorkflowTask task;
  final GlobalKey<FormState> formKey;
  final Map<String, dynamic> initialData;
  final ValueChanged<Map<String, dynamic>> onDataChanged;

  const _PositionChangeStep({
    required this.task,
    required this.formKey,
    required this.initialData,
    required this.onDataChanged,
  });

  @override
  State<_PositionChangeStep> createState() => _PositionChangeStepState();
}

class _PositionChangeStepState extends State<_PositionChangeStep> {
  final _freezerController = TextEditingController();
  final _rackController = TextEditingController();
  final _boxController = TextEditingController();
  final _positionController = TextEditingController();
  String _action = 'move';

  @override
  void dispose() {
    _freezerController.dispose();
    _rackController.dispose();
    _boxController.dispose();
    _positionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: widget.formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.task.name,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 24),
          const Text('Action:'),
          RadioListTile<String>(
            title: const Text('Move to new location'),
            value: 'move',
            groupValue: _action,
            onChanged: (value) {
              setState(() {
                _action = value!;
                widget.onDataChanged({
                  ...widget.initialData,
                  'action': _action,
                });
              });
            },
          ),
          RadioListTile<String>(
            title: const Text('Remove from storage'),
            value: 'remove',
            groupValue: _action,
            onChanged: (value) {
              setState(() {
                _action = value!;
                widget.onDataChanged({
                  ...widget.initialData,
                  'action': _action,
                });
              });
            },
          ),
          RadioListTile<String>(
            title: const Text('Keep in current position'),
            value: 'keep',
            groupValue: _action,
            onChanged: (value) {
              setState(() {
                _action = value!;
                widget.onDataChanged({
                  ...widget.initialData,
                  'action': _action,
                });
              });
            },
          ),
          if (_action == 'move') ...[
            const SizedBox(height: 24),
            TextFormField(
              controller: _freezerController,
              decoration: const InputDecoration(
                labelText: 'Freezer',
                border: OutlineInputBorder(),
              ),
              onChanged: (value) {
                widget.onDataChanged({
                  ...widget.initialData,
                  'freezer': value,
                });
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _rackController,
              decoration: const InputDecoration(
                labelText: 'Rack',
                border: OutlineInputBorder(),
              ),
              onChanged: (value) {
                widget.onDataChanged({
                  ...widget.initialData,
                  'rack': value,
                });
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _boxController,
              decoration: const InputDecoration(
                labelText: 'Box',
                border: OutlineInputBorder(),
              ),
              onChanged: (value) {
                widget.onDataChanged({
                  ...widget.initialData,
                  'box': value,
                });
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _positionController,
              decoration: const InputDecoration(
                labelText: 'Position',
                border: OutlineInputBorder(),
              ),
              onChanged: (value) {
                widget.onDataChanged({
                  ...widget.initialData,
                  'position': value,
                });
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _SubAliquotingStep extends StatelessWidget {
  final WorkflowTask task;
  final GlobalKey<FormState> formKey;
  final Map<String, dynamic> initialData;
  final ValueChanged<Map<String, dynamic>> onDataChanged;

  const _SubAliquotingStep({
    required this.task,
    required this.formKey,
    required this.initialData,
    required this.onDataChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            task.name,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 24),
          const Text('Sub-aliquoting configuration coming soon'),
        ],
      ),
    );
  }
}

class _PoolingStep extends StatelessWidget {
  final WorkflowTask task;
  final GlobalKey<FormState> formKey;
  final Map<String, dynamic> initialData;
  final ValueChanged<Map<String, dynamic>> onDataChanged;

  const _PoolingStep({
    required this.task,
    required this.formKey,
    required this.initialData,
    required this.onDataChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            task.name,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 24),
          const Text('Pooling configuration coming soon'),
        ],
      ),
    );
  }
}

class _ReviewStep extends StatelessWidget {
  final WorkflowExecution execution;
  final WorkflowTemplate template;
  final Map<String, dynamic> stepData;

  const _ReviewStep({
    required this.execution,
    required this.template,
    required this.stepData,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Review & Confirm'),
        backgroundColor: Colors.blue.shade900,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Workflow Summary',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Template: ${template.name}'),
                          const SizedBox(height: 8),
                          Text('Execution ID: ${execution.executionId}'),
                          const SizedBox(height: 8),
                          Text(
                            'Aliquots: ${execution.aliquotIds.length}',
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Steps Completed:',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...template.tasks.asMap().entries.map((entry) {
                    final stepNum = entry.key;
                    final task = entry.value;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: const Icon(Icons.check_circle, color: Colors.green),
                        title: Text('${stepNum + 1}. ${task.name}'),
                        subtitle: stepData['step_$stepNum'] != null
                            ? Text('Data captured')
                            : null,
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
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
                onPressed: () => _processWorkflow(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: const Text('Process Workflow'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _processWorkflow(BuildContext context) async {
    final provider = context.read<WorkflowProvider>();
    final success = await provider.completeExecution(
      execution.id!.toString(),
      {'completed_at': DateTime.now().toIso8601String()},
    );

    if (success && context.mounted) {
      context.push('/workflow/complete/${execution.id}');
    }
  }
}
