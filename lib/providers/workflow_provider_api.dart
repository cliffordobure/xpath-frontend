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
      _templates = data.map((item) => _templateFromApi(item)).toList();
    } catch (e) {
      debugPrint('Error loading templates: $e');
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
      final response = await apiService.createWorkflowTemplate({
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
      });

      if (response['success'] == true) {
        final template = _templateFromApi(response['data']);
        await loadTemplates(activeOnly: false);
        return template;
      }
      return null;
    } catch (e) {
      debugPrint('Error creating template: $e');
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
            ?.map((task) => WorkflowTask(
                  id: task['_id']?.toString(),
                  name: task['name'] ?? '',
                  type: TaskType.values.firstWhere(
                    (e) => e.name == task['type'],
                    orElse: () => TaskType.dataEntry,
                  ),
                  order: task['order'] ?? 0,
                  required: task['required'] ?? true,
                  config: task['config'],
                  description: task['description'],
                ))
            .toList() ??
        [];

    return WorkflowTemplate(
      id: data['_id']?.toString(),
      name: data['name'] ?? '',
      type: WorkflowType.values.firstWhere(
        (e) => e.name == data['type'],
        orElse: () => WorkflowType.checkIn,
      ),
      description: data['description'],
      tasks: tasks,
      userGroup: data['userGroup'],
      active: data['active'] ?? true,
      createdAt: data['createdAt'] != null
          ? DateTime.parse(data['createdAt'])
          : DateTime.now(),
      updatedAt: data['updatedAt'] != null
          ? DateTime.parse(data['updatedAt'])
          : null,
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
