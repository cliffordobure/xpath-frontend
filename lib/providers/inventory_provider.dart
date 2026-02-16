import 'package:flutter/foundation.dart';
import '../services/api_service.dart';
import '../models/sample.dart';
import '../models/aliquot.dart';

class InventoryProvider extends ChangeNotifier {
  List<Sample> _samples = [];
  List<Aliquot> _aliquots = [];
  List<Aliquot> _selectedAliquots = [];
  bool _isLoading = false;
  String _searchQuery = '';
  String? _filterStatus;

  List<Sample> get samples => _samples;
  List<Aliquot> get aliquots => _aliquots;
  List<Aliquot> get selectedAliquots => _selectedAliquots;
  bool get isLoading => _isLoading;
  String get searchQuery => _searchQuery;
  String? get filterStatus => _filterStatus;

  Future<void> loadSamples() async {
    _isLoading = true;
    notifyListeners();

    try {
      final data = await apiService.getSamples(
        search: _searchQuery.isNotEmpty ? _searchQuery : null,
        status: _filterStatus,
      );
      _samples = data.map((item) => _sampleFromApi(item)).toList();
    } catch (e) {
      debugPrint('Error loading samples: $e');
      _samples = [];
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadAliquots({String? sampleId}) async {
    _isLoading = true;
    notifyListeners();

    try {
      final data = await apiService.getAliquots(
        sampleId: sampleId,
        search: _searchQuery.isNotEmpty ? _searchQuery : null,
        status: _filterStatus,
      );
      _aliquots = data.map((item) => _aliquotFromApi(item)).toList();
    } catch (e) {
      debugPrint('Error loading aliquots: $e');
      _aliquots = [];
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<Sample?> createSample({
    required String sampleId,
    required String sampleType,
    String? patientId,
    String? collectionDate,
    String? receivedDate,
    String? notes,
  }) async {
    try {
      final response = await apiService.createSample({
        'sampleId': sampleId,
        'sampleType': sampleType,
        if (patientId != null) 'patientId': patientId,
        if (collectionDate != null) 'collectionDate': collectionDate,
        if (receivedDate != null) 'receivedDate': receivedDate,
        if (notes != null) 'notes': notes,
      });

      if (response['success'] == true) {
        final sample = _sampleFromApi(response['data']);
        await loadSamples();
        return sample;
      }
      return null;
    } catch (e) {
      debugPrint('Error creating sample: $e');
      return null;
    }
  }

  Future<Aliquot?> createAliquot({
    required dynamic sampleId,
    required String aliquotId,
    double? volume,
    String? volumeUnit,
    String? freezer,
    String? rack,
    String? box,
    String? position,
    String? notes,
  }) async {
    try {
      final response = await apiService.createAliquot({
        'sampleId': sampleId,
        'aliquotId': aliquotId,
        if (volume != null) 'volume': volume,
        if (volumeUnit != null) 'volumeUnit': volumeUnit,
        if (freezer != null) 'freezer': freezer,
        if (rack != null) 'rack': rack,
        if (box != null) 'box': box,
        if (position != null) 'position': position,
        if (notes != null) 'notes': notes,
      });

      if (response['success'] == true) {
        final aliquot = _aliquotFromApi(response['data']);
        await loadAliquots();
        return aliquot;
      }
      return null;
    } catch (e) {
      debugPrint('Error creating aliquot: $e');
      return null;
    }
  }

  Future<bool> updateAliquot(Aliquot aliquot) async {
    try {
      final updates = {
        if (aliquot.freezer != null) 'freezer': aliquot.freezer,
        if (aliquot.rack != null) 'rack': aliquot.rack,
        if (aliquot.box != null) 'box': aliquot.box,
        if (aliquot.position != null) 'position': aliquot.position,
        if (aliquot.status != null) 'status': aliquot.status,
        if (aliquot.notes != null) 'notes': aliquot.notes,
      };

      final response = await apiService.updateAliquot(
        aliquot.id.toString(),
        updates,
      );

      if (response['success'] == true) {
        await loadAliquots();
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('Error updating aliquot: $e');
      return false;
    }
  }

  void toggleAliquotSelection(Aliquot aliquot) {
    if (_selectedAliquots.any((a) => a.id == aliquot.id)) {
      _selectedAliquots.removeWhere((a) => a.id == aliquot.id);
    } else {
      _selectedAliquots.add(aliquot);
    }
    notifyListeners();
  }

  void clearSelection() {
    _selectedAliquots.clear();
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void setFilterStatus(String? status) {
    _filterStatus = status;
    notifyListeners();
  }

  List<Aliquot> get filteredAliquots {
    var filtered = _aliquots;

    if (_searchQuery.isNotEmpty) {
      filtered = filtered.where((a) {
        return a.aliquotId.toLowerCase().contains(_searchQuery.toLowerCase()) ||
            (a.freezer?.toLowerCase().contains(_searchQuery.toLowerCase()) ?? false);
      }).toList();
    }

    if (_filterStatus != null && _filterStatus!.isNotEmpty) {
      filtered = filtered.where((a) => a.status == _filterStatus).toList();
    }

    return filtered;
  }

  Future<Sample?> getSampleById(String id) async {
    try {
      final response = await apiService.getSample(id);
      if (response['success'] == true) {
        return _sampleFromApi(response['data']);
      }
      return null;
    } catch (e) {
      debugPrint('Error getting sample: $e');
      return null;
    }
  }

  Future<List<Aliquot>> getAliquotsBySampleId(String sampleId) async {
    try {
      final data = await apiService.getAliquotsBySample(sampleId);
      return data.map((item) => _aliquotFromApi(item)).toList();
    } catch (e) {
      debugPrint('Error getting aliquots: $e');
      return [];
    }
  }

  // Helper methods to convert API responses to models
  Sample _sampleFromApi(Map<String, dynamic> data) {
    return Sample(
      id: data['_id']?.toString(),
      sampleId: data['sampleId'] ?? '',
      sampleType: data['sampleType'] ?? '',
      patientId: data['patientId'],
      collectionDate: data['collectionDate']?.toString(),
      receivedDate: data['receivedDate']?.toString(),
      status: data['status'] ?? 'active',
      notes: data['notes'],
      createdAt: data['createdAt'] != null
          ? DateTime.parse(data['createdAt'])
          : DateTime.now(),
      updatedAt: data['updatedAt'] != null
          ? DateTime.parse(data['updatedAt'])
          : null,
    );
  }

  Aliquot _aliquotFromApi(Map<String, dynamic> data) {
    return Aliquot(
      id: data['_id']?.toString(),
      sampleId: data['sampleId']?.toString() ?? '',
      aliquotId: data['aliquotId'] ?? '',
      volume: data['volume']?.toDouble(),
      volumeUnit: data['volumeUnit'],
      freezer: data['freezer'],
      rack: data['rack'],
      box: data['box'],
      position: data['position'],
      status: data['status'] ?? 'available',
      notes: data['notes'],
      createdAt: data['createdAt'] != null
          ? DateTime.parse(data['createdAt'])
          : DateTime.now(),
      updatedAt: data['updatedAt'] != null
          ? DateTime.parse(data['updatedAt'])
          : null,
    );
  }
}
