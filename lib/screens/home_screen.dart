
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/group.dart';
import '../services/app_state.dart';
import '../services/auth_service.dart';
import '../services/group_service.dart';
import '../services/notification_service.dart';
import '../theme.dart';
import '../widgets/city_groups_card.dart';
import '../widgets/common.dart';
import 'groups_screen.dart';
import 'notifications_screen.dart';

class HomeScreen extends StatefulWidget {
const HomeScreen({super.key});

@override
State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
late Stream<List<Group>> _groups;

bool _setupTried = false;
String? _setupError;

@override
void initState() {
super.initState();
_groups = GroupService.instance.watchMyGroups();
}

Future<void> _createFirstGroup() async {
try {
await GroupService.instance.ensureHasGroup();
} catch (e) {
if (mounted) {
setState(() {
_setupError = friendlyError(e);
});
}
}
}

Future<void> _signOut() async {
final ok = await confirmDialog(
context,
title: 'Log out?',
message: 'You can log in again at any time.',
confirmText: 'Log out',
);

if (ok && mounted) {
await AuthService.instance.signOut();
}
}

void _openGroups() {
Navigator.push(
context,
MaterialPageRoute(
builder: (_) => const GroupsScreen(),
),
);
}

void _openNotifications(String groupId) {
Navigator.push(
context,
MaterialPageRoute(
builder: (_) => NotificationsScreen(
groupId: groupId,
),
),
);
}

@override
Widget build(BuildContext context) {
return Scaffold(
appBar: redAppBar(
'BloodLink',
actions: [
ValueListenableBuilder<String?>(
valueListenable: AppState.instance.groupId,
builder: (context, selectedId, _) {
return StreamBuilder<List<Group>>(
stream: _groups,
builder: (context, snapshot) {
final groups = snapshot.data ?? [];

if (groups.isEmpty) {
return IconButton(
tooltip: 'Notifications',
icon: const Icon(
Icons.notifications_outlined,
),
onPressed: null,
);
}

final current = groups.firstWhere(
(group) => group.id == selectedId,
orElse: () => groups.first,
);

return StreamBuilder<int>(
stream: NotificationService.instance
    .watchUnreadCount(current.id),
builder: (context, unreadSnapshot) {
final unreadCount =
unreadSnapshot.data ?? 0;

return IconButton(
tooltip: unreadCount > 0
? '$unreadCount unread notifications'
    : 'Notifications',
onPressed: () {
_openNotifications(current.id);
},
icon: Stack(
clipBehavior: Clip.none,
children: [
const Icon(
Icons.notifications_outlined,
),
if (unreadCount > 0)
Positioned(
right: -7,
top: -5,
child: Container(
constraints:
const BoxConstraints(
minWidth: 18,
minHeight: 18,
),
padding:
const EdgeInsets.symmetric(
horizontal: 4,
vertical: 2,
),
decoration: BoxDecoration(
color: Colors.white,
borderRadius:
BorderRadius.circular(12),
border: Border.all(
color: kRed,
width: 1,
),
),
child: Text(
unreadCount > 99
? '99+'
    : unreadCount.toString(),
textAlign: TextAlign.center,
style: const TextStyle(
color: kRed,
fontSize: 10,
fontWeight: FontWeight.bold,
),
),
),
),
],
),
);
},
);
},
);
},
),
IconButton(
tooltip: 'Groups',
icon: const Icon(Icons.groups),
onPressed: _openGroups,
),
IconButton(
tooltip: 'Log out',
icon: const Icon(Icons.logout),
onPressed: _signOut,
),
],
),
body: SafeArea(
child: StreamBuilder<List<Group>>(
stream: _groups,
builder: (context, snap) {
if (snap.hasError) {
return ErrorView(
message: friendlyError(snap.error!),
onRetry: () {
setState(() {
_groups =
GroupService.instance.watchMyGroups();
});
},
);
}

if (!snap.hasData) {
return const LoadingView();
}

final groups = snap.data!;

if (groups.isEmpty) {
if (_setupError != null) {
return ErrorView(
message: _setupError!,
onRetry: () {
setState(() {
_setupError = null;
_setupTried = false;
});
},
);
}

if (!_setupTried) {
_setupTried = true;

WidgetsBinding.instance.addPostFrameCallback((_) {
if (mounted) {
_createFirstGroup();
}
});
}

return const LoadingView(
message: 'Setting up your group...',
);
}

return ValueListenableBuilder<String?>(
valueListenable: AppState.instance.groupId,
builder: (context, selectedId, _) {
final current = groups.firstWhere(
(group) => group.id == selectedId,
orElse: () => groups.first,
);

return _content(current, groups.length);
},
);
},
),
),
);
}

Widget _content(Group group, int groupCount) {
final user = FirebaseAuth.instance.currentUser;

final name =
(user?.displayName?.trim().isNotEmpty ?? false)
? user!.displayName!.trim()
    : (user?.email ?? 'there');

return Center(
child: ConstrainedBox(
constraints: const BoxConstraints(
maxWidth: 700,
),
child: ListView(
padding: const EdgeInsets.all(16),
children: [
Container(
padding: const EdgeInsets.all(20),
decoration: BoxDecoration(
gradient: const LinearGradient(
colors: [
Color(0xFFB71C1C),
Color(0xFFD32F2F),
],
begin: Alignment.topLeft,
end: Alignment.bottomRight,
),
borderRadius: BorderRadius.circular(18),
),
child: Row(
children: [
Expanded(
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Text(
'Hello, $name',
style: const TextStyle(
color: Colors.white,
fontSize: 20,
fontWeight: FontWeight.bold,
),
),
const SizedBox(height: 6),
const Text(
'You are logged in. Your groups are saved online.',
style: TextStyle(
color: Colors.white,
fontSize: 13.5,
),
),
],
),
),
const SizedBox(width: 12),
Container(
width: 56,
height: 56,
decoration: const BoxDecoration(
color: Colors.white,
shape: BoxShape.circle,
),
child: const Icon(
Icons.bloodtype,
color: kRed,
size: 32,
),
),
],
),
),
const CityGroupsCard(),
const SectionTitle('Current group'),
Container(
padding: const EdgeInsets.all(16),
decoration: cardDecoration(),
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Row(
children: [
const Icon(
Icons.groups,
color: kRed,
),
const SizedBox(width: 10),
Expanded(
child: Text(
group.name,
style: const TextStyle(
fontSize: 19,
fontWeight: FontWeight.bold,
color: kText,
),
),
),
],
),
const SizedBox(height: 4),
Text(
'${group.memberIds.length} ${group.memberIds.length == 1 ? 'member' : 'members'}',
style: const TextStyle(
color: kMuted,
),
),
const Divider(height: 28),
const Text(
'Invite code',
style: TextStyle(
color: kMuted,
fontSize: 13,
),
),
const SizedBox(height: 4),
Row(
children: [
Text(
group.inviteCode,
style: const TextStyle(
fontSize: 26,
fontWeight: FontWeight.bold,
letterSpacing: 4,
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
ClipboardData(
text: group.inviteCode,
),
);

if (!mounted) return;

showMessage(
context,
'Invite code copied',
);
},
),
],
),
const Text(
'Share this code so family or friends can join this group.',
style: TextStyle(
color: kMuted,
fontSize: 12.5,
),
),
],
),
),
const SizedBox(height: 14),
SizedBox(
height: 48,
child: OutlinedButton.icon(
onPressed: _openGroups,
icon: const Icon(Icons.swap_horiz),
label: Text(
groupCount > 1
? 'Switch or manage groups ($groupCount)'
    : 'Create or join a group',
),
),
),
const SizedBox(height: 14),
Container(
padding: const EdgeInsets.all(14),
decoration: BoxDecoration(
color: kOrangeLight,
borderRadius: BorderRadius.circular(14),
),
child: const Row(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Icon(
Icons.info_outline,
color: kOrange,
),
SizedBox(width: 10),
Expanded(
child: Text(
'Your BloodLink groups are ready. Use the notification bell to view blood request alerts.',
style: TextStyle(
color: kOrange,
),
),
),
],
),
),
],
),
),
);
}
}

