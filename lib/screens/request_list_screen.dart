 import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/blood_request.dart';
import '../services/blood_request_service.dart';
import 'compatible_donors_screen.dart';
import '../theme.dart';
import '../widgets/common.dart';

class RequestListScreen extends StatefulWidget {
final String groupId;

const RequestListScreen({
super.key,
required this.groupId,
});

@override
State<RequestListScreen> createState() =>
_RequestListScreenState();
}

class _RequestListScreenState extends State<RequestListScreen> {
String _statusFilter = 'All';
String _bloodGroupFilter = 'All';
bool _urgentOnly = false;

static const List<String> _statuses = [
'All',
'open',
'donor_contacted',
'donation_scheduled',
'fulfilled',
'cancelled',
];

static const List<String> _bloodGroups = [
'All',
'A+',
'A-',
'B+',
'B-',
'AB+',
'AB-',
'O+',
'O-',
];

List<BloodRequest> _filterRequests(
List<BloodRequest> requests,
) {
return requests.where((request) {
final matchesStatus =
_statusFilter == 'All' ||
request.status == _statusFilter;

final matchesBloodGroup =
_bloodGroupFilter == 'All' ||
request.bloodGroup == _bloodGroupFilter;

final matchesUrgent =
!_urgentOnly || request.urgent;

return matchesStatus &&
matchesBloodGroup &&
matchesUrgent;
}).toList();
}

@override
Widget build(BuildContext context) {
return Scaffold(
appBar: redAppBar('Blood Requests'),
body: SafeArea(
child: Column(
children: [
Padding(
padding: const EdgeInsets.fromLTRB(
16,
16,
16,
8,
),
child: Column(
children: [
Row(
children: [
Expanded(
child: DropdownButtonFormField<String>(
initialValue: _bloodGroupFilter,
isExpanded: true,
decoration: const InputDecoration(
labelText: 'Blood group',
border: OutlineInputBorder(),
),
items: _bloodGroups.map((group) {
return DropdownMenuItem<String>(
value: group,
child: Text(group),
);
}).toList(),
onChanged: (value) {
if (value != null) {
setState(() {
_bloodGroupFilter = value;
});
}
},
),
),
const SizedBox(width: 12),
Expanded(
child: DropdownButtonFormField<String>(
initialValue: _statusFilter,
isExpanded: true,
decoration: const InputDecoration(
labelText: 'Status',
border: OutlineInputBorder(),
),
items: _statuses.map((status) {
return DropdownMenuItem<String>(
value: status,
child: Text(
_statusLabel(status),
overflow: TextOverflow.ellipsis,
),
);
}).toList(),
onChanged: (value) {
if (value != null) {
setState(() {
_statusFilter = value;
});
}
},
),
),
],
),
const SizedBox(height: 10),
Align(
alignment: Alignment.centerLeft,
child: FilterChip(
label: const Text('Urgent only'),
selected: _urgentOnly,
onSelected: (selected) {
setState(() {
_urgentOnly = selected;
});
},
avatar: const Icon(
Icons.priority_high,
size: 18,
),
),
),
],
),
),
Expanded(
child: StreamBuilder<List<BloodRequest>>(
stream: BloodRequestService.instance
    .watchRequests(widget.groupId),
builder: (context, snapshot) {
if (snapshot.hasError) {
return EmptyState(
icon: Icons.error_outline,
message: friendlyError(
snapshot.error!,
),
);
}

if (snapshot.connectionState ==
ConnectionState.waiting) {
return const LoadingView();
}

final requests = _filterRequests(
snapshot.data ?? [],
);

if (requests.isEmpty) {
return const EmptyState(
icon: Icons.bloodtype_outlined,
message:
'No blood requests match your filters.',
);
}

return Center(
child: ConstrainedBox(
constraints: const BoxConstraints(
maxWidth: 700,
),
child: ListView.separated(
padding: const EdgeInsets.all(16),
itemCount: requests.length,
separatorBuilder: (_, _) =>
const SizedBox(height: 12),
itemBuilder: (context, index) {
return _RequestCard(
request: requests[index],
groupId: widget.groupId,
);
},
),
),
);
},
),
),
],
),
),
);
}

static String _statusLabel(String status) {
switch (status) {
case 'All':
return 'All';
case 'open':
return 'Open';
case 'donor_contacted':
return 'Donor Contacted';
case 'donation_scheduled':
return 'Donation Scheduled';
case 'fulfilled':
return 'Fulfilled';
case 'cancelled':
return 'Cancelled';
default:
return status
    .split('_')
    .map(
(word) => word.isEmpty
? word
    : '${word[0].toUpperCase()}${word.substring(1)}',
)
    .join(' ');
}
}
}

