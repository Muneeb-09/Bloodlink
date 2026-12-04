import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../data/cities.dart';
import '../models/group.dart';

/// Everything about groups: create, join, leave, rename, remove members,
/// transfer ownership, and list.
class GroupService {
  GroupService._();

  static final GroupService instance = GroupService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String get uid {
    final currentUser = _auth.currentUser;

    if (currentUser == null) {
      throw const GroupException('Please sign in and try again.');
    }

    return currentUser.uid;
  }

  String get userName {
    final user = _auth.currentUser;

    if (user == null) {
      return 'Member';
    }

    final name = user.displayName;

    if (name != null && name.trim().isNotEmpty) {
      return name.trim();
    }

    return user.email ?? 'Member';
  }

  /// All groups the logged-in user belongs to, with live updates.
  Stream<List<Group>> watchMyGroups() {
    return _db
        .collection('groups')
        .where('memberIds', arrayContains: uid)
        .snapshots()
        .map((snapshot) {
      final groups =
      snapshot.docs.map((doc) => Group.fromDoc(doc)).toList();

      groups.sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );

      return groups;
    });
  }

  /// Watches one group's details.
  Stream<Group?> watchGroup(String groupId) {
    return _db
        .collection('groups')
        .doc(groupId)
        .snapshots()
        .map((snapshot) {
      return snapshot.exists ? Group.fromDoc(snapshot) : null;
    });
  }

  static const _codeChars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  Future<String> _newInviteCode() async {
    final random = Random.secure();

    for (var attempt = 0; attempt < 8; attempt++) {
      final code = String.fromCharCodes(
        Iterable.generate(
          6,
              (_) => _codeChars.codeUnitAt(
            random.nextInt(_codeChars.length),
          ),
        ),
      );

      final snapshot = await _db.collection('invites').doc(code).get();

      if (!snapshot.exists) {
        return code;
      }
    }

    throw const GroupException(
      'Could not create an invite code. Try again.',
    );
  }

  /// Creates a group with the current user as owner and first member.
  Future<String> createGroup(
      String name, {
        String? ownerName,
      }) async {
    final cleanName = name.trim();

    if (cleanName.isEmpty) {
      throw const GroupException('Please enter a group name.');
    }

    final code = await _newInviteCode();
    final groupRef = _db.collection('groups').doc();
    final batch = _db.batch();

    batch.set(groupRef, {
      'name': cleanName,
      'ownerId': uid,
      'memberIds': [uid],
      'members': {
        uid: ownerName ?? userName,
      },
      'inviteCode': code,
      'waitingDays': 90,
      'createdAt': FieldValue.serverTimestamp(),
    });

    batch.set(
      _db.collection('invites').doc(code),
      {'groupId': groupRef.id},
    );

    await batch.commit();

    return groupRef.id;
  }

  /// Joins a group with an invite code.
  /// Returns the group ID.
  Future<String> joinGroup(String rawCode) async {
    final code = rawCode.trim().toUpperCase();

    if (code.isEmpty) {
      throw const GroupException('Please enter the invite code.');
    }

    final inviteSnapshot =
    await _db.collection('invites').doc(code).get();

    if (!inviteSnapshot.exists) {
      throw const GroupException('No group found with this code.');
    }

    final inviteData = inviteSnapshot.data();

    if (inviteData == null || inviteData['groupId'] is! String) {
      throw const GroupException('This invite code is invalid.');
    }

    final groupId = inviteData['groupId'] as String;

    final groupRef = _db.collection('groups').doc(groupId);
    final groupSnapshot = await groupRef.get();

    if (!groupSnapshot.exists) {
      throw const GroupException(
        'This group no longer exists. Ask for a new invite code.',
      );
    }

    final groupData = groupSnapshot.data()!;

    final memberIds = List<String>.from(
      groupData['memberIds'] as List? ?? [],
    );

    if (memberIds.contains(uid)) {
      throw const GroupException('You are already in this group.');
    }

    await groupRef.update({
      'memberIds': FieldValue.arrayUnion([uid]),
      'members.$uid': userName,
      'joinCode': code,
    });

    return groupId;
  }

  /// Public groups ("communities") that any signed-in user can discover.
  /// Filters on one field only, so no Firestore index is needed.
  Future<List<Group>> fetchPublicGroups() async {
    final snapshot = await _db
        .collection('groups')
        .where('isPublic', isEqualTo: true)
        .limit(100)
        .get();

    final groups = snapshot.docs.map((doc) => Group.fromDoc(doc)).toList();

    groups.sort(
      (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );

    return groups;
  }

  /// Joins a public group directly, without an invite code.
  /// It re-checks that the group is still public first.
  /// Returns the group ID.
  Future<String> joinPublicGroup(Group group) async {
    final groupRef = _db.collection('groups').doc(group.id);
    final fresh = await groupRef.get();
    final data = fresh.data();

    if (!fresh.exists || data == null || data['isPublic'] != true) {
      throw const GroupException(
        'This community is no longer public. Ask the owner for the invite code.',
      );
    }

    final memberIds = List<String>.from(data['memberIds'] as List? ?? []);

    if (memberIds.contains(uid)) {
      throw const GroupException('You are already in this group.');
    }

    await groupRef.update({
      'memberIds': FieldValue.arrayUnion([uid]),
      'members.$uid': userName,
    });

    return group.id;
  }

  /// DEMO ONLY: creates public sample groups, two for every city, owned by
  /// the signed-in account. Names end with "(Sample)" so nobody mistakes them
  /// for real communities. Groups that already exist are skipped, so it is
  /// safe to run twice. Returns how many groups were created.
  Future<int> createSampleCommunities({
    void Function(int done, int total)? onProgress,
  }) async {
    final existing = (await fetchPublicGroups())
        .map((g) => g.name.toLowerCase())
        .toSet();

    const templates = [
      '{city} Blood Donors (Sample)',
      '{city} Emergency Blood Network (Sample)',
    ];

    final plan = <Map<String, String>>[];

    for (final city in kCities) {
      if (city == 'Other') continue;

      for (final template in templates) {
        final name = template.replaceAll('{city}', city);

        if (!existing.contains(name.toLowerCase())) {
          plan.add({'name': name, 'city': city});
        }
      }
    }

    var done = 0;
    onProgress?.call(done, plan.length);

    for (final item in plan) {
      final id = await createGroup(item['name']!);
      await setPublic(id, true, city: item['city']);

      done++;
      onProgress?.call(done, plan.length);
    }

    return plan.length;
  }

  /// Makes a group public or private. When making it public, [city] is
  /// saved so new members can find it by city.
  ///
  /// Only the current group owner may perform this operation.
  Future<void> setPublic(
    String groupId,
    bool isPublic, {
    String? city,
  }) async {
    final groupRef = _db.collection('groups').doc(groupId);

    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(groupRef);

      if (!snapshot.exists) {
        throw const GroupException('This group no longer exists.');
      }

      final data = snapshot.data()!;

      if (data['ownerId'] != uid) {
        throw const GroupException(
          'Only the group owner can change this setting.',
        );
      }

      transaction.update(groupRef, {
        'isPublic': isPublic,
        if (isPublic && city != null && city.trim().isNotEmpty)
          'city': city.trim(),
      });
    });
  }

  /// Changes the group's name.
  ///
  /// Only the current group owner may perform this operation.
  Future<void> renameGroup(
      String groupId,
      String newName,
      ) async {
    final cleanName = newName.trim();

    if (cleanName.isEmpty) {
      throw const GroupException('Please enter a group name.');
    }

    if (cleanName.length > 60) {
      throw const GroupException(
        'Group names cannot exceed 60 characters.',
      );
    }

    final groupRef = _db.collection('groups').doc(groupId);

    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(groupRef);

      if (!snapshot.exists) {
        throw const GroupException('This group no longer exists.');
      }

      final data = snapshot.data()!;

      if (data['ownerId'] != uid) {
        throw const GroupException(
          'Only the group owner can change the group name.',
        );
      }

      transaction.update(groupRef, {
        'name': cleanName,
      });
    });
  }

  /// Transfers ownership to another existing group member.
  ///
  /// The current owner remains a member after the transfer.
  /// The new owner receives group-management permissions.
  /// Donor profiles and blood request history are preserved.
  Future<void> transferOwnership(
      String groupId,
      String newOwnerUid,
      ) async {
    if (newOwnerUid.trim().isEmpty) {
      throw const GroupException('Please select a new group owner.');
    }

    if (newOwnerUid == uid) {
      throw const GroupException(
        'You are already the owner of this group.',
      );
    }

    final groupRef = _db.collection('groups').doc(groupId);

    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(groupRef);

      if (!snapshot.exists) {
        throw const GroupException('This group no longer exists.');
      }

      final data = snapshot.data()!;

      if (data['ownerId'] != uid) {
        throw const GroupException(
          'Only the current group owner can transfer ownership.',
        );
      }

      final memberIds = List<String>.from(
        data['memberIds'] as List? ?? [],
      );

      if (!memberIds.contains(uid)) {
        throw const GroupException(
          'You must be a group member to transfer ownership.',
        );
      }

      if (!memberIds.contains(newOwnerUid)) {
        throw const GroupException(
          'The new owner must already be a member of this group.',
        );
      }

      final members = Map<String, dynamic>.from(
        data['members'] as Map? ?? {},
      );

      if (!members.containsKey(newOwnerUid)) {
        throw const GroupException(
          'The selected member could not be found.',
        );
      }

      transaction.update(groupRef, {
        'ownerId': newOwnerUid,
      });
    });
  }

  /// Removes a member from a group.
  ///
  /// Only the group owner can remove another member.
  /// The owner cannot remove themselves using this method.
  ///
  /// The member's group-specific donor profile is also deleted.
  /// Blood requests are intentionally preserved.
  Future<void> removeMember(
      String groupId,
      String memberUid,
      ) async {
    if (memberUid.trim().isEmpty) {
      throw const GroupException('Invalid member.');
    }

    if (memberUid == uid) {
      throw const GroupException(
        'You cannot remove yourself. Use the Leave Group option instead.',
      );
    }

    final groupRef = _db.collection('groups').doc(groupId);
    final donorRef = groupRef.collection('donors').doc(memberUid);

    await _db.runTransaction((transaction) async {
      final groupSnapshot = await transaction.get(groupRef);

      if (!groupSnapshot.exists) {
        throw const GroupException('This group no longer exists.');
      }

      final data = groupSnapshot.data()!;

      if (data['ownerId'] != uid) {
        throw const GroupException(
          'Only the group owner can remove members.',
        );
      }

      final memberIds = List<String>.from(
        data['memberIds'] as List? ?? [],
      );

      if (!memberIds.contains(memberUid)) {
        throw const GroupException(
          'This user is not a member of this group.',
        );
      }

      final members = Map<String, dynamic>.from(
        data['members'] as Map? ?? {},
      );

      memberIds.remove(memberUid);
      members.remove(memberUid);

      transaction.update(groupRef, {
        'memberIds': memberIds,
        'members': members,
      });

      transaction.delete(donorRef);
    });
  }

  /// Allows a regular member to leave a group.
  ///
  /// An owner must transfer ownership before leaving.
  Future<void> leaveGroup(String groupId) async {
    final groupRef = _db.collection('groups').doc(groupId);

    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(groupRef);

      if (!snapshot.exists) {
        throw const GroupException('This group no longer exists.');
      }

      final data = snapshot.data()!;

      if (data['ownerId'] == uid) {
        throw const GroupException(
          'The group owner cannot leave yet. Transfer ownership first.',
        );
      }

      final memberIds = List<String>.from(
        data['memberIds'] as List? ?? [],
      );

      if (!memberIds.contains(uid)) {
        throw const GroupException(
          'You are not a member of this group.',
        );
      }

      final members = Map<String, dynamic>.from(
        data['members'] as Map? ?? {},
      );

      memberIds.remove(uid);
      members.remove(uid);

      transaction.update(groupRef, {
        'memberIds': memberIds,
        'members': members,
      });
    });
  }

  /// Every user must have at least one group.
  /// Creates a personal group if needed.
  Future<void> ensureHasGroup() async {
    final snapshot = await _db
        .collection('groups')
        .where('memberIds', arrayContains: uid)
        .limit(1)
        .get(const GetOptions(source: Source.server));

    if (snapshot.docs.isEmpty) {
      await createGroup('My donors');
    }
  }
}
