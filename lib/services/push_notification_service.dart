import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

class PushNotificationService {
  PushNotificationService._();

  static final PushNotificationService instance =
  PushNotificationService._();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  StreamSubscription<String>? _tokenRefreshSubscription;
  StreamSubscription<User?>? _authSubscription;

  String? _registeredUserId;
  bool _initialized = false;

  /// Initializes push notifications without preventing the app from opening.
  Future<void> initialize() async {
    if (_initialized) {
      debugPrint('FCM: Service already initialized.');
      return;
    }

    _initialized = true;
    debugPrint('FCM: Initializing push notification service.');

    _authSubscription = _auth.authStateChanges().listen(
          (user) {
        if (user == null) {
          debugPrint('FCM: No authenticated user.');
          _registeredUserId = null;
          return;
        }

        debugPrint('FCM: Authenticated user detected.');

        unawaited(_registerTokenSafely(user.uid));
      },
      onError: (Object error) {
        debugPrint('FCM: Auth state listener failed: $error');
      },
    );

    _tokenRefreshSubscription = _messaging.onTokenRefresh.listen(
          (token) {
        debugPrint('FCM: Token refresh event received.');

        final user = _auth.currentUser;

        if (user == null) {
          debugPrint('FCM: Cannot save refreshed token; no user.');
          return;
        }

        if (token.isEmpty) {
          debugPrint('FCM: Refreshed token is empty.');
          return;
        }

        unawaited(
          _saveTokenSafely(
            userId: user.uid,
            token: token,
          ),
        );
      },
      onError: (Object error) {
        debugPrint('FCM: Token refresh listener failed: $error');
      },
    );

    final user = _auth.currentUser;

    if (user != null) {
      debugPrint('FCM: Existing session detected.');
      await _registerTokenSafely(user.uid);
    } else {
      debugPrint('FCM: No existing session; waiting for login.');
    }
  }

  /// Requests permission and registers the device token.
  Future<void> _registerTokenSafely(String userId) async {
    if (_registeredUserId == userId) {
      debugPrint('FCM: Token already registered for this session.');
      return;
    }

    try {
      debugPrint('FCM: Requesting notification permission.');

      final settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );

      debugPrint(
        'FCM: Permission status: '
            '${settings.authorizationStatus}',
      );

      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        debugPrint('FCM: Notification permission denied.');
        return;
      }

      if (_auth.currentUser?.uid != userId) {
        debugPrint('FCM: User changed before token registration.');
        return;
      }

      debugPrint('FCM: Requesting device token.');

      final token = await _messaging.getToken();

      if (token == null || token.isEmpty) {
        debugPrint('FCM: getToken returned an empty token.');
        return;
      }

      debugPrint('FCM: Device token obtained successfully.');

      if (_auth.currentUser?.uid != userId) {
        debugPrint('FCM: User changed after token retrieval.');
        return;
      }

      await _saveTokenSafely(
        userId: userId,
        token: token,
      );
    } catch (error, stackTrace) {
      debugPrint('FCM: TOKEN REGISTRATION FAILED: $error');
      debugPrint('FCM: STACK TRACE: $stackTrace');
    }
  }

  /// Saves the device token in the signed-in user's document.
  Future<void> _saveTokenSafely({
    required String userId,
    required String token,
  }) async {
    try {
      if (_auth.currentUser?.uid != userId) {
        debugPrint('FCM: User changed; skipping token save.');
        return;
      }

      debugPrint('FCM: Saving device token to Firestore.');

      await _db.collection('users').doc(userId).set({
        'fcmTokens': FieldValue.arrayUnion([token]),
        'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      _registeredUserId = userId;

      debugPrint('FCM: Device token saved successfully.');
    } catch (error, stackTrace) {
      debugPrint('FCM: FIRESTORE TOKEN SAVE FAILED: $error');
      debugPrint('FCM: STACK TRACE: $stackTrace');
    }
  }

  /// Removes this device's token from the current user's document.
  Future<void> removeCurrentToken() async {
    final user = _auth.currentUser;

    if (user == null) {
      debugPrint('FCM: Cannot remove token; no authenticated user.');
      return;
    }

    try {
      final token = await _messaging.getToken();

      if (token == null || token.isEmpty) {
        debugPrint('FCM: No token available to remove.');
        return;
      }

      await _db.collection('users').doc(user.uid).update({
        'fcmTokens': FieldValue.arrayRemove([token]),
      });

      _registeredUserId = null;

      debugPrint('FCM: Device token removed from Firestore.');
    } catch (error, stackTrace) {
      debugPrint('FCM: TOKEN REMOVAL FAILED: $error');
      debugPrint('FCM: STACK TRACE: $stackTrace');
    }
  }

  /// Releases service listeners.
  Future<void> dispose() async {
    await _tokenRefreshSubscription?.cancel();
    await _authSubscription?.cancel();

    _tokenRefreshSubscription = null;
    _authSubscription = null;

    _registeredUserId = null;
    _initialized = false;

    debugPrint('FCM: Push notification service disposed.');
  }
}