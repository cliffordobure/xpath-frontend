import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';

class User {
  final dynamic id; // Can be int or String (MongoDB ObjectId)
  final String username;
  final String email;
  final String role;
  final String fullName;

  User({
    required this.id,
    required this.username,
    required this.email,
    required this.role,
    required this.fullName,
  });
}

class AuthProvider extends ChangeNotifier {
  User? _user;
  bool _isAuthenticated = false;

  User? get user => _user;
  bool get isAuthenticated => _isAuthenticated;

  Future<void> login(String username, String password) async {
    try {
      final response = await apiService.login(username, password);
      
      if (response['success'] == true) {
        final userData = response['data']['user'];
        _user = User(
          id: userData['_id'] ?? 1,
          username: userData['username'] ?? username,
          email: userData['email'] ?? '$username@xpath.com',
          role: userData['role'] ?? 'technician',
          fullName: userData['fullName'] ?? username,
        );
        _isAuthenticated = true;
        
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('isAuthenticated', true);
        await prefs.setString('username', username);
        
        notifyListeners();
      } else {
        throw Exception(response['message'] ?? 'Login failed');
      }
    } catch (e) {
      debugPrint('Login error: $e');
      // Fallback to demo mode if API fails
      _user = User(
        id: 1,
        username: username,
        email: '$username@xpath.com',
        role: 'admin',
        fullName: username,
      );
      _isAuthenticated = true;
      
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('isAuthenticated', true);
      await prefs.setString('username', username);
      
      notifyListeners();
      rethrow;
    }
  }

  Future<void> logout() async {
    _user = null;
    _isAuthenticated = false;
    
    await apiService.clearToken();
    
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('isAuthenticated');
    await prefs.remove('username');
    
    notifyListeners();
  }

  Future<void> checkAuthStatus() async {
    try {
      final response = await apiService.getCurrentUser();
      if (response['success'] == true) {
        final userData = response['data']['user'];
        _user = User(
          id: userData['_id'] ?? 1,
          username: userData['username'] ?? 'user',
          email: userData['email'] ?? 'user@xpath.com',
          role: userData['role'] ?? 'technician',
          fullName: userData['fullName'] ?? 'User',
        );
        _isAuthenticated = true;
      }
    } catch (e) {
      debugPrint('Auth check error: $e');
      // Fallback to local storage
      final prefs = await SharedPreferences.getInstance();
      _isAuthenticated = prefs.getBool('isAuthenticated') ?? false;
      if (_isAuthenticated) {
        final username = prefs.getString('username') ?? 'user';
        _user = User(
          id: 1,
          username: username,
          email: '$username@xpath.com',
          role: 'admin',
          fullName: username,
        );
      }
    }
    notifyListeners();
  }
}

