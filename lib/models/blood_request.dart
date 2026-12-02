import 'package:cloud_firestore/cloud_firestore.dart';

class BloodRequest {
  final String id;
  final String userId;
  final String requesterName;
  final String bloodGroup;
  final int units;
  final String location;
  final String hospital;
  final String note;
  final bool urgent;
  final String status;
  final DateTime? createdAt;

  const BloodRequest({
    required this.id,
    required this.userId,
    required this.requesterName,
    required this.bloodGroup,
    required this.units,
    required this.location,
    required this.hospital,
    required this.note,
    required this.urgent,
    required this.status,
    required this.createdAt,
  });

  factory BloodRequest.fromDoc(
      DocumentSnapshot<Map<String, dynamic>> doc,
      ) {
    final data = doc.data() ?? <String, dynamic>{};

    return BloodRequest(
      id: doc.id,
      userId: data['userId'] as String? ?? '',
      requesterName: data['requesterName'] as String? ?? '',
      bloodGroup: data['bloodGroup'] as String? ?? '',
      units: (data['units'] as num?)?.toInt() ?? 1,
      location: data['location'] as String? ?? '',
      hospital: data['hospital'] as String? ?? '',
      note: data['note'] as String? ?? '',
      urgent: data['urgent'] as bool? ?? false,
      status: data['status'] as String? ?? 'open',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'requesterName': requesterName,
      'bloodGroup': bloodGroup,
      'units': units,
      'location': location,
      'hospital': hospital,
      'note': note,
      'urgent': urgent,
      'status': status,
      'createdAt': createdAt == null
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(createdAt!),
    };
  }
}
