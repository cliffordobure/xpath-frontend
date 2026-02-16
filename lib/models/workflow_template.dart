enum WorkflowType {
  checkIn,
  checkOut,
  subAliquoting,
  pooling,
  shipping,
  qualityControl,
  transfer,
}

enum TaskType {
  dataEntry,
  qcScan,
  positionChange,
  subAliquoting,
  pooling,
  review,
}

class WorkflowTask {
  final dynamic id; // Can be int or String (MongoDB ObjectId)
  final String name;
  final TaskType type;
  final int order;
  final bool required;
  final Map<String, dynamic>? config;
  final String? description;

  WorkflowTask({
    this.id,
    required this.name,
    required this.type,
    required this.order,
    this.required = true,
    this.config,
    this.description,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'type': type.name,
      'order': order,
      'required': required ? 1 : 0,
      'config': config != null ? config.toString() : null,
      'description': description,
    };
  }

  factory WorkflowTask.fromMap(Map<String, dynamic> map) {
    return WorkflowTask(
      id: map['id'] as int?,
      name: map['name'] as String,
      type: TaskType.values.firstWhere(
        (e) => e.name == map['type'],
        orElse: () => TaskType.dataEntry,
      ),
      order: map['order'] as int,
      required: (map['required'] as int? ?? 1) == 1,
      config: map['config'] != null ? {} : null, // Simplified
      description: map['description'] as String?,
    );
  }
}

class WorkflowTemplate {
  final dynamic id; // Can be int or String (MongoDB ObjectId)
  final String name;
  final WorkflowType type;
  final String? description;
  final List<WorkflowTask> tasks;
  final String? userGroup;
  final bool active;
  final DateTime createdAt;
  final DateTime? updatedAt;

  WorkflowTemplate({
    this.id,
    required this.name,
    required this.type,
    this.description,
    required this.tasks,
    this.userGroup,
    this.active = true,
    required this.createdAt,
    this.updatedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'type': type.name,
      'description': description,
      'user_group': userGroup,
      'active': active ? 1 : 0,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
    };
  }

  factory WorkflowTemplate.fromMap(Map<String, dynamic> map) {
    return WorkflowTemplate(
      id: map['id'] as int?,
      name: map['name'] as String,
      type: WorkflowType.values.firstWhere(
        (e) => e.name == map['type'],
        orElse: () => WorkflowType.checkIn,
      ),
      description: map['description'] as String?,
      tasks: [], // Will be loaded separately
      userGroup: map['user_group'] as String?,
      active: (map['active'] as int? ?? 1) == 1,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: map['updated_at'] != null
          ? DateTime.parse(map['updated_at'] as String)
          : null,
    );
  }

  String get displayName {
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
