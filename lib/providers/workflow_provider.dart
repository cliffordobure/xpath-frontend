import 'package:flutter/foundation.dart';
import '../services/api_service.dart';
import '../models/workflow_template.dart';
import '../models/workflow_execution.dart';

class WorkflowProvider extends ChangeNotifier {
  List<WorkflowTemplate> _templates = [];
  List<WorkflowExecution> _executions = [];
  WorkflowExecution? _currentExecution;
  bool _isLoading = false;

  List<WorkflowTemplate> get templates => _templates;
  List<WorkflowExecution> get executions => _executions;
  WorkflowExecution? get currentExecution => _currentExecution;
  bool get isLoading => _isLoading;

  Future<void> loadTemplates({bool activeOnly = true}) async {
    _isLoading = true;
    notifyListeners();

    try {
      final data = await apiService.getWorkflowTemplates(
        active: activeOnly ? true : null,
      );
      
      // Safely convert each item
      _templates = data.map((item) {
        try {
          if (item is Map<String, dynamic>) {
            return _templateFromApi(item);
          } else if (item is Map) {
            return _templateFromApi(Map<String, dynamic>.from(item));
          } else {
            debugPrint('Unexpected template item type: ${item.runtimeType}');
            return null;
          }
        } catch (e, stackTrace) {
          debugPrint('Error parsing template item: $e');
          debugPrint('Item data: $item');
          debugPrint('Stack trace: $stackTrace');
          return null;
        }
      }).whereType<WorkflowTemplate>().toList();
    } catch (e, stackTrace) {
      debugPrint('Error loading templates: $e');
      debugPrint('Stack trace: $stackTrace');
      _templates = [];
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadExecutions({int? limit}) async {
    _isLoading = true;
    notifyListeners();

    try {
      final data = await apiService.getWorkflowExecutions(
        limit: limit ?? 50,
      );
      _executions = data.map((item) => _executionFromApi(item)).toList();
    } catch (e) {
      debugPrint('Error loading executions: $e');
      _executions = [];
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<WorkflowTemplate?> createTemplate({
    required String name,
    required WorkflowType type,
    String? description,
    String? userGroup,
    required List<WorkflowTask> tasks,
  }) async {
    try {
      final templateData = {
        'name': name,
        'type': type.name,
        if (description != null) 'description': description,
        if (userGroup != null) 'userGroup': userGroup,
        'tasks': tasks.map((task) => {
          'name': task.name,
          'type': task.type.name,
          'order': task.order,
          'required': task.required,
          if (task.config != null) 'config': task.config,
          if (task.description != null) 'description': task.description,
        }).toList(),
      };

      debugPrint('Creating template with data: $templateData');

      final response = await apiService.createWorkflowTemplate(templateData);

      debugPrint('Template creation response: $response');

      if (response['success'] == true) {
        // Handle different response structures
        Map<String, dynamic> templateData;
        if (response['data'] != null) {
          if (response['data'] is Map<String, dynamic>) {
            templateData = response['data'] as Map<String, dynamic>;
          } else if (response['data'] is Map) {
            templateData = Map<String, dynamic>.from(response['data'] as Map);
          } else {
            debugPrint('Unexpected data type: ${response['data'].runtimeType}');
            return null;
          }
        } else {
          // Sometimes the template is directly in the response
          templateData = Map<String, dynamic>.from(response);
          templateData.remove('success');
          templateData.remove('message');
        }

        final template = _templateFromApi(templateData);
        await loadTemplates(activeOnly: false);
        return template;
      } else {
        debugPrint('Template creation failed: ${response['message']}');
        return null;
      }
    } catch (e, stackTrace) {
      debugPrint('Error creating template: $e');
      debugPrint('Stack trace: $stackTrace');
      return null;
    }
  }

  Future<WorkflowExecution?> startExecution({
    required String templateId,
    required List<String> aliquotIds,
    dynamic userId,
    String? userName,
  }) async {
    try {
      final response = await apiService.startExecution(
        templateId: templateId,
        aliquotIds: aliquotIds,
      );

      if (response['success'] == true) {
        final execution = _executionFromApi(response['data']);
        _currentExecution = execution;
        await loadExecutions();
        notifyListeners();
        return execution;
      }
      return null;
    } catch (e) {
      debugPrint('Error starting execution: $e');
      return null;
    }
  }

  Future<bool> updateExecutionStep(
      String executionId, int step, Map<String, dynamic>? stepData) async {
    try {
      final response = await apiService.updateExecutionStep(
        executionId: executionId,
        step: step,
        stepData: stepData ?? {},
      );

      if (response['success'] == true) {
        _currentExecution = _executionFromApi(response['data']);
        notifyListeners();
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('Error updating execution step: $e');
      return false;
    }
  }

  Future<bool> completeExecution(
      String executionId, Map<String, dynamic>? results) async {
    try {
      final response = await apiService.completeExecution(
        executionId: executionId,
        results: results,
      );

      if (response['success'] == true) {
        _currentExecution = null;
        await loadExecutions();
        notifyListeners();
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('Error completing execution: $e');
      return false;
    }
  }

  Future<bool> cancelExecution(String executionId) async {
    try {
      await apiService.cancelExecution(executionId);
      _currentExecution = null;
      await loadExecutions();
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Error cancelling execution: $e');
      return false;
    }
  }

  void setCurrentExecution(WorkflowExecution? execution) {
    _currentExecution = execution;
    notifyListeners();
  }

  WorkflowTemplate? getTemplateById(String id) {
    try {
      return _templates.firstWhere((t) => t.id?.toString() == id);
    } catch (e) {
      return null;
    }
  }

  List<WorkflowTemplate> getTemplatesByType(WorkflowType type) {
    return _templates.where((t) => t.type == type && t.active).toList();
  }

  // Helper methods to convert API responses to models
  WorkflowTemplate _templateFromApi(Map<String, dynamic> data) {
    final tasks = (data['tasks'] as List<dynamic>?)
            ?.map((task) {
              // Safely convert order to int
              int order = 0;
              if (task['order'] != null) {
                if (task['order'] is int) {
                  order = task['order'] as int;
                } else if (task['order'] is String) {
                  order = int.tryParse(task['order'] as String) ?? 0;
                }
              }

              // Safely convert required to bool
              bool required = true;
              if (task['required'] != null) {
                if (task['required'] is bool) {
                  required = task['required'] as bool;
                } else if (task['required'] is String) {
                  required = (task['required'] as String).toLowerCase() == 'true';
                } else if (task['required'] is int) {
                  required = (task['required'] as int) != 0;
                }
              }

              // Safely get task type
              TaskType taskType = TaskType.dataEntry;
              if (task['type'] != null) {
                try {
                  taskType = TaskType.values.firstWhere(
                    (e) => e.name == task['type'].toString(),
                    orElse: () => TaskType.dataEntry,
                  );
                } catch (e) {
                  debugPrint('Error parsing task type: $e');
                }
              }

              return WorkflowTask(
                id: task['_id']?.toString(),
                name: task['name']?.toString() ?? '',
                type: taskType,
                order: order,
                required: required,
                config: task['config'] is Map<String, dynamic> 
                    ? task['config'] as Map<String, dynamic>
                    : null,
                description: task['description']?.toString(),
              );
            })
            .toList() ??
        [];

    // Safely get workflow type
    WorkflowType workflowType = WorkflowType.checkIn;
    if (data['type'] != null) {
      try {
        workflowType = WorkflowType.values.firstWhere(
          (e) => e.name == data['type'].toString(),
          orElse: () => WorkflowType.checkIn,
        );
      } catch (e) {
        debugPrint('Error parsing workflow type: $e');
      }
    }

    // Safely parse dates
    DateTime createdAt = DateTime.now();
    if (data['createdAt'] != null) {
      try {
        if (data['createdAt'] is String) {
          createdAt = DateTime.parse(data['createdAt'] as String);
        } else if (data['createdAt'] is Map) {
          // Handle MongoDB date format if needed
          createdAt = DateTime.now();
        }
      } catch (e) {
        debugPrint('Error parsing createdAt: $e');
      }
    }

    DateTime? updatedAt;
    if (data['updatedAt'] != null) {
      try {
        if (data['updatedAt'] is String) {
          updatedAt = DateTime.parse(data['updatedAt'] as String);
        }
      } catch (e) {
        debugPrint('Error parsing updatedAt: $e');
      }
    }

    // Safely convert active to bool
    bool active = true;
    if (data['active'] != null) {
      if (data['active'] is bool) {
        active = data['active'] as bool;
      } else if (data['active'] is String) {
        active = (data['active'] as String).toLowerCase() == 'true';
      } else if (data['active'] is int) {
        active = (data['active'] as int) != 0;
      }
    }

    return WorkflowTemplate(
      id: data['_id']?.toString(),
      name: data['name']?.toString() ?? '',
      type: workflowType,
      description: data['description']?.toString(),
      tasks: tasks,
      userGroup: data['userGroup']?.toString(),
      active: active,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  WorkflowExecution _executionFromApi(Map<String, dynamic> data) {
    return WorkflowExecution(
      id: data['_id']?.toString(),
      templateId: data['templateId']?.toString() ?? '',
      executionId: data['executionId'] ?? '',
      status: WorkflowExecutionStatus.values.firstWhere(
        (e) => e.name == data['status'],
        orElse: () => WorkflowExecutionStatus.pending,
      ),
      userId: data['userId']?.toString(),
      userName: data['userName'],
      aliquotIds: (data['aliquotIds'] as List<dynamic>?)
              ?.map((id) => id.toString())
              .toList() ??
          [],
      currentStep: data['currentStep'] ?? 0,
      data: data['data'],
      results: data['results'],
      createdAt: data['createdAt'] != null
          ? DateTime.parse(data['createdAt'])
          : DateTime.now(),
      startedAt: data['startedAt'] != null
          ? DateTime.parse(data['startedAt'])
          : null,
      completedAt: data['completedAt'] != null
          ? DateTime.parse(data['completedAt'])
          : null,
      errorMessage: data['errorMessage'],
    );
  }
}
