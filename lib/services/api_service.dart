import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  static const String baseUrl = 'https://xpath-2fko.onrender.com/api';
  String? _token;

  // Get stored token
  Future<String?> getToken() async {
    if (_token != null) return _token;
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('auth_token');
    return _token;
  }

  // Save token
  Future<void> saveToken(String token) async {
    _token = token;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('auth_token', token);
  }

  // Clear token
  Future<void> clearToken() async {
    _token = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_token');
  }

  // Get headers with authentication
  Future<Map<String, String>> getHeaders() async {
    final token = await getToken();
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  // Handle API response
  Map<String, dynamic> _handleResponse(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return json.decode(response.body);
    } else {
      final error = json.decode(response.body);
      throw Exception(error['message'] ?? 'API request failed');
    }
  }

  // ============ AUTHENTICATION ============

  Future<Map<String, dynamic>> login(String username, String password) async {
    final response = await http.post(
      Uri.parse('$baseUrl/auth/login'),
      headers: {'Content-Type': 'application/json'},
      body: json.encode({
        'username': username,
        'password': password,
      }),
    );

    final data = _handleResponse(response);
    if (data['success'] == true && data['data']['token'] != null) {
      await saveToken(data['data']['token']);
    }
    return data;
  }

  Future<Map<String, dynamic>> register({
    required String username,
    required String email,
    required String password,
    required String fullName,
    String role = 'technician',
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/auth/register'),
      headers: {'Content-Type': 'application/json'},
      body: json.encode({
        'username': username,
        'email': email,
        'password': password,
        'fullName': fullName,
        'role': role,
      }),
    );

    final data = _handleResponse(response);
    if (data['success'] == true && data['data']['token'] != null) {
      await saveToken(data['data']['token']);
    }
    return data;
  }

  Future<Map<String, dynamic>> getCurrentUser() async {
    final response = await http.get(
      Uri.parse('$baseUrl/auth/me'),
      headers: await getHeaders(),
    );
    return _handleResponse(response);
  }

  // ============ USER MANAGEMENT (Admin Only) ============

  Future<List<dynamic>> getUsers({
    int page = 1,
    int limit = 20,
    String? search,
    String? role,
  }) async {
    final queryParams = <String, String>{
      'page': page.toString(),
      'limit': limit.toString(),
    };
    if (search != null && search.isNotEmpty) queryParams['search'] = search;
    if (role != null && role.isNotEmpty) queryParams['role'] = role;

    final uri = Uri.parse('$baseUrl/users').replace(queryParameters: queryParams);
    final response = await http.get(uri, headers: await getHeaders());

    final data = _handleResponse(response);
    return data['data']['users'] ?? [];
  }

  Future<Map<String, dynamic>> getUser(String id) async {
    final response = await http.get(
      Uri.parse('$baseUrl/users/$id'),
      headers: await getHeaders(),
    );
    return _handleResponse(response);
  }

  Future<Map<String, dynamic>> createUser({
    required String username,
    required String email,
    required String password,
    required String fullName,
    required String role,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/users'),
      headers: await getHeaders(),
      body: json.encode({
        'username': username,
        'email': email,
        'password': password,
        'fullName': fullName,
        'role': role,
      }),
    );
    return _handleResponse(response);
  }

  Future<Map<String, dynamic>> updateUser(
    String id,
    Map<String, dynamic> updates,
  ) async {
    final response = await http.put(
      Uri.parse('$baseUrl/users/$id'),
      headers: await getHeaders(),
      body: json.encode(updates),
    );
    return _handleResponse(response);
  }

  Future<void> deleteUser(String id) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/users/$id'),
      headers: await getHeaders(),
    );
    _handleResponse(response);
  }

  Future<void> activateUser(String id, bool isActive) async {
    final response = await http.put(
      Uri.parse('$baseUrl/users/$id/status'),
      headers: await getHeaders(),
      body: json.encode({'isActive': isActive}),
    );
    _handleResponse(response);
  }

  // ============ SAMPLES ============

  Future<List<dynamic>> getSamples({
    int page = 1,
    int limit = 20,
    String? search,
    String? status,
    String? sampleType,
  }) async {
    final queryParams = <String, String>{
      'page': page.toString(),
      'limit': limit.toString(),
    };
    if (search != null && search.isNotEmpty) queryParams['search'] = search;
    if (status != null && status.isNotEmpty) queryParams['status'] = status;
    if (sampleType != null && sampleType.isNotEmpty) {
      queryParams['sampleType'] = sampleType;
    }

    final uri = Uri.parse('$baseUrl/samples').replace(queryParameters: queryParams);
    final response = await http.get(uri, headers: await getHeaders());

    final data = _handleResponse(response);
    return data['data']['samples'] ?? [];
  }

  Future<Map<String, dynamic>> getSample(String id) async {
    final response = await http.get(
      Uri.parse('$baseUrl/samples/$id'),
      headers: await getHeaders(),
    );
    return _handleResponse(response);
  }

  Future<Map<String, dynamic>> createSample(Map<String, dynamic> sampleData) async {
    final response = await http.post(
      Uri.parse('$baseUrl/samples'),
      headers: await getHeaders(),
      body: json.encode(sampleData),
    );
    return _handleResponse(response);
  }

  Future<Map<String, dynamic>> updateSample(String id, Map<String, dynamic> updates) async {
    final response = await http.put(
      Uri.parse('$baseUrl/samples/$id'),
      headers: await getHeaders(),
      body: json.encode(updates),
    );
    return _handleResponse(response);
  }

  Future<void> deleteSample(String id) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/samples/$id'),
      headers: await getHeaders(),
    );
    _handleResponse(response);
  }

  // ============ ALIQUOTS ============

  Future<List<dynamic>> getAliquots({
    int page = 1,
    int limit = 20,
    String? search,
    String? status,
    String? sampleId,
    String? freezer,
  }) async {
    final queryParams = <String, String>{
      'page': page.toString(),
      'limit': limit.toString(),
    };
    if (search != null && search.isNotEmpty) queryParams['search'] = search;
    if (status != null && status.isNotEmpty) queryParams['status'] = status;
    if (sampleId != null && sampleId.isNotEmpty) {
      queryParams['sampleId'] = sampleId;
    }
    if (freezer != null && freezer.isNotEmpty) queryParams['freezer'] = freezer;

    final uri = Uri.parse('$baseUrl/aliquots').replace(queryParameters: queryParams);
    final response = await http.get(uri, headers: await getHeaders());

    final data = _handleResponse(response);
    return data['data']['aliquots'] ?? [];
  }

  Future<Map<String, dynamic>> getAliquot(String id) async {
    final response = await http.get(
      Uri.parse('$baseUrl/aliquots/$id'),
      headers: await getHeaders(),
    );
    return _handleResponse(response);
  }

  Future<Map<String, dynamic>> createAliquot(Map<String, dynamic> aliquotData) async {
    final response = await http.post(
      Uri.parse('$baseUrl/aliquots'),
      headers: await getHeaders(),
      body: json.encode(aliquotData),
    );
    return _handleResponse(response);
  }

  Future<Map<String, dynamic>> updateAliquot(String id, Map<String, dynamic> updates) async {
    final response = await http.put(
      Uri.parse('$baseUrl/aliquots/$id'),
      headers: await getHeaders(),
      body: json.encode(updates),
    );
    return _handleResponse(response);
  }

  Future<List<dynamic>> getAliquotsBySample(String sampleId) async {
    final response = await http.get(
      Uri.parse('$baseUrl/aliquots/sample/$sampleId'),
      headers: await getHeaders(),
    );
    final data = _handleResponse(response);
    return data['data']['aliquots'] ?? [];
  }

  // ============ WORKFLOW TEMPLATES ============

  Future<List<dynamic>> getWorkflowTemplates({
    String? type,
    bool? active,
  }) async {
    final queryParams = <String, String>{};
    if (type != null && type.isNotEmpty) queryParams['type'] = type;
    if (active != null) queryParams['active'] = active.toString();

    final uri = Uri.parse('$baseUrl/workflows/templates')
        .replace(queryParameters: queryParams);
    final response = await http.get(uri, headers: await getHeaders());

    final data = _handleResponse(response);
    
    // Handle different response structures
    try {
      if (data['data'] != null) {
        if (data['data'] is Map<String, dynamic>) {
          final dataMap = data['data'] as Map<String, dynamic>;
          if (dataMap['templates'] != null && dataMap['templates'] is List) {
            return dataMap['templates'] as List<dynamic>;
          }
        } else if (data['data'] is List) {
          // Sometimes data is directly a list
          return data['data'] as List<dynamic>;
        }
      }
      
      // Fallback: check if templates is at root level
      if (data['templates'] != null && data['templates'] is List) {
        return data['templates'] as List<dynamic>;
      }
      
      // If nothing found, return empty list
      return [];
    } catch (e) {
      print('Error parsing workflow templates response: $e');
      print('Response data: $data');
      return [];
    }
  }

  Future<Map<String, dynamic>> getWorkflowTemplate(String id) async {
    final response = await http.get(
      Uri.parse('$baseUrl/workflows/templates/$id'),
      headers: await getHeaders(),
    );
    return _handleResponse(response);
  }

  Future<Map<String, dynamic>> createWorkflowTemplate(
      Map<String, dynamic> templateData) async {
    final response = await http.post(
      Uri.parse('$baseUrl/workflows/templates'),
      headers: await getHeaders(),
      body: json.encode(templateData),
    );
    return _handleResponse(response);
  }

  Future<Map<String, dynamic>> updateWorkflowTemplate(
    String id,
    Map<String, dynamic> updates,
  ) async {
    final response = await http.put(
      Uri.parse('$baseUrl/workflows/templates/$id'),
      headers: await getHeaders(),
      body: json.encode(updates),
    );
    return _handleResponse(response);
  }

  Future<void> deleteWorkflowTemplate(String id) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/workflows/templates/$id'),
      headers: await getHeaders(),
    );
    _handleResponse(response);
  }

  // ============ WORKFLOW EXECUTIONS ============

  Future<List<dynamic>> getWorkflowExecutions({
    int page = 1,
    int limit = 20,
    String? status,
    String? userId,
    String? templateId,
  }) async {
    final queryParams = <String, String>{
      'page': page.toString(),
      'limit': limit.toString(),
    };
    if (status != null && status.isNotEmpty) queryParams['status'] = status;
    if (userId != null && userId.isNotEmpty) queryParams['userId'] = userId;
    if (templateId != null && templateId.isNotEmpty) {
      queryParams['templateId'] = templateId;
    }

    final uri = Uri.parse('$baseUrl/workflows/executions')
        .replace(queryParameters: queryParams);
    final response = await http.get(uri, headers: await getHeaders());

    final data = _handleResponse(response);
    return data['data']['executions'] ?? [];
  }

  Future<Map<String, dynamic>> getWorkflowExecution(String id) async {
    final response = await http.get(
      Uri.parse('$baseUrl/workflows/executions/$id'),
      headers: await getHeaders(),
    );
    return _handleResponse(response);
  }

  Future<Map<String, dynamic>> startExecution({
    required String templateId,
    required List<String> aliquotIds,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/workflows/executions'),
      headers: await getHeaders(),
      body: json.encode({
        'templateId': templateId,
        'aliquotIds': aliquotIds,
      }),
    );
    return _handleResponse(response);
  }

  Future<Map<String, dynamic>> updateExecutionStep({
    required String executionId,
    required int step,
    required Map<String, dynamic> stepData,
  }) async {
    final response = await http.put(
      Uri.parse('$baseUrl/workflows/executions/$executionId/step'),
      headers: await getHeaders(),
      body: json.encode({
        'step': step,
        'stepData': stepData,
      }),
    );
    return _handleResponse(response);
  }

  Future<Map<String, dynamic>> completeExecution({
    required String executionId,
    Map<String, dynamic>? results,
  }) async {
    final response = await http.put(
      Uri.parse('$baseUrl/workflows/executions/$executionId/complete'),
      headers: await getHeaders(),
      body: json.encode({
        'results': results ?? {},
      }),
    );
    return _handleResponse(response);
  }

  Future<void> cancelExecution(String executionId) async {
    final response = await http.put(
      Uri.parse('$baseUrl/workflows/executions/$executionId/cancel'),
      headers: await getHeaders(),
    );
    _handleResponse(response);
  }
}

// Singleton instance
final apiService = ApiService();