class _RequestCard extends StatelessWidget {
final BloodRequest request;
final String groupId;

const _RequestCard({
required this.request,
required this.groupId,
});

static const Map<String, List<String>> _allowedTransitions = {
'open': [
'donor_contacted',
'fulfilled',
'cancelled',
],
'donor_contacted': [
'donation_scheduled',
'fulfilled',
'cancelled',
],
'donation_scheduled': [
'fulfilled',
'cancelled',
],
'fulfilled': [],
'cancelled': [],
};

Future<void> _updateStatus(
BuildContext context,
String status,
) async {
try {
await BloodRequestService.instance.updateStatus(
groupId,
request.id,
status,
);

if (!context.mounted) return;

ScaffoldMessenger.of(context).showSnackBar(
SnackBar(
content: Text(
'Request status updated to ${_statusLabel(status)}.',
),
),
);
} catch (e) {
if (!context.mounted) return;

ScaffoldMessenger.of(context).showSnackBar(
SnackBar(
content: Text(
'Could not update request: $e',
),
),
);
}
}

Future<void> _confirmAndUpdateStatus(
BuildContext context,
String status,
) async {
final label = _statusLabel(status);

final confirmed = await showDialog<bool>(
context: context,
builder: (dialogContext) {
return AlertDialog(
title: Text('$label?'),
content: Text(
'Are you sure you want to change this request status to "$label"?',
),
actions: [
TextButton(
onPressed: () {
Navigator.pop(dialogContext, false);
},
child: const Text('Back'),
),
FilledButton(
onPressed: () {
Navigator.pop(dialogContext, true);
},
child: const Text('Confirm'),
),
],
);
},
);

if (confirmed != true || !context.mounted) {
return;
}

await _updateStatus(context, status);
}

Future<void> _deleteRequest(
BuildContext context,
) async {
final confirmed = await showDialog<bool>(
context: context,
builder: (dialogContext) {
return AlertDialog(
title: const Text('Delete Request'),
content: const Text(
'Are you sure you want to permanently delete this blood request?',
),
actions: [
TextButton(
onPressed: () {
Navigator.pop(dialogContext, false);
},
child: const Text('No'),
),
FilledButton(
onPressed: () {
Navigator.pop(dialogContext, true);
},
child: const Text('Delete'),
),
],
);
},
);

if (confirmed != true || !context.mounted) {
return;
}

try {
await BloodRequestService.instance.deleteRequest(
groupId,
request.id,
);

if (!context.mounted) return;

ScaffoldMessenger.of(context).showSnackBar(
const SnackBar(
content: Text('Request deleted successfully.'),
),
);
} catch (e) {
if (!context.mounted) return;

ScaffoldMessenger.of(context).showSnackBar(
SnackBar(
content: Text(
'Could not delete request: $e',
),
),
);
}
}

void _findCompatibleDonors(BuildContext context) {
Navigator.push(
context,
MaterialPageRoute(
builder: (_) => CompatibleDonorsScreen(
groupId: groupId,
bloodGroup: request.bloodGroup,
initialLocation: request.location,
),
),
);
}

static String _statusLabel(String status) {
switch (status) {
case 'open':
return 'Open';
case 'donor_contacted':
return 'Donor Contacted';
case 'donation_scheduled':
return 'Donation Scheduled';
case 'fulfilled':
return 'Fulfilled';
case 'cancelled':
return 'Cancelled';
default:
return status;
}
}

@override
Widget build(BuildContext context) {
final currentUserId =
FirebaseAuth.instance.currentUser?.uid;

final isOwner = currentUserId == request.userId;

final isTerminalStatus =
request.status == 'fulfilled' ||
request.status == 'cancelled';

final isOpen = request.status == 'open';

final nextStatuses =
_allowedTransitions[request.status] ?? [];

return Container(
padding: const EdgeInsets.all(16),
decoration: cardDecoration(),
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Row(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
CircleAvatar(
radius: 27,
backgroundColor: kRedLight,
child: Text(
request.bloodGroup,
style: const TextStyle(
color: kRed,
fontWeight: FontWeight.bold,
),
),
),
const SizedBox(width: 14),
Expanded(
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Row(
children: [
Expanded(
child: Text(
'${request.units} '
'${request.units == 1 ? 'unit' : 'units'} needed',
style: const TextStyle(
fontSize: 17,
fontWeight: FontWeight.bold,
color: kText,
),
),
),
if (request.urgent)
Container(
padding: const EdgeInsets.symmetric(
horizontal: 8,
vertical: 4,
),
decoration: BoxDecoration(
color: kRedLight,
borderRadius:
BorderRadius.circular(8),
),
child: const Text(
'URGENT',
style: TextStyle(
color: kRed,
fontSize: 11,
fontWeight: FontWeight.bold,
),
),
),
],
),
const SizedBox(height: 5),
Text(
'Requested by ${request.requesterName}',
style: const TextStyle(
color: kMuted,
fontSize: 13,
),
),
],
),
),
],
),
const SizedBox(height: 16),
const Divider(height: 1),
const SizedBox(height: 12),
_InfoRow(
icon: Icons.local_hospital_outlined,
label: 'Hospital',
value: request.hospital,
),
const SizedBox(height: 8),
_InfoRow(
icon: Icons.location_on_outlined,
label: 'Location',
value: request.location,
),
if (request.note.isNotEmpty) ...[
const SizedBox(height: 8),
_InfoRow(
icon: Icons.notes_outlined,
label: 'Note',
value: request.note,
),
],
const SizedBox(height: 12),
Row(
children: [
_StatusBadge(status: request.status),
const Spacer(),
if (isOpen)
Text(
'Blood needed',
style: TextStyle(
color: Colors.grey.shade600,
fontSize: 12,
),
),
],
),

