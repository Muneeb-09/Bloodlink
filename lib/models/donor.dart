import 'package:cloud_firestore/cloud_firestore.dart';

class Donor {
  final String id;
  final String userId;
  final String name;
  final String bloodGroup;
  final String phone;
  final String location;
  final bool available;
  final DateTime? lastDonation;
  final int donationCount;
  final DateTime? createdAt;

  const Donor({
    required this.id,
    required this.userId,
    required this.name,
    required this.bloodGroup,
    required this.phone,
    required this.location,
    required this.available,
    required this.lastDonation,
    required this.donationCount,
    required this.createdAt,
  });

  factory Donor.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};

    return Donor(
      id: doc.id,
      userId: data['userId'] as String? ?? '',
      name: data['name'] as String? ?? '',
      bloodGroup: data['bloodGroup'] as String? ?? '',
      phone: data['phone'] as String? ?? '',
      location: data['location'] as String? ?? '',
      available: data['available'] as bool? ?? true,
      lastDonation: (data['lastDonation'] as Timestamp?)?.toDate(),
      donationCount: (data['donationCount'] as num?)?.toInt() ?? 0,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'name': name,
      'bloodGroup': bloodGroup,
      'phone': phone,
      'location': location,
      'available': available,
      'lastDonation':
      lastDonation == null ? null : Timestamp.fromDate(lastDonation!),
      'donationCount': donationCount,
      'createdAt':
      createdAt == null ? FieldValue.serverTimestamp() : Timestamp.fromDate(createdAt!),
    };
  }
}