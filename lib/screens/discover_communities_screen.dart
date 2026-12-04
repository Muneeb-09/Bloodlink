import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../data/cities.dart';
import '../data/demo_config.dart';
import '../models/group.dart';
import '../services/app_state.dart';
import '../services/auth_service.dart';
import '../services/group_service.dart';
import '../theme.dart';
import '../widgets/city_picker.dart';
import '../widgets/common.dart';

/// Lists public groups ("communities") that anyone can join directly.
/// It starts with the user's own city, and "All cities" shows the rest.
/// Private groups still need the 6-character invite code.
class DiscoverCommunitiesScreen extends StatefulWidget {
  const DiscoverCommunitiesScreen({super.key});

  @override
  State<DiscoverCommunitiesScreen> createState() =>
      _DiscoverCommunitiesScreenState();
}

class _DiscoverCommunitiesScreenState
    extends State<DiscoverCommunitiesScreen> {
  final TextEditingController _search = TextEditingController();
  late Future<List<Group>> _future;
  String? _joiningId;

  String _city = kAllCities;
  String? _myCity;
  bool _cityReady = false;

  @override
  void initState() {
    super.initState();
    _future = GroupService.instance.fetchPublicGroups();
    _loadMyCity();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadMyCity() async {
    String? city;

    try {
      city = await AuthService.instance
          .myCity()
          .timeout(const Duration(seconds: 5));
    } catch (_) {
      city = null;
    }

    if (!mounted) return;

    setState(() {
      _myCity = city;
      if (city != null) _city = city;
      _cityReady = true;
    });
  }

  void _reload() {
    setState(() {
      _future = GroupService.instance.fetchPublicGroups();
    });
  }

  Future<void> _join(Group group) async {
    setState(() => _joiningId = group.id);

    try {
      final id = await GroupService.instance.joinPublicGroup(group);
      await AppState.instance.select(id);

      if (!mounted) return;

      showMessage(context, 'You joined ${group.name}');
      _reload();
    } catch (e) {
      if (!mounted) return;

      showMessage(context, friendlyError(e));
    } finally {
      if (mounted) {
        setState(() => _joiningId = null);
      }
    }
  }

  /// DEMO ONLY: creates sample public groups for every city.
  Future<void> _addSamples() async {
    final ok = await confirmDialog(
      context,
      title: 'Add sample communities?',
      message:
          'This creates 2 public sample groups for every city (about 38 groups), owned by THIS account. Use a separate demo account, not your main one. It takes about a minute.',
      confirmText: 'Add samples',
    );

    if (!ok || !mounted) return;

    final progress = ValueNotifier<String>('Starting...');

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: ValueListenableBuilder<String>(
            valueListenable: progress,
            builder: (context, text, _) => Row(
              children: [
                const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 3),
                ),
                const SizedBox(width: 16),
                Expanded(child: Text(text)),
              ],
            ),
          ),
        ),
      ),
    );

    String result;

    try {
      final created = await GroupService.instance.createSampleCommunities(
        onProgress: (done, total) {
          progress.value = 'Creating $done of $total...';
        },
      );

      result = created == 0
          ? 'Sample communities already exist.'
          : 'Added $created sample communities.';
    } catch (e) {
      result = friendlyError(e);
    }

    if (!mounted) return;

    Navigator.of(context, rootNavigator: true).pop();
    progress.dispose();

    showMessage(context, result);
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final myUid = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      appBar: redAppBar('Discover Communities'),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: CityPicker(
                    label: 'City',
                    includeAll: true,
                    value: _city,
                    onChanged: (value) =>
                        setState(() => _city = value ?? kAllCities),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: TextField(
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    decoration: fieldDecoration(
                      'Search communities',
                      Icons.search,
                      suffix: _search.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear',
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _search.clear();
                                setState(() {});
                              },
                            ),
                    ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(18, 0, 18, 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Public communities can be joined directly. '
                      'Private groups need an invite code.',
                      style: TextStyle(color: kMuted, fontSize: 13),
                    ),
                  ),
                ),
                Expanded(
                  child: !_cityReady
                      ? const LoadingView()
                      : FutureBuilder<List<Group>>(
                          future: _future,
                          builder: (context, snap) {
                            if (snap.connectionState !=
                                ConnectionState.done) {
                              return const LoadingView();
                            }

                            if (snap.hasError) {
                              return ErrorView(
                                message: friendlyError(snap.error!),
                                onRetry: _reload,
                              );
                            }

                            final query = _search.text.trim().toLowerCase();
                            final all = snap.data ?? const <Group>[];

                            final groups = all.where((g) {
                              final cityOk =
                                  _city == kAllCities || g.city == _city;
                              final nameOk = query.isEmpty ||
                                  g.name.toLowerCase().contains(query);
                              return cityOk && nameOk;
                            }).toList();

                            // With "All cities", groups from the user's own
                            // city come first.
                            if (_city == kAllCities && _myCity != null) {
                              groups.sort((a, b) {
                                final aMine = a.city == _myCity ? 0 : 1;
                                final bMine = b.city == _myCity ? 0 : 1;
                                if (aMine != bMine) return aMine - bMine;
                                return a.name
                                    .toLowerCase()
                                    .compareTo(b.name.toLowerCase());
                              });
                            }

                            if (groups.isEmpty) {
                              return _emptyView(query);
                            }

                            return ListView.separated(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 4, 16, 16),
                              itemCount: groups.length,
                              separatorBuilder: (context, index) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (context, index) {
                                final g = groups[index];

                                return _CommunityTile(
                                  group: g,
                                  joined: myUid != null &&
                                      g.memberIds.contains(myUid),
                                  busy: _joiningId == g.id,
                                  onJoin: _joiningId == null
                                      ? () => _join(g)
                                      : null,
                                );
                              },
                            );
                          },
                        ),
                ),
                if (kShowDemoTools)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: TextButton.icon(
                      onPressed: _addSamples,
                      icon: const Icon(Icons.science_outlined, size: 18),
                      label: const Text('Demo tools: add sample communities'),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _emptyView(String query) {
    final inCity = _city != kAllCities;

    final message = query.isNotEmpty
        ? 'No communities match "$query".'
        : inCity
            ? 'No public communities in $_city yet.'
            : 'No public communities yet.\n'
                'A group owner can make a group public '
                'from the group page.';

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.explore_outlined,
              size: 56,
              color: Color(0xFFBBBBBB),
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: kMuted, fontSize: 15),
            ),
            if (inCity) ...[
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => setState(() => _city = kAllCities),
                child: const Text('Show all cities'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CommunityTile extends StatelessWidget {
  final Group group;
  final bool joined;
  final bool busy;
  final VoidCallback? onJoin;

  const _CommunityTile({
    required this.group,
    required this.joined,
    required this.busy,
    required this.onJoin,
  });

  @override
  Widget build(BuildContext context) {
    final count = group.memberIds.length;
    final members = '$count ${count == 1 ? 'member' : 'members'}';

    return Container(
      decoration: cardDecoration(),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: const BoxDecoration(
              color: kRedLight,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.public, color: kRed),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  group.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: kText,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  group.city.isEmpty ? members : '$members · ${group.city}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: kMuted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (joined)
            const Tag('Joined', kGreen, kGreenLight)
          else
            SizedBox(
              width: 84,
              height: 40,
              child: FilledButton(
                onPressed: onJoin,
                child: busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Join'),
              ),
            ),
        ],
      ),
    );
  }
}
