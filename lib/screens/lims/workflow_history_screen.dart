import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../providers/workflow_provider.dart';
import '../../models/workflow_execution.dart';

class WorkflowHistoryScreen extends StatefulWidget {
  const WorkflowHistoryScreen({super.key});

  @override
  State<WorkflowHistoryScreen> createState() => _WorkflowHistoryScreenState();
}

class _WorkflowHistoryScreenState extends State<WorkflowHistoryScreen> {
  String? _filterStatus;
  String? _filterUser;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<WorkflowProvider>().loadExecutions();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WorkflowProvider>();
    var executions = provider.executions;

    if (_filterStatus != null) {
      executions = executions
          .where((e) => e.status.name == _filterStatus)
          .toList();
    }

    if (_filterUser != null) {
      executions = executions
          .where((e) => e.userName == _filterUser)
          .toList();
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Workflow History'),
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
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              provider.loadExecutions();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Filters
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.white,
            child: Row(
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
                      ...WorkflowExecutionStatus.values.map((status) {
                        return DropdownMenuItem(
                          value: status.name,
                          child: Text(status.name),
                        );
                      }),
                    ],
                    value: _filterStatus,
                    onChanged: (value) {
                      setState(() {
                        _filterStatus = value;
                      });
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    decoration: InputDecoration(
                      labelText: 'User',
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
                        child: Text('All Users'),
                      ),
                      ...provider.executions
                          .map((e) => e.userName)
                          .where((u) => u != null)
                          .toSet()
                          .map((user) => DropdownMenuItem(
                                value: user,
                                child: Text(user!),
                              )),
                    ],
                    value: _filterUser,
                    onChanged: (value) {
                      setState(() {
                        _filterUser = value;
                      });
                    },
                  ),
                ),
              ],
            ),
          ),
          // Executions List
          Expanded(
            child: provider.isLoading
                ? const Center(child: CircularProgressIndicator())
                : executions.isEmpty
                    ? _EmptyState()
                    : ListView.builder(
                        itemCount: executions.length,
                        itemBuilder: (context, index) {
                          final execution = executions[index];
                          return _ExecutionListItem(execution: execution);
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

class _ExecutionListItem extends StatelessWidget {
  final WorkflowExecution execution;

  const _ExecutionListItem({required this.execution});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: InkWell(
        onTap: () {
          // TODO: Show execution details
          showDialog(
            context: context,
            builder: (context) => _ExecutionDetailsDialog(execution: execution),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          execution.executionId,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${execution.aliquotIds.length} aliquot${execution.aliquotIds.length != 1 ? 's' : ''}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: _getStatusColor(execution.status).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      execution.statusDisplay,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: _getStatusColor(execution.status),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(Icons.person, size: 16, color: Colors.grey.shade600),
                  const SizedBox(width: 4),
                  Text(
                    execution.userName ?? 'Unknown',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Icon(Icons.access_time, size: 16, color: Colors.grey.shade600),
                  const SizedBox(width: 4),
                  Text(
                    _formatDate(execution.createdAt),
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _getStatusColor(WorkflowExecutionStatus status) {
    switch (status) {
      case WorkflowExecutionStatus.completed:
        return Colors.green;
      case WorkflowExecutionStatus.inProgress:
        return Colors.blue;
      case WorkflowExecutionStatus.pending:
        return Colors.orange;
      case WorkflowExecutionStatus.cancelled:
        return Colors.grey;
      case WorkflowExecutionStatus.failed:
        return Colors.red;
    }
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inDays == 0) {
      return 'Today ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
    } else if (difference.inDays == 1) {
      return 'Yesterday';
    } else if (difference.inDays < 7) {
      return '${difference.inDays} days ago';
    } else {
      return '${date.day}/${date.month}/${date.year}';
    }
  }
}

class _ExecutionDetailsDialog extends StatelessWidget {
  final WorkflowExecution execution;

  const _ExecutionDetailsDialog({required this.execution});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Execution Details'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _DetailRow(label: 'Execution ID', value: execution.executionId),
            _DetailRow(label: 'Status', value: execution.statusDisplay),
            _DetailRow(
              label: 'User',
              value: execution.userName ?? 'Unknown',
            ),
            _DetailRow(
              label: 'Aliquots',
              value: execution.aliquotIds.length.toString(),
            ),
            _DetailRow(
              label: 'Created',
              value: execution.createdAt.toString(),
            ),
            if (execution.completedAt != null)
              _DetailRow(
                label: 'Completed',
                value: execution.completedAt!.toString(),
              ),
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

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              '$label:',
              style: TextStyle(
                fontWeight: FontWeight.w500,
                color: Colors.grey.shade700,
              ),
            ),
          ),
          Expanded(
            child: Text(value),
          ),
        ],
      ),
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
            Icons.history,
            size: 64,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 16),
          Text(
            'No workflow executions',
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
