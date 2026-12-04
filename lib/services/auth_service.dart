import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../data/verification_config.dart';
import 'group_service.dart';
import 'push_notification_service.dart';

class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// True while a new account is being set up (the app shows a loading screen).
  final ValueNotifier<bool> registering = ValueNotifier<bool>(false);

  User? get currentUser => _auth.currentUser;
  Stream<User?> get authChanges => _auth.authStateChanges();

  Future<void> register({
    required String name,
    required String email,
    required String password,
    String? city,
  }) async {
    registering.value = true;
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
          email: email.trim(), password: password);
      final user = cred.user!;
      final cleanName = name.trim();
      await user.updateDisplayName(cleanName);

      // Ask the new user to confirm that the email address is theirs.
      try {
        await user.sendEmailVerification();
      } catch (_) {}

      // If these two steps fail, the Home screen creates the group later.
      try {
        await _db.collection('users').doc(user.uid).set({
          'name': cleanName,
          'email': email.trim(),
          if (city != null && city.trim().isNotEmpty) 'city': city.trim(),
          'createdAt': FieldValue.serverTimestamp(),
        });
        final first = cleanName.split(' ').first;
        await GroupService.instance
            .createGroup("$first's donors", ownerName: cleanName);
      } catch (_) {}
    } finally {
      registering.value = false;
    }
  }

  /// True if the signed-in user must still verify their email address.
  /// Accounts created before [kVerifyAccountsCreatedAfter] are not asked.
  bool get needsEmailVerification {
    final user = _auth.currentUser;

    if (user == null || user.emailVerified) return false;

    final created = user.metadata.creationTime;

    if (created == null) return false;

    return created.isAfter(kVerifyAccountsCreatedAfter);
  }

  /// Reloads the user from Firebase and says whether the email is verified.
  Future<bool> refreshEmailVerified() async {
    final user = _auth.currentUser;

    if (user == null) return false;

    await user.reload();

    return _auth.currentUser?.emailVerified ?? false;
  }

  Future<void> sendVerificationEmail() async {
    final user = _auth.currentUser;

    if (user == null) return;

    await user.sendEmailVerification();
  }

  /// The city the user chose, or null if none was saved yet.
  Future<String?> myCity() async {
    final user = _auth.currentUser;
    if (user == null) return null;

    final snap = await _db.collection('users').doc(user.uid).get();
    final city = snap.data()?['city'];

    if (city is String && city.trim().isNotEmpty) {
      return city.trim();
    }

    return null;
  }

  Future<void> setMyCity(String city) async {
    final user = _auth.currentUser;
    if (user == null) return;

    await _db
        .collection('users')
        .doc(user.uid)
        .set({'city': city.trim()}, SetOptions(merge: true));
  }

  Future<void> login(String email, String password) async {
    await _auth.signInWithEmailAndPassword(
        email: email.trim(), password: password);
  }

  Future<void> resetPassword(String email) async {
    await _auth.sendPasswordResetEmail(email: email.trim());
  }

  Future<void> signOut() async {
    // Unlink this device from the account that is logging out. The time
    // limit stops a missing internet connection from blocking logout.
    try {
      await PushNotificationService.instance
          .removeCurrentToken()
          .timeout(const Duration(seconds: 5));
    } catch (_) {}
    await _auth.signOut();
  }
}
