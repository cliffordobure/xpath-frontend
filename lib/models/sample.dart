class Sample {
  final dynamic id; // Can be int or String (MongoDB ObjectId)
  final String sampleId;
  final String sampleType;
  final String? patientId;
  final String? collectionDate;
  final String? receivedDate;
  final String status;
  final String? notes;
  final DateTime createdAt;
  final DateTime? updatedAt;

  Sample({
    this.id,
    required this.sampleId,
    required this.sampleType,
    this.patientId,
    this.collectionDate,
    this.receivedDate,
    this.status = 'active',
    this.notes,
    required this.createdAt,
    this.updatedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'sample_id': sampleId,
      'sample_type': sampleType,
      'patient_id': patientId,
      'collection_date': collectionDate,
      'received_date': receivedDate,
      'status': status,
      'notes': notes,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
    };
  }

  factory Sample.fromMap(Map<String, dynamic> map) {
    return Sample(
      id: map['id'] as int?,
      sampleId: map['sample_id'] as String,
      sampleType: map['sample_type'] as String,
      patientId: map['patient_id'] as String?,
      collectionDate: map['collection_date'] as String?,
      receivedDate: map['received_date'] as String?,
      status: map['status'] as String? ?? 'active',
      notes: map['notes'] as String?,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: map['updated_at'] != null
          ? DateTime.parse(map['updated_at'] as String)
          : null,
    );
  }

  Sample copyWith({
    int? id,
    String? sampleId,
    String? sampleType,
    String? patientId,
    String? collectionDate,
    String? receivedDate,
    String? status,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Sample(
      id: id ?? this.id,
      sampleId: sampleId ?? this.sampleId,
      sampleType: sampleType ?? this.sampleType,
      patientId: patientId ?? this.patientId,
      collectionDate: collectionDate ?? this.collectionDate,
      receivedDate: receivedDate ?? this.receivedDate,
      status: status ?? this.status,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
