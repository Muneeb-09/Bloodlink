
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/donor.dart';

class DonorService {
DonorService._();

static final DonorService instance = DonorService._();

final FirebaseFirestore _db = FirebaseFirestore.instance;
final FirebaseAuth _auth = FirebaseAuth.instance;

String get uid => _auth.currentUser!.uid;

CollectionReference<Map<String, dynamic>> _donors(String groupId) {
return _db
    .collection('groups')
    .doc(groupId)
    .collection('donors');
}

Future<void> saveDonor({
required String groupId,
required String name,
required String bloodGroup,
required String phone,
required String location,
required bool available,
DateTime? lastDonation,
}) async {
final ref = _donors(groupId).doc(uid);

final existing = await ref.get();
final existingData = existing.data();

int donationCount = 0;

if (existingData != null) {
final value = existingData['donationCount'];

if (value is num) {
donationCount = value.toInt();
}
}

final Map<String, dynamic> data = {
'userId': uid,
'name': name.trim(),
'bloodGroup': bloodGroup,
'phone': phone.trim(),
'location': location.trim(),
'available': available,
'lastDonation': lastDonation == null
? null
    : Timestamp.fromDate(lastDonation),
'donationCount': donationCount,
};

if (existing.exists && existingData != null) {
data['createdAt'] = existingData['createdAt'];
} else {
data['createdAt'] = FieldValue.serverTimestamp();
}

await ref.set(data);
}

Future<Donor?> getMyDonor(String groupId) async {
final doc = await _donors(groupId).doc(uid).get();

if (!doc.exists) {
return null;
}

return Donor.fromDoc(doc);
}

Stream<List<Donor>> watchDonors(String groupId) {
return _donors(groupId).snapshots().map((snapshot) {
final donors = snapshot.docs
    .map((doc) => Donor.fromDoc(doc))
    .toList();

donors.sort(
(a, b) => a.name.toLowerCase().compareTo(
b.name.toLowerCase(),
),
);

return donors;
});
}

Future<void> updateAvailability(
String groupId,
bool available,
) async {
await _donors(groupId).doc(uid).update({
'available': available,
});
}

Future<void> deleteDonor(String groupId) async {
await _donors(groupId).doc(uid).delete();
}
}
