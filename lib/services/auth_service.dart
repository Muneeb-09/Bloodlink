import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'group_service.dart';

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
  }) async {
    registering.value = true;
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
          email: email.trim(), password: password);
      final user = cred.user!;
      final cleanName = name.trim();
      await user.updateDisplayName(cleanName);

      // If these two steps fail, the Home screen creates the group later.
      try {
        await _db.collection('users').doc(user.uid).set({
          'name': cleanName,
          'email': email.trim(),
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

  Future<void> login(String email, String password) async {
    await _auth.signInWithEmailAndPassword(
        email: email.trim(), password: password);
  }

  Future<void> resetPassword(String email) async {
    await _auth.sendPasswordResetEmail(email: email.trim());
  }

  Future<void> signOut() => _auth.signOut();
}
