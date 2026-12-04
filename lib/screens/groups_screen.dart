import 'package:flutter/material.dart';
import '../models/group.dart';
import '../services/app_state.dart';
import '../services/group_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'discover_communities_screen.dart';
import 'group_detail_screen.dart';

class GroupsScreen extends StatefulWidget {
  const GroupsScreen({super.key});

  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen> {
  late Stream<List<Group>> _groups;

  @override
  void initState() {
    super.initState();
    _groups = GroupService.instance.watchMyGroups();
  }

  Future<String?> _askText({
    required String title,
    required String hint,
    required String button,
    TextCapitalization capitalization = TextCapitalization.words,
  }) {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: capitalization,
          decoration: InputDecoration(hintText: hint),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, controller.text.trim()),
              child: Text(button)),
        ],
      ),
    );
  }

  Future<void> _create() async {
    final name = await _askText(
      title: 'Create group',
      hint: 'e.g. Family, BS-IT 6, Blood society',
      button: 'Create',
    );
    if (name == null || name.isEmpty) return;
    try {
      final id = await GroupService.instance.createGroup(name);
      await AppState.instance.select(id);
      if (!mounted) return;
      showMessage(context, 'Group created');
    } catch (e) {
      if (!mounted) return;
      showMessage(context, friendlyError(e));
    }
  }

  Future<void> _join() async {
    final code = await _askText(
      title: 'Join with invite code',
      hint: '6-character code',
      button: 'Join',
      capitalization: TextCapitalization.characters,
    );
    if (code == null || code.isEmpty) return;
    try {
      final id = await GroupService.instance.joinGroup(code);
      await AppState.instance.select(id);
      if (!mounted) return;
      showMessage(context, 'You joined the group');
    } catch (e) {
      if (!mounted) return;
      showMessage(context, friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: redAppBar('My Groups'),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: Column(
              children: [
                Expanded(
                  child: StreamBuilder<List<Group>>(
                    stream: _groups,
                    builder: (context, snap) {
                      if (snap.hasError) {
                        return ErrorView(
                          message: friendlyError(snap.error!),
                          onRetry: () => setState(() {
                            _groups = GroupService.instance.watchMyGroups();
                          }),
                        );
                      }
                      if (!snap.hasData) return const LoadingView();
                      final groups = snap.data!;
                      if (groups.isEmpty) {
                        return const EmptyState(
                            icon: Icons.groups,
                            message: 'You are not in any group yet.');
                      }
                      return ValueListenableBuilder<String?>(
                        valueListenable: AppState.instance.groupId,
                        builder: (context, selectedId, _) {
                          final currentId = groups
                              .firstWhere((g) => g.id == selectedId,
                                  orElse: () => groups.first)
                              .id;
                          return ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: groups.length,
                            separatorBuilder: (context, index) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final g = groups[index];
                              return _GroupTile(
                                group: g,
                                isCurrent: g.id == currentId,
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => GroupDetailScreen(
                                      groupId: g.id,
                                      canLeave: groups.length > 1,
                                    ),
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: OutlinedButton.icon(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  const DiscoverCommunitiesScreen(),
                            ),
                          ),
                          icon: const Icon(Icons.explore),
                          label: const Text('Discover communities'),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 48,
                              child: FilledButton.icon(
                                onPressed: _create,
                                icon: const Icon(Icons.add),
                                label: const Text('Create group'),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: SizedBox(
                              height: 48,
                              child: OutlinedButton.icon(
                                onPressed: _join,
                                icon: const Icon(Icons.vpn_key),
                                label: const Text('Join with code'),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GroupTile extends StatelessWidget {
  final Group group;
  final bool isCurrent;
  final VoidCallback onTap;

  const _GroupTile({
    required this.group,
    required this.isCurrent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final count = group.memberIds.length;
    return Container(
      decoration: cardDecoration(),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: const BoxDecoration(
                      color: kRedLight, shape: BoxShape.circle),
                  child: const Icon(Icons.groups, color: kRed),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(group.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: kText)),
                      const SizedBox(height: 3),
                      Text('$count ${count == 1 ? 'member' : 'members'}',
                          style: const TextStyle(color: kMuted)),
                    ],
                  ),
                ),
                if (isCurrent) const Tag('Current', kGreen, kGreenLight),
                const SizedBox(width: 4),
                const Icon(Icons.chevron_right, color: kMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
