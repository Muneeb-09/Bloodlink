
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/notification_service.dart';
import '../theme.dart';
import '../widgets/common.dart';

class NotificationsScreen extends StatelessWidget {
final String groupId;

const NotificationsScreen({
super.key,
required this.groupId,
});

String _formatDate(dynamic timestamp) {
if (timestamp is! Timestamp) {
return 'Just now';
}

final date = timestamp.toDate();
final now = DateTime.now();
final difference = now.difference(date);

if (difference.inMinutes < 1) {
return 'Just now';
}

if (difference.inHours < 1) {
return '${difference.inMinutes} min ago';
}

if (difference.inDays < 1) {
return '${difference.inHours} hr ago';
}

final day = date.day.toString().padLeft(2, '0');
final month = date.month.toString().padLeft(2, '0');

return '$day/$month/${date.year}';
}

Future<void> _markAsRead(
BuildContext context,
String notificationId,
) async {
try {
await NotificationService.instance.markAsRead(
groupId: groupId,
notificationId: notificationId,
);
} catch (e) {
if (!context.mounted) return;

ScaffoldMessenger.of(context).showSnackBar(
SnackBar(
content: Text(
'Could not mark notification as read: $e',
),
),
);
}
}

Future<void> _markAllAsRead(
BuildContext context,
) async {
try {
await NotificationService.instance.markAllAsRead(
groupId,
);

if (!context.mounted) return;

ScaffoldMessenger.of(context).showSnackBar(
const SnackBar(
content: Text('All notifications marked as read.'),
),
);
} catch (e) {
if (!context.mounted) return;

ScaffoldMessenger.of(context).showSnackBar(
SnackBar(
content: Text(
'Could not update notifications: $e',
),
),
);
}
}

@override
Widget build(BuildContext context) {
return Scaffold(
appBar: redAppBar(
'Notifications',
actions: [
StreamBuilder<int>(
stream: NotificationService.instance
    .watchUnreadCount(groupId),
builder: (context, snapshot) {
final unreadCount = snapshot.data ?? 0;

return TextButton(
onPressed: unreadCount == 0
? null
    : () => _markAllAsRead(context),
child: const Text(
'Read all',
style: TextStyle(
color: Colors.white,
),
),
);
},
),
],
),
body: SafeArea(
child: StreamBuilder<
List<QueryDocumentSnapshot<Map<String, dynamic>>>>(
stream: NotificationService.instance
    .watchNotifications(groupId),
builder: (context, snapshot) {
if (snapshot.hasError) {
return EmptyState(
icon: Icons.error_outline,
message: friendlyError(snapshot.error!),
);
}

if (snapshot.connectionState ==
ConnectionState.waiting) {
return const LoadingView();
}

final notifications = snapshot.data ?? [];

if (notifications.isEmpty) {
return const EmptyState(
icon: Icons.notifications_none,
message:
'You have no notifications yet. New blood requests will appear here.',
);
}

return Center(
child: ConstrainedBox(
constraints: const BoxConstraints(
maxWidth: 700,
),
child: ListView.separated(
padding: const EdgeInsets.all(16),
itemCount: notifications.length,
separatorBuilder: (_, _) =>
const SizedBox(height: 12),
itemBuilder: (context, index) {
final document = notifications[index];
final data = document.data();

final isRead = data['read'] == true;
final isUrgent = data['urgent'] == true;

final bloodGroup =
data['bloodGroup']?.toString() ?? 'Unknown';

final location =
data['location']?.toString() ?? '';

final hospital =
data['hospital']?.toString() ?? '';

final message =
data['message']?.toString() ?? '';

final title =
data['title']?.toString() ??
'Blood Request Notification';

final units = data['units'] is num
? (data['units'] as num).toInt()
    : 1;

final createdAt = data['createdAt'];

return Container(
decoration: BoxDecoration(
color: isRead
? Colors.white
    : kRedLight.withValues(alpha: 0.45),
borderRadius: BorderRadius.circular(14),
border: Border.all(
color: isUrgent
? kRed
    : isRead
? Colors.grey.shade300
    : kRedLight,
width: isUrgent ? 1.5 : 1,
),
),
child: Padding(
padding: const EdgeInsets.all(16),
child: Column(
crossAxisAlignment:
CrossAxisAlignment.start,
children: [
Row(
crossAxisAlignment:
CrossAxisAlignment.start,
children: [
CircleAvatar(
backgroundColor: isUrgent
? kRed
    : kRedLight,
child: Icon(
isUrgent
? Icons.priority_high
    : Icons.bloodtype,
color: isUrgent
? Colors.white
    : kRed,
),
),
const SizedBox(width: 12),
Expanded(
child: Column(
crossAxisAlignment:
CrossAxisAlignment.start,
children: [
Text(
title,
style: const TextStyle(
fontSize: 16,
fontWeight:
FontWeight.bold,
color: kText,
),
),
const SizedBox(height: 4),
Text(
_formatDate(createdAt),
style: const TextStyle(
color: kMuted,
fontSize: 12,
),
),
],
),
),
if (!isRead)
Container(
width: 9,
height: 9,
decoration:
const BoxDecoration(
color: kRed,
shape: BoxShape.circle,
),
),
],
),
const SizedBox(height: 14),
Wrap(
spacing: 8,
runSpacing: 8,
children: [
_DetailChip(
icon: Icons.bloodtype,
label: bloodGroup,
),
_DetailChip(
icon: Icons.water_drop_outlined,
label:
'$units ${units == 1 ? 'unit' : 'units'}',
),
if (isUrgent)
const _DetailChip(
icon: Icons.priority_high,
label: 'URGENT',
urgent: true,
),
],
),
if (message.isNotEmpty) ...[
const SizedBox(height: 12),
Text(
message,
style: const TextStyle(
color: kText,
fontSize: 14,
),
),
],
if (location.isNotEmpty) ...[
const SizedBox(height: 10),
_DetailRow(
icon: Icons.location_on_outlined,
label: 'Location',
value: location,
),
],
if (hospital.isNotEmpty) ...[
const SizedBox(height: 8),
_DetailRow(
icon: Icons.local_hospital_outlined,
label: 'Hospital',
value: hospital,
),
],
if (!isRead) ...[
const SizedBox(height: 12),
Align(
alignment: Alignment.centerRight,
child: TextButton.icon(
onPressed: () => _markAsRead(
context,
document.id,
),
icon: const Icon(
Icons.done,
size: 18,
),
label: const Text('Mark as read'),
),
),
],
],
),
),
);
},
),
),
);
},
),
),
);
}
}