// Visual progress indicator for request tracking.
const SizedBox(height: 16),
_RequestProgress(status: request.status),

if (isOpen) ...[
const SizedBox(height: 12),
SizedBox(
width: double.infinity,
child: FilledButton.icon(
onPressed: () {
_findCompatibleDonors(context);
},
icon: const Icon(
Icons.people_alt_outlined,
),
label: const Text(
'Find Compatible Donors',
),
),
),
],

if (isOwner) ...[
const SizedBox(height: 12),
const Divider(height: 1),
const SizedBox(height: 8),
const Text(
'Manage your request',
style: TextStyle(
fontSize: 12,
fontWeight: FontWeight.w600,
color: kMuted,
),
),
const SizedBox(height: 8),

if (!isTerminalStatus && nextStatuses.isNotEmpty)
Column(
crossAxisAlignment: CrossAxisAlignment.stretch,
children: [
const Text(
'Update tracking status',
style: TextStyle(
fontSize: 13,
color: kMuted,
),
),
const SizedBox(height: 8),
...nextStatuses.map((status) {
return Padding(
padding: const EdgeInsets.only(
bottom: 8,
),
child: OutlinedButton.icon(
onPressed: () {
_confirmAndUpdateStatus(
context,
status,
);
},
icon: Icon(
_statusIcon(status),
),
label: Text(
'Mark as ${_statusLabel(status)}',
),
),
);
}),
],
),

if (isTerminalStatus)
Container(
width: double.infinity,
padding: const EdgeInsets.all(12),
decoration: BoxDecoration(
color: Colors.grey.withValues(alpha: 0.08),
borderRadius: BorderRadius.circular(8),
),
child: Text(
request.status == 'fulfilled'
? 'This request has been fulfilled. Tracking is complete.'
    : 'This request has been cancelled. Tracking is complete.',
style: const TextStyle(
color: kMuted,
fontSize: 13,
),
),
),

const SizedBox(height: 8),
SizedBox(
width: double.infinity,
child: TextButton.icon(
onPressed: () {
_deleteRequest(context);
},
icon: const Icon(
Icons.delete_outline,
),
label: const Text('Delete Request'),
),
),
],
],
),
);
}

static IconData _statusIcon(String status) {
switch (status) {
case 'donor_contacted':
return Icons.phone_in_talk_outlined;
case 'donation_scheduled':
return Icons.calendar_month_outlined;
case 'fulfilled':
return Icons.check_circle_outline;
case 'cancelled':
return Icons.cancel_outlined;
default:
return Icons.bloodtype_outlined;
}
}
}

