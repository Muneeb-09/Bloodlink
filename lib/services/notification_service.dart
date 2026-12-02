
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class NotificationService {
NotificationService._();

static final NotificationService instance =
NotificationService._();

final FirebaseFirestore _db = FirebaseFirestore.instance;
final FirebaseAuth _auth = FirebaseAuth.instance;

String get uid {
final user = _auth.currentUser;

if (user == null) {
throw StateError(
'You must be logged in to access notifications.',
);
}

return user.uid;
}

CollectionReference<Map<String, dynamic>> _notifications(
String groupId,
) {
return _db
    .collection('groups')
    .doc(groupId)
    .collection('notifications');
}

// Stream notifications belonging to the current user.
Stream<List<QueryDocumentSnapshot<Map<String, dynamic>>>>
watchNotifications(String groupId) {
return _notifications(groupId)
    .where('recipientId', isEqualTo: uid)
    .orderBy('createdAt', descending: true)
    .snapshots()
    .map((snapshot) => snapshot.docs);
}

// Stream the number of unread notifications.
Stream<int> watchUnreadCount(String groupId) {
return _notifications(groupId)
    .where('recipientId', isEqualTo: uid)
    .where('read', isEqualTo: false)
    .snapshots()
    .map((snapshot) => snapshot.docs.length);
}

// Mark one notification as read.
Future<void> markAsRead({
required String groupId,
required String notificationId,
}) async {
await _notifications(groupId)
    .doc(notificationId)
    .update({
'read': true,
});
}

// Mark all notifications belonging to the current user as read.
Future<void> markAllAsRead(String groupId) async {
final snapshot = await _notifications(groupId)
    .where('recipientId', isEqualTo: uid)
    .where('read', isEqualTo: false)
    .get();

if (snapshot.docs.isEmpty) {
return;
}

// Firestore batches support up to 500 write operations.
for (var start = 0;
start < snapshot.docs.length;
start += 500) {
final batch = _db.batch();

final end = start + 500 < snapshot.docs.length
? start + 500
    : snapshot.docs.length;

for (final document in snapshot.docs.sublist(start, end)) {
batch.update(document.reference, {
'read': true,
});
}

await batch.commit();
}
}
}

