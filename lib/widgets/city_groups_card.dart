import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../screens/discover_communities_screen.dart';
import '../services/auth_service.dart';
import '../theme.dart';
import 'city_picker.dart';
import 'common.dart';

/// A card on the Home screen that helps beginners join a public group in
/// their city. If no city is saved yet, it asks for one first.
class CityGroupsCard extends StatefulWidget {
  const CityGroupsCard({super.key});

  @override
  State<CityGroupsCard> createState() => _CityGroupsCardState();
}

class _CityGroupsCardState extends State<CityGroupsCard> {
  bool _loading = true;
  bool _dismissed = false;
  String? _city;

  String get _prefKey =>
      'city_card_dismissed_${FirebaseAuth.instance.currentUser?.uid}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    bool dismissed = false;
    String? city;

    try {
      final prefs = await SharedPreferences.getInstance();
      dismissed = prefs.getBool(_prefKey) ?? false;

      if (!dismissed) {
        city = await AuthService.instance
            .myCity()
            .timeout(const Duration(seconds: 5));
      }
    } catch (_) {}

    if (!mounted) return;

    setState(() {
      _dismissed = dismissed;
      _city = city;
      _loading = false;
    });
  }

  Future<void> _dismiss() async {
    setState(() => _dismissed = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey, true);
    } catch (_) {}
  }

  Future<void> _saveCity(String? value) async {
    if (value == null) return;

    try {
      await AuthService.instance.setMyCity(value);

      if (!mounted) return;

      setState(() => _city = value);
    } catch (e) {
      if (!mounted) return;

      showMessage(context, friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _dismissed) return const SizedBox.shrink();

    final city = _city;

    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 16),
        decoration: cardDecoration(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.explore, color: kRed),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    city == null
                        ? 'Find public groups near you'
                        : 'Public groups in $city',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: kText,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Hide',
                  icon: const Icon(Icons.close, size: 20),
                  onPressed: _dismiss,
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: city == null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Choose your city to see public groups you can '
                          'join.',
                          style: TextStyle(color: kMuted),
                        ),
                        const SizedBox(height: 12),
                        CityPicker(
                          value: null,
                          onChanged: _saveCity,
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'New here? Join a public group in your city to '
                          'get started.',
                          style: TextStyle(color: kMuted),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          height: 46,
                          child: FilledButton.icon(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    const DiscoverCommunitiesScreen(),
                              ),
                            ),
                            icon: const Icon(Icons.groups),
                            label: const Text('Browse groups'),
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
