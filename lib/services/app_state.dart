import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Remembers which group is selected (also after the app is closed).
class AppState {
  AppState._();
  static final AppState instance = AppState._();
  static const _key = 'current_group_id';

  final ValueNotifier<String?> groupId = ValueNotifier<String?>(null);

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      groupId.value = prefs.getString(_key);
    } catch (_) {
      // Not important: the first group is used if nothing is saved.
    }
  }

  Future<void> select(String id) async {
    groupId.value = id;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, id);
    } catch (_) {}
  }
}
