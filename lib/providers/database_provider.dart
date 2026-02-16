import 'package:flutter/foundation.dart';
import '../database/database_helper.dart';

class DatabaseProvider extends ChangeNotifier {
  final DatabaseHelper _db = DatabaseHelper.instance;

  DatabaseHelper get db => _db;

  Future<List<Map<String, dynamic>>> getOrders({String? status}) async {
    String sql = '''SELECT o.*, p.first_name, p.last_name, p.patient_id as patient_identifier
                    FROM orders o
                    LEFT JOIN patients p ON o.patient_id = p.id
                    WHERE 1=1''';
    List<Object?> params = [];

    if (status != null) {
      sql += ' AND o.status = ?';
      params.add(status);
    }

    sql += ' ORDER BY o.order_date DESC LIMIT 100';

    return await _db.rawQuery(sql, params);
  }

  Future<Map<String, dynamic>?> getOrder(int id) async {
    final results = await _db.query('orders', where: 'id = ?', whereArgs: [id]);
    if (results.isEmpty) return null;
    return results.first;
  }

  Future<int> createOrder(Map<String, dynamic> data) async {
    return await _db.insert('orders', data);
  }

  Future<int> updateOrderStatus(int orderId, String newStatus, int userId) async {
    await _db.update(
      'orders',
      {'status': newStatus, 'updated_at': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [orderId],
    );

    // Log workflow event
    await _db.insert('workflow_events', {
      'order_id': orderId,
      'event_type': 'status_change',
      'to_status': newStatus,
      'user_id': userId,
      'timestamp': DateTime.now().toIso8601String(),
    });

    notifyListeners();
    return 1;
  }

  Future<List<Map<String, dynamic>>> searchPatients(String searchTerm) async {
    return await _db.rawQuery(
      '''SELECT * FROM patients 
         WHERE patient_id LIKE ? OR first_name LIKE ? OR last_name LIKE ? OR phone LIKE ?
         ORDER BY last_name, first_name
         LIMIT 50''',
      ['%$searchTerm%', '%$searchTerm%', '%$searchTerm%', '%$searchTerm%'],
    );
  }

  Future<int> createPatient(Map<String, dynamic> data) async {
    return await _db.insert('patients', data);
  }

  Future<String> generateAccessionId() async {
    final year = DateTime.now().year.toString().substring(2);
    final results = await _db.rawQuery(
      'SELECT COUNT(*) as count FROM accessions WHERE accession_id LIKE ?',
      ['XP-$year-%'],
    );
    final count = (results.first['count'] as int? ?? 0) + 1;
    return 'XP-$year-${count.toString().padLeft(6, '0')}';
  }
}