class _RequestProgress extends StatelessWidget {
final String status;

const _RequestProgress({
required this.status,
});

static const List<String> _stages = [
'open',
'donor_contacted',
'donation_scheduled',
'fulfilled',
];

@override
Widget build(BuildContext context) {
if (status == 'cancelled') {
return Container(
width: double.infinity,
padding: const EdgeInsets.all(10),
decoration: BoxDecoration(
color: Colors.grey.withValues(alpha: 0.08),
borderRadius: BorderRadius.circular(8),
),
child: const Row(
children: [
Icon(
Icons.cancel_outlined,
color: Colors.grey,
size: 18,
),
SizedBox(width: 8),
Expanded(
child: Text(
'Request cancelled',
style: TextStyle(
color: kMuted,
fontSize: 12,
fontWeight: FontWeight.w600,
),
),
),
],
),
);
}

final currentIndex = _stages.indexOf(status);

return Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
const Text(
'Request progress',
style: TextStyle(
color: kMuted,
fontSize: 12,
fontWeight: FontWeight.w600,
),
),
const SizedBox(height: 10),
Row(
children: List.generate(_stages.length, (index) {
final isComplete =
currentIndex >= 0 && index <= currentIndex;

return Expanded(
child: Container(
margin: EdgeInsets.only(
right: index == _stages.length - 1 ? 0 : 4,
),
height: 5,
decoration: BoxDecoration(
color: isComplete
? kRed
    : Colors.grey.withValues(alpha: 0.2),
borderRadius: BorderRadius.circular(5),
),
),
);
}),
),
const SizedBox(height: 8),
Row(
crossAxisAlignment: CrossAxisAlignment.start,
children: List.generate(_stages.length, (index) {
final isComplete =
currentIndex >= 0 && index <= currentIndex;

return Expanded(
child: Padding(
padding: EdgeInsets.only(
right: index == _stages.length - 1 ? 0 : 4,
),
child: Text(
_shortStageLabel(_stages[index]),
textAlign: TextAlign.center,
style: TextStyle(
fontSize: 10,
color: isComplete ? kRed : kMuted,
fontWeight: isComplete
? FontWeight.w600
    : FontWeight.normal,
),
),
),
);
}),
),
],
);
}

static String _shortStageLabel(String status) {
switch (status) {
case 'open':
return 'Open';
case 'donor_contacted':
return 'Contacted';
case 'donation_scheduled':
return 'Scheduled';
case 'fulfilled':
return 'Fulfilled';
default:
return status;
}
}
}

class _StatusBadge extends StatelessWidget {
final String status;

const _StatusBadge({
required this.status,
});

@override
Widget build(BuildContext context) {
final Color backgroundColor;
final Color foregroundColor;

switch (status) {
case 'open':
backgroundColor =
Colors.green.withValues(alpha: 0.12);
foregroundColor = Colors.green.shade700;
break;
case 'donor_contacted':
backgroundColor =
Colors.blue.withValues(alpha: 0.12);
foregroundColor = Colors.blue.shade700;
break;
case 'donation_scheduled':
backgroundColor =
Colors.orange.withValues(alpha: 0.12);
foregroundColor = Colors.orange.shade800;
break;
case 'fulfilled':
backgroundColor =
Colors.teal.withValues(alpha: 0.12);
foregroundColor = Colors.teal.shade700;
break;
case 'cancelled':
backgroundColor =
Colors.grey.withValues(alpha: 0.12);
foregroundColor = Colors.grey.shade700;
break;
default:
backgroundColor =
Colors.grey.withValues(alpha: 0.12);
foregroundColor = kMuted;
}

return Container(
padding: const EdgeInsets.symmetric(
horizontal: 10,
vertical: 5,
),
decoration: BoxDecoration(
color: backgroundColor,
borderRadius: BorderRadius.circular(8),
),
child: Text(
_label(status),
style: TextStyle(
fontSize: 12,
fontWeight: FontWeight.w600,
color: foregroundColor,
),
),
);
}

String _label(String value) {
switch (value) {
case 'open':
return 'Open';
case 'donor_contacted':
return 'Donor Contacted';
case 'donation_scheduled':
return 'Donation Scheduled';
case 'fulfilled':
return 'Fulfilled';
case 'cancelled':
return 'Cancelled';
default:
return value;
}
}
}

class _InfoRow extends StatelessWidget {
final IconData icon;
final String label;
final String value;

const _InfoRow({
required this.icon,
required this.label,
required this.value,
});

@override
Widget build(BuildContext context) {
return Row(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
const SizedBox(width: 2),
Icon(
icon,
size: 19,
color: kMuted,
),
const SizedBox(width: 10),
Text(
'$label: ',
style: const TextStyle(
fontWeight: FontWeight.w600,
color: kText,
),
),
Expanded(
child: Text(
value.isEmpty ? 'Not provided' : value,
style: const TextStyle(
color: kMuted,
),
),
),
],
);
}
}
