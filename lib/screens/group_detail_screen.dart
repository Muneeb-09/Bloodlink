
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/group.dart';
import '../services/app_state.dart';
import '../services/auth_service.dart';
import '../services/group_service.dart';
import '../theme.dart';
import '../widgets/city_picker.dart';
import '../widgets/common.dart';
import 'create_request_screen.dart';
import 'donor_list_screen.dart';
import 'donor_profile_screen.dart';
import 'request_list_screen.dart';

class GroupDetailScreen extends StatefulWidget {
final String groupId;
final bool canLeave;

const GroupDetailScreen({
super.key,
required this.groupId,
required this.canLeave,
});

@override
State<GroupDetailScreen> createState() => _GroupDetailScreenState();
}

class _GroupDetailScreenState extends State<GroupDetailScreen> {
late final Stream<Group?> _stream;

@override
void initState() {
super.initState();
_stream = GroupService.instance.watchGroup(widget.groupId);
}

/// Asks the owner which city the public group belongs to.
/// Returns the city, or null if the owner cancelled.
Future<String?> _askPublicCity(Group group) async {
String? selected = group.city.isEmpty ? null : group.city;

if (selected == null) {
try {
selected = await AuthService.instance
.myCity()
.timeout(const Duration(seconds: 5));
} catch (_) {}
}

if (!mounted) return null;

return showDialog<String>(
context: context,
builder: (dialogContext) {
return StatefulBuilder(
builder: (context, setDialogState) {
return AlertDialog(
title: const Text('Make group public?'),
content: SingleChildScrollView(
child: Column(
mainAxisSize: MainAxisSize.min,
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Text(
'Anyone using BloodLink will be able to find "${group.name}" in Discover Communities and join it. Every member can then see the donor profiles in this group, including phone numbers.',
),
const SizedBox(height: 16),
CityPicker(
label: 'Group city',
value: selected,
onChanged: (value) => setDialogState(() => selected = value),
),
],
),
),
actions: [
TextButton(
onPressed: () => Navigator.pop(dialogContext),
child: const Text('Cancel'),
),
FilledButton(
onPressed: selected == null
? null
: () => Navigator.pop(dialogContext, selected),
child: const Text('Make public'),
),
],
);
},
);
},
);
}

Future<void> _setPublic(Group group, bool value) async {
String? city;

if (value) {
city = await _askPublicCity(group);

if (city == null || !mounted) return;
}

try {
await GroupService.instance.setPublic(group.id, value, city: city);

if (!mounted) return;

showMessage(
context,
value ? 'Group is now public.' : 'Group is now private.',
);
} catch (e) {
if (!mounted) return;

showMessage(context, friendlyError(e));
}
}

Future<void> _renameGroup(Group group) async {
final newName = await showDialog<String>(
context: context,
barrierDismissible: false,
builder: (dialogContext) {
return _RenameGroupDialog(initialName: group.name);
},
);

if (!mounted || newName == null) return;

final cleanName = newName.trim();

if (cleanName.isEmpty) {
showMessage(context, 'Please enter a group name.');
return;
}

if (cleanName.length > 60) {
showMessage(context, 'Group names cannot exceed 60 characters.');
return;
}

if (cleanName == group.name) return;

try {
await GroupService.instance.renameGroup(group.id, cleanName);

if (!mounted) return;

ScaffoldMessenger.of(context).showSnackBar(
const SnackBar(
content: Text('Group name updated successfully.'),
),
);
} catch (e) {
if (!mounted) return;

ScaffoldMessenger.of(context).showSnackBar(
SnackBar(content: Text(friendlyError(e))),
);
}
}

Future<void> _transferOwnership(Group group) async {
final myUid = FirebaseAuth.instance.currentUser?.uid;

if (myUid == null || myUid != group.ownerId) {
showMessage(context, 'Only the current owner can transfer ownership.');
return;
}

final candidates = group.members.entries
    .where((entry) => entry.key != myUid)
    .toList()
..sort(
(a, b) => a.value.toLowerCase().compareTo(
b.value.toLowerCase(),
),
);

if (candidates.isEmpty) {
showMessage(
context,
'You need at least one other member to transfer ownership.',
);
return;
}

final selectedUid = await showDialog<String>(
context: context,
builder: (dialogContext) {
return AlertDialog(
title: const Text('Transfer ownership'),
content: SizedBox(
width: double.maxFinite,
child: ListView(
shrinkWrap: true,
children: [
const Text(
'Choose the member who will become the new group owner.',
),
const SizedBox(height: 12),
for (final candidate in candidates)
ListTile(
leading: const CircleAvatar(
child: Icon(Icons.person_outline),
),
title: Text(candidate.value),
subtitle: const Text('Current member'),
onTap: () {
Navigator.of(dialogContext).pop(candidate.key);
},
),
],
),
),
actions: [
TextButton(
onPressed: () => Navigator.of(dialogContext).pop(),
child: const Text('Cancel'),
),
],
);
},
);

if (!mounted || selectedUid == null) return;

final selectedMember = group.members[selectedUid];

if (selectedMember == null) {
showMessage(context, 'The selected member could not be found.');
return;
}

final confirmed = await showDialog<bool>(
context: context,
builder: (dialogContext) {
return AlertDialog(
title: const Text('Confirm ownership transfer'),
content: Text(
'Make $selectedMember the new owner of "${group.name}"?\n\n'
'They will be able to rename the group and remove members. '
'You will become an ordinary member. '
'This action cannot be undone automatically.',
),
actions: [
TextButton(
onPressed: () => Navigator.of(dialogContext).pop(false),
child: const Text('Cancel'),
),
FilledButton(
onPressed: () => Navigator.of(dialogContext).pop(true),
child: const Text('Transfer ownership'),
),
],
);
},
);

if (!mounted || confirmed != true) return;

try {
await GroupService.instance.transferOwnership(
group.id,
selectedUid,
);

if (!mounted) return;

ScaffoldMessenger.of(context).showSnackBar(
SnackBar(
content: Text('Ownership transferred to $selectedMember.'),
),
);
} catch (e) {
if (!mounted) return;

ScaffoldMessenger.of(context).showSnackBar(
SnackBar(content: Text(friendlyError(e))),
);
}
}

