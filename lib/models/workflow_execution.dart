enum WorkflowExecutionStatus {
  pending,
  inProgress,
  completed,
  cancelled,
  failed,
}

class WorkflowExecution {
  final dynamic id; // Can be int or String (MongoDB ObjectId)
  final dynamic templateId; // Can be int or String
  final String executionId;
  final WorkflowExecutionStatus status;
  final dynamic userId; // Can be int or String
  final String? userName;
  final List<dynamic> aliquotIds; // Can be List<int> or List<String>
  final int currentStep;
  final Map<String, dynamic>? data;
  final Map<String, dynamic>? results;
  final DateTime createdAt;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final String? errorMessage;

  WorkflowExecution({
    this.id,
    required this.templateId,
    required this.executionId,
    this.status = WorkflowExecutionStatus.pending,
    this.userId,
    this.userName,
    required this.aliquotIds,
    this.currentStep = 0,
    this.data,
    this.results,
    required this.createdAt,
    this.startedAt,
    this.completedAt,
    this.errorMessage,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'template_id': templateId,
      'execution_id': executionId,
      'status': status.name,
      'user_id': userId,
      'user_name': userName,
      'aliquot_ids': aliquotIds.join(','),
      'current_step': currentStep,
      'data': data != null ? data.toString() : null,
      'results': results != null ? results.toString() : null,
      'created_at': createdAt.toIso8601String(),
      'started_at': startedAt?.toIso8601String(),
      'completed_at': completedAt?.toIso8601String(),
      'error_message': errorMessage,
    };
  }

  factory WorkflowExecution.fromMap(Map<String, dynamic> map) {
    return WorkflowExecution(
      id: map['id'] as int?,
      templateId: map['template_id'] as int,
      executionId: map['execution_id'] as String,
      status: WorkflowExecutionStatus.values.firstWhere(
        (e) => e.name == map['status'],
        orElse: () => WorkflowExecutionStatus.pending,
      ),
      userId: map['user_id'] as int?,
      userName: map['user_name'] as String?,
      aliquotIds: (map['aliquot_ids'] as String? ?? '')
          .split(',')
          .where((s) => s.isNotEmpty)
          .map((s) => int.parse(s))
          .toList(),
      currentStep: map['current_step'] as int? ?? 0,
      data: map['data'] != null ? {} : null, // Simplified
      results: map['results'] != null ? {} : null, // Simplified
      createdAt: DateTime.parse(map['created_at'] as String),
      startedAt: map['started_at'] != null
          ? DateTime.parse(map['started_at'] as String)
          : null,
      completedAt: map['completed_at'] != null
          ? DateTime.parse(map['completed_at'] as String)
          : null,
      errorMessage: map['error_message'] as String?,
    );
  }

  String get statusDisplay {
    switch (status) {
      case WorkflowExecutionStatus.pending:
        return 'Pending';
      case WorkflowExecutionStatus.inProgress:
        return 'In Progress';
      case WorkflowExecutionStatus.completed:
        return 'Completed';
      case WorkflowExecutionStatus.cancelled:
        return 'Cancelled';
      case WorkflowExecutionStatus.failed:
        return 'Failed';
    }
  }
}