class _DetailChip extends StatelessWidget {
final IconData icon;
final String label;
final bool urgent;

const _DetailChip({
required this.icon,
required this.label,
this.urgent = false,
});

@override
Widget build(BuildContext context) {
return Container(
padding: const EdgeInsets.symmetric(
horizontal: 10,
vertical: 6,
),
decoration: BoxDecoration(
color: urgent ? kRed : kRedLight,
borderRadius: BorderRadius.circular(20),
),
child: Row(
mainAxisSize: MainAxisSize.min,
children: [
Icon(
icon,
size: 15,
color: urgent ? Colors.white : kRed,
),
const SizedBox(width: 5),
Text(
label,
style: TextStyle(
color: urgent ? Colors.white : kRed,
fontWeight: FontWeight.w600,
fontSize: 12,
),
),
],
),
);
}
}

class _DetailRow extends StatelessWidget {
final IconData icon;
final String label;
final String value;

const _DetailRow({
required this.icon,
required this.label,
required this.value,
});

@override
Widget build(BuildContext context) {
return Row(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Icon(
icon,
size: 19,
color: kMuted,
),
const SizedBox(width: 8),
Text(
'$label: ',
style: const TextStyle(
fontWeight: FontWeight.w600,
color: kText,
),
),
Expanded(
child: Text(
value,
style: const TextStyle(
color: kMuted,
),
),
),
],
);
}
}

