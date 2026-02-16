class Aliquot {
  final dynamic id; // Can be int or String (MongoDB ObjectId)
  final dynamic sampleId; // Can be int or String
  final String aliquotId;
  final double? volume;
  final String? volumeUnit;
  final String? freezer;
  final String? rack;
  final String? box;
  final String? position;
  final String status;
  final String? notes;
  final DateTime createdAt;
  final DateTime? updatedAt;

  Aliquot({
    this.id,
    required this.sampleId,
    required this.aliquotId,
    this.volume,
    this.volumeUnit,
    this.freezer,
    this.rack,
    this.box,
    this.position,
    this.status = 'available',
    this.notes,
    required this.createdAt,
    this.updatedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'sample_id': sampleId,
      'aliquot_id': aliquotId,
      'volume': volume,
      'volume_unit': volumeUnit,
      'freezer': freezer,
      'rack': rack,
      'box': box,
      'position': position,
      'status': status,
      'notes': notes,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
    };
  }

  factory Aliquot.fromMap(Map<String, dynamic> map) {
    return Aliquot(
      id: map['id'] as int?,
      sampleId: map['sample_id'] as int,
      aliquotId: map['aliquot_id'] as String,
      volume: map['volume'] != null ? (map['volume'] as num).toDouble() : null,
      volumeUnit: map['volume_unit'] as String?,
      freezer: map['freezer'] as String?,
      rack: map['rack'] as String?,
      box: map['box'] as String?,
      position: map['position'] as String?,
      status: map['status'] as String? ?? 'available',
      notes: map['notes'] as String?,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: map['updated_at'] != null
          ? DateTime.parse(map['updated_at'] as String)
          : null,
    );
  }

  String get location {
    if (freezer == null) return 'Not stored';
    final parts = [freezer, rack, box, position].where((p) => p != null).toList();
    return parts.join(' / ');
  }

  Aliquot copyWith({
    int? id,
    int? sampleId,
    String? aliquotId,
    double? volume,
    String? volumeUnit,
    String? freezer,
    String? rack,
    String? box,
    String? position,
    String? status,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Aliquot(
      id: id ?? this.id,
      sampleId: sampleId ?? this.sampleId,
      aliquotId: aliquotId ?? this.aliquotId,
      volume: volume ?? this.volume,
      volumeUnit: volumeUnit ?? this.volumeUnit,
      freezer: freezer ?? this.freezer,
      rack: rack ?? this.rack,
      box: box ?? this.box,
      position: position ?? this.position,
      status: status ?? this.status,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