Future<void> _removeMember(
Group group,
String memberUid,
String name,
) async {
final ok = await confirmDialog(
context,
title: 'Remove member?',
message:
'Are you sure you want to remove "$name" from "${group.name}"? '
'They will no longer have access to this group. '
'Their blood request history will be preserved.',
confirmText: 'Remove',
);

if (!mounted || !ok) return;

final messenger = ScaffoldMessenger.of(context);

try {
await GroupService.instance.removeMember(group.id, memberUid);

if (!mounted) return;

messenger.showSnackBar(
SnackBar(content: Text('$name was removed from the group.')),
);
} catch (e) {
if (!mounted) return;

messenger.showSnackBar(
SnackBar(content: Text(friendlyError(e))),
);
}
}

Future<void> _leave(Group group) async {
final ok = await confirmDialog(
context,
title: 'Leave group?',
message:
'You will no longer see "${group.name}". '
'You can join again with the invite code.',
confirmText: 'Leave',
);

if (!mounted || !ok) return;

final navigator = Navigator.of(context);
final messenger = ScaffoldMessenger.of(context);

try {
await GroupService.instance.leaveGroup(group.id);

if (!mounted) return;

navigator.pop();

messenger.showSnackBar(
const SnackBar(content: Text('You left the group')),
);
} catch (e) {
if (!mounted) return;

messenger.showSnackBar(
SnackBar(content: Text(friendlyError(e))),
);
}
}

