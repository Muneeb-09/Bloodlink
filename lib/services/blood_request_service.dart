
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/blood_request.dart';
import 'blood_compatibility_service.dart';
import 'donation_eligibility_service.dart';

class BloodRequestService {
BloodRequestService._();

static final BloodRequestService instance =
BloodRequestService._();

final FirebaseFirestore _db = FirebaseFirestore.instance;
final FirebaseAuth _auth = FirebaseAuth.instance;

final BloodCompatibilityService _compatibilityService =
BloodCompatibilityService.instance;

final DonationEligibilityService _eligibilityService =
DonationEligibilityService.instance;

/// Supported blood-request statuses.
static const String statusOpen = 'open';
static const String statusDonorContacted = 'donor_contacted';
static const String statusDonationScheduled = 'donation_scheduled';
static const String statusFulfilled = 'fulfilled';
static const String statusCancelled = 'cancelled';

static const List<String> supportedStatuses = [
statusOpen,
statusDonorContacted,
statusDonationScheduled,
statusFulfilled,
statusCancelled,
];

String get uid {
final user = _auth.currentUser;

if (user == null) {
throw StateError(
'You must be logged in to manage blood requests.',
);
}

return user.uid;
}

CollectionReference<Map<String, dynamic>> _requests(
String groupId,
) {
return _db
    .collection('groups')
    .doc(groupId)
    .collection('requests');
}

CollectionReference<Map<String, dynamic>> _notifications(
String groupId,
) {
return _db
    .collection('groups')
    .doc(groupId)
    .collection('notifications');
}

CollectionReference<Map<String, dynamic>> _donors(
String groupId,
) {
return _db
    .collection('groups')
    .doc(groupId)
    .collection('donors');
}

/// Converts a Firestore timestamp or DateTime into a DateTime.
DateTime? _parseDonationDate(dynamic value) {
if (value is Timestamp) {
return value.toDate();
}

if (value is DateTime) {
return value;
}

return null;
}

/// Checks whether a donor is compatible, available, and eligible.
bool _isEligibleDonor({
required Map<String, dynamic> donorData,
required String recipientBloodGroup,
}) {
final donorBloodGroup = donorData['bloodGroup'];

if (donorBloodGroup is! String ||
donorBloodGroup.isEmpty) {
return false;
}

if (donorData['available'] != true) {
return false;
}

final compatible = _compatibilityService.isCompatible(
donorBloodGroup: donorBloodGroup,
recipientBloodGroup: recipientBloodGroup,
);

if (!compatible) {
return false;
}

final lastDonation = _parseDonationDate(
donorData['lastDonation'],
);

return _eligibilityService.isEligible(lastDonation);
}

/// Creates a blood request and in-app notifications for
/// compatible, available, eligible donors in the group.
Future<void> createRequest({
required String groupId,
required String requesterName,
required String bloodGroup,
required int units,
required String location,
required String hospital,
required String note,
required bool urgent,
}) async {
final currentUserId = uid;

if (groupId.trim().isEmpty) {
throw ArgumentError('A group must be selected.');
}

if (requesterName.trim().isEmpty) {
throw ArgumentError('Requester name cannot be empty.');
}

if (bloodGroup.trim().isEmpty) {
throw ArgumentError('Blood group must be selected.');
}

if (units < 1) {
throw ArgumentError('Units must be at least 1.');
}

if (hospital.trim().isEmpty) {
throw ArgumentError('Hospital cannot be empty.');
}

final groupRef = _db.collection('groups').doc(groupId);
final groupSnapshot = await groupRef.get();

if (!groupSnapshot.exists) {
throw StateError('The selected group does not exist.');
}

final groupData = groupSnapshot.data();

if (groupData == null) {
throw StateError(
'Could not retrieve the selected group.',
);
}

final rawMemberIds = groupData['memberIds'];

final Set<String> memberIds = rawMemberIds is List
? rawMemberIds
    .whereType<String>()
    .where((memberId) => memberId.isNotEmpty)
    .toSet()
    : <String>{};

if (!memberIds.contains(currentUserId)) {
throw StateError(
'You must be a member of this group to create a request.',
);
}

final donorSnapshot = await _donors(groupId).get();
final eligibleDonorIds = <String>{};

for (final donorDocument in donorSnapshot.docs) {
final donorId = donorDocument.id;

if (donorId == currentUserId) {
continue;
}

if (!memberIds.contains(donorId)) {
continue;
}

if (_isEligibleDonor(
donorData: donorDocument.data(),
recipientBloodGroup: bloodGroup,
)) {
eligibleDonorIds.add(donorId);
}
}

final requestRef = _requests(groupId).doc();
final initialStatus = statusOpen;
final now = FieldValue.serverTimestamp();

final requestData = <String, dynamic>{
'userId': currentUserId,
'requesterName': requesterName.trim(),
'bloodGroup': bloodGroup.trim(),
'units': units,
'location': location.trim(),
'hospital': hospital.trim(),
'note': note.trim(),
'urgent': urgent,
'status': initialStatus,
'createdAt': now,
'updatedAt': now,
'statusHistory': [
{
'status': initialStatus,
'changedBy': currentUserId,
'changedAt': Timestamp.now(),
},
],
};

// One write creates the request. Each eligible donor receives
// one in-app notification. Firestore batches support at most
// 500 write operations.
if (eligibleDonorIds.length > 499) {
throw StateError(
'Too many eligible donors to notify in a single request. '
'Please reduce the group size and try again.',
);
}

final batch = _db.batch();

batch.set(requestRef, requestData);

final displayLocation = location.trim().isEmpty
? 'an unspecified location'
    : location.trim();

for (final donorId in eligibleDonorIds) {
final notificationRef = _notifications(groupId).doc();

batch.set(notificationRef, {
'recipientId': donorId,
'senderId': currentUserId,
'requestId': requestRef.id,
'type': 'blood_request',
'title': urgent
? 'Urgent Blood Request'
    : 'New Blood Request',
'message':
'$bloodGroup blood needed in $displayLocation.',
'bloodGroup': bloodGroup.trim(),
'units': units,
'location': location.trim(),
'hospital': hospital.trim(),
'urgent': urgent,
'read': false,
'createdAt': now,
});
}

await batch.commit();
}

/// Streams all requests for a group, newest first.
Stream<List<BloodRequest>> watchRequests(
String groupId,
) {
return _requests(groupId)
    .orderBy('createdAt', descending: true)
    .snapshots()
    .map((snapshot) {
return snapshot.docs
    .map((doc) => BloodRequest.fromDoc(doc))
    .toList();
});
}

/// Updates a request status and records its history.
///
/// Only the request owner can update its status through this
/// service. Firestore rules must enforce this permission too.
Future<void> updateStatus(
String groupId,
String requestId,
String status,
) async {
final currentUserId = uid;

if (!supportedStatuses.contains(status)) {
throw ArgumentError(
'Unsupported request status: $status',
);
}

final requestRef = _requests(groupId).doc(requestId);
final requestSnapshot = await requestRef.get();

if (!requestSnapshot.exists) {
throw StateError('This blood request no longer exists.');
}

final requestData = requestSnapshot.data();

if (requestData == null) {
throw StateError('Could not retrieve the blood request.');
}

if (requestData['userId'] != currentUserId) {
throw StateError(
'Only the person who created this request can update it.',
);
}

final currentStatus = requestData['status'];

if (currentStatus == status) {
return;
}

if (currentStatus == statusFulfilled ||
currentStatus == statusCancelled) {
throw StateError(
'A fulfilled or cancelled request cannot be changed.',
);
}

await requestRef.update({
'status': status,
'updatedAt': FieldValue.serverTimestamp(),
'statusHistory': FieldValue.arrayUnion([
{
'status': status,
'changedBy': currentUserId,
'changedAt': Timestamp.now(),
},
]),
});
}

/// Deletes a request only if the current user owns it.
///
/// Firestore security rules must enforce this permission too.
Future<void> deleteRequest(
String groupId,
String requestId,
) async {
final currentUserId = uid;
final requestRef = _requests(groupId).doc(requestId);
final requestSnapshot = await requestRef.get();

if (!requestSnapshot.exists) {
throw StateError('This blood request no longer exists.');
}

final requestData = requestSnapshot.data();

if (requestData == null) {
throw StateError('Could not retrieve the blood request.');
}

if (requestData['userId'] != currentUserId) {
throw StateError(
'Only the person who created this request can delete it.',
);
}

await requestRef.delete();
}
}

