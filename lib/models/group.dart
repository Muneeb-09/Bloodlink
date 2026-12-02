import 'package:cloud_firestore/cloud_firestore.dart';

/// A shared donor group (family, class, society...).
class Group {
  final String id;
  final String name;
  final String ownerId;
  final String inviteCode;
  final List<String> memberIds;
  final Map<String, String> members; // uid -> display name
  final int waitingDays;

  const Group({
    required this.id,
    required this.name,
    required this.ownerId,
    required this.inviteCode,
    required this.memberIds,
    required this.members,
    required this.waitingDays,
  });

  factory Group.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    final rawMembers = (d['members'] as Map?) ?? {};
    return Group(
      id: doc.id,
      name: (d['name'] as String?) ?? 'Group',
      ownerId: (d['ownerId'] as String?) ?? '',
      inviteCode: (d['inviteCode'] as String?) ?? '',
      memberIds: List<String>.from((d['memberIds'] as List?) ?? const []),
      members: {
        for (final e in rawMembers.entries) e.key.toString(): e.value.toString(),
      },
      waitingDays: (d['waitingDays'] as num?)?.toInt() ?? 90,
    );
  }
}

/// An error with a message that is safe to show to the user.
class GroupException implements Exception {
  final String message;
  const GroupException(this.message);

  @override
  String toString() => message;
}