@override
Widget build(BuildContext context) {
final myUid = FirebaseAuth.instance.currentUser?.uid;

return Scaffold(
appBar: redAppBar('Group'),
body: SafeArea(
child: StreamBuilder<Group?>(
stream: _stream,
builder: (context, snap) {
if (snap.hasError) {
return EmptyState(
icon: Icons.lock_outline,
message: friendlyError(snap.error!),
);
}

if (snap.connectionState == ConnectionState.waiting) {
return const LoadingView();
}

final group = snap.data;

if (group == null) {
return const EmptyState(
icon: Icons.groups,
message: 'This group no longer exists.',
);
}

final isOwner = myUid != null && myUid == group.ownerId;

final entries = group.members.entries.toList()
..sort(
(a, b) => a.value.toLowerCase().compareTo(
b.value.toLowerCase(),
),
);

return Center(
child: ConstrainedBox(
constraints: const BoxConstraints(maxWidth: 700),
child: ListView(
padding: const EdgeInsets.all(16),
children: [
Container(
padding: const EdgeInsets.all(18),
decoration: cardDecoration(),
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Row(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Expanded(
child: Text(
group.name,
style: const TextStyle(
fontSize: 22,
fontWeight: FontWeight.bold,
color: kText,
),
),
),
if (isOwner)
IconButton(
tooltip: 'Rename group',
onPressed: () => _renameGroup(group),
icon: const Icon(
Icons.edit_outlined,
color: kRed,
),
),
],
),
const SizedBox(height: 14),
const Text(
'Invite code',
style: TextStyle(
color: kMuted,
fontSize: 13,
),
),
Row(
children: [
Text(
group.inviteCode,
style: const TextStyle(
fontSize: 28,
fontWeight: FontWeight.bold,
letterSpacing: 5,
color: kRed,
),
),
const Spacer(),
IconButton(
tooltip: 'Copy code',
icon: const Icon(
Icons.copy,
color: kRed,
),
onPressed: () async {
await Clipboard.setData(
ClipboardData(text: group.inviteCode),
);

if (!mounted) return;

showMessage(context, 'Invite code copied');
},
),
],
),
],
),
),
if (isOwner) ...[
const SizedBox(height: 12),
SizedBox(
height: 50,
child: OutlinedButton.icon(
onPressed: () => _transferOwnership(group),
icon: const Icon(
Icons.admin_panel_settings_outlined,
),
label: const Text('Transfer Ownership'),
),
),
const SizedBox(height: 12),
Container(
decoration: cardDecoration(),
child: SwitchListTile(
value: group.isPublic,
onChanged: (value) => _setPublic(group, value),
secondary: const Icon(Icons.public, color: kRed),
title: const Text('Public community'),
subtitle: Text(
group.isPublic
? (group.city.isEmpty
? 'Anyone can find this group in Discover Communities and join it.'
: 'Public in ${group.city}. Anyone can find this group in Discover Communities and join it.')
: 'Private. People can join only with the invite code.',
),
),
),
],
SectionTitle('Members (${group.memberIds.length})'),
Container(
decoration: cardDecoration(),
child: Column(
children: [
for (var i = 0; i < entries.length; i++) ...[
if (i > 0) const Divider(height: 1),
Padding(
padding: const EdgeInsets.symmetric(
horizontal: 12,
vertical: 10,
),
child: Row(
children: [
const Icon(
Icons.person,
color: kMuted,
),
const SizedBox(width: 12),
Expanded(
child: Column(
crossAxisAlignment:
CrossAxisAlignment.start,
children: [
Text(
entries[i].key == myUid
? '${entries[i].value} (you)'
    : entries[i].value,
style: const TextStyle(
fontSize: 15.5,
color: kText,
),
),
if (entries[i].key == group.ownerId)
const Padding(
padding: EdgeInsets.only(top: 4),
child: Tag(
'Owner',
kRed,
kRedLight,
),
),
],
),
),
if (isOwner &&
entries[i].key != group.ownerId)
IconButton(
tooltip: 'Remove member',
onPressed: () => _removeMember(
group,
entries[i].key,
entries[i].value,
),
icon: const Icon(
Icons.person_remove_outlined,
color: kRed,
),
),
],
),
),
],
],
),
),
const SizedBox(height: 18),
SizedBox(
height: 50,
child: FilledButton.icon(
onPressed: () {
Navigator.push(
context,
MaterialPageRoute(
builder: (_) => DonorProfileScreen(
groupId: group.id,
),
),
);
},
icon: const Icon(Icons.bloodtype),
label: const Text('Become a Donor'),
),
),
const SizedBox(height: 12),
SizedBox(
height: 50,
child: OutlinedButton.icon(
onPressed: () {
Navigator.push(
context,
MaterialPageRoute(
builder: (_) => DonorListScreen(
groupId: group.id,
),
),
);
},
icon: const Icon(Icons.people_alt_outlined),
label: const Text('View Donors'),
),
),
const SizedBox(height: 12),
SizedBox(
height: 50,
child: FilledButton.icon(
onPressed: () {
Navigator.push(
context,
MaterialPageRoute(
builder: (_) => CreateRequestScreen(
groupId: group.id,
),
),
);
},
icon: const Icon(Icons.bloodtype_outlined),
label: const Text('Request Blood'),
),
),
const SizedBox(height: 12),
SizedBox(
height: 50,
child: OutlinedButton.icon(
onPressed: () {
Navigator.push(
context,
MaterialPageRoute(
builder: (_) => RequestListScreen(
groupId: group.id,
),
),
);
},
icon: const Icon(Icons.list_alt_outlined),
label: const Text('View Blood Requests'),
),
),
const SizedBox(height: 18),
SizedBox(
height: 50,
child: FilledButton.icon(
onPressed: () async {
final navigator = Navigator.of(context);

await AppState.instance.select(group.id);

if (!mounted) return;

navigator.pop();
},
icon: const Icon(Icons.check),
label: const Text('Use this group'),
),
),
const SizedBox(height: 10),
SizedBox(
height: 48,
child: OutlinedButton.icon(
onPressed:
widget.canLeave ? () => _leave(group) : null,
icon: const Icon(Icons.exit_to_app),
label: Text(
widget.canLeave
? 'Leave group'
    : 'Cannot leave your only group',
),
),
),
],
),
),
);
},
),
),
);
}
}

/// This dialog owns its controller and disposes it with its own lifecycle.
class _RenameGroupDialog extends StatefulWidget {
final String initialName;

const _RenameGroupDialog({
required this.initialName,
});

@override
State<_RenameGroupDialog> createState() => _RenameGroupDialogState();
}

class _RenameGroupDialogState extends State<_RenameGroupDialog> {
late final TextEditingController _controller;

@override
void initState() {
super.initState();
_controller = TextEditingController(text: widget.initialName);
}

@override
void dispose() {
_controller.dispose();
super.dispose();
}

@override
Widget build(BuildContext context) {
return AlertDialog(
title: const Text('Rename group'),
content: TextField(
controller: _controller,
autofocus: true,
maxLength: 60,
textCapitalization: TextCapitalization.words,
decoration: const InputDecoration(
labelText: 'Group name',
hintText: 'Enter a new group name',
border: OutlineInputBorder(),
),
),
actions: [
TextButton(
onPressed: () => Navigator.of(context).pop(),
child: const Text('Cancel'),
),
FilledButton(
onPressed: () {
Navigator.of(context).pop(_controller.text.trim());
},
child: const Text('Save'),
),
],
);
}
}

