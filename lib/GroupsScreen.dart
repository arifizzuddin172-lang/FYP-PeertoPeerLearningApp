import 'package:flutter/material.dart';
import 'package:fyp1/AppTheme.dart';
import 'package:fyp1/CategoryChip.dart';
import 'package:fyp1/Expressive.dart';
import 'package:fyp1/GroupService.dart';
import 'package:fyp1/HubScreen.dart' show HubSectionSwitch, HubHeader;
import 'package:fyp1/MaterialFormScreen.dart' show materialSubjects;
import 'package:fyp1/NotificationsScreen.dart' show timeAgo, NotificationBell;
import 'package:fyp1/SessionsScreen.dart' show initialsOf;
import 'package:fyp1/UserProfile.dart';
import 'package:fyp1/PublicProfileScreen.dart' show openProfile;

void _snack(BuildContext context, String message, {bool error = false}) {
  final scheme = Theme.of(context).colorScheme;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        message,
        style: error ? TextStyle(color: scheme.onErrorContainer) : null,
      ),
      backgroundColor: error ? scheme.errorContainer : null,
    ),
  );
}

String _myName(BuildContext context) {
  final n = UserScope.of(context).fullName;
  return n.isEmpty ? 'A student' : n;
}

// -----------------------------------------------------------------------------
// Groups list (Hub → Groups)
// -----------------------------------------------------------------------------

enum _GroupFilter { all, mine, public, private, closed }

class GroupsTab extends StatefulWidget {
  const GroupsTab({super.key});

  @override
  State<GroupsTab> createState() => _GroupsTabState();
}

class _GroupsTabState extends State<GroupsTab> {
  final _searchController = TextEditingController();
  Stream<List<StudyGroup>>? _groups;

  /// Admins see every group, including closed ones, to manage them.
  bool _admin = false;

  Stream<List<StudyGroup>> _load() =>
      _admin ? GroupService.allGroups() : GroupService.groups();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _admin = UserScope.of(context).isAdmin;
    _groups ??= _load();
  }

  String _query = '';
  _GroupFilter _filter = _GroupFilter.all;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _retry() => setState(() => _groups = _load());

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _query = '';
      _filter = _GroupFilter.all;
    });
  }

  List<StudyGroup> _apply(List<StudyGroup> items, String uid) {
    final q = _query.trim().toLowerCase();
    return items.where((g) {
      switch (_filter) {
        case _GroupFilter.mine:
          if (!g.isMember(uid)) return false;
        case _GroupFilter.public:
          if (g.isPrivate) return false;
        case _GroupFilter.private:
          if (!g.isPrivate) return false;
        case _GroupFilter.closed:
          if (!g.isClosed) return false;
        case _GroupFilter.all:
          break;
      }
      if (q.isEmpty) return true;
      return g.name.toLowerCase().contains(q) ||
          g.description.toLowerCase().contains(q) ||
          g.subject.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final uid = UserScope.of(context).uid;
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      // Admins oversee groups but can't create or join them.
      floatingActionButton: _admin
          ? null
          : FloatingActionButton.extended(
              heroTag: 'fab-groups',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const CreateGroupScreen()),
              ),
              icon: const Icon(Icons.group_add_outlined),
              label: const Text('Create group'),
            ),
      body: StreamBuilder<List<StudyGroup>>(
        stream: _groups,
        builder: (context, snapshot) {
          final all = snapshot.data ?? const <StudyGroup>[];
          final items = _apply(all, uid);

          final Widget content;
          if (snapshot.hasError) {
            content = SliverFillRemaining(
              hasScrollBody: false,
              child: StateMessage(
                icon: Icons.wifi_off_rounded,
                title: "Couldn't load study groups",
                message:
                    'Check your connection, and that the latest '
                    'firestore.rules are published.',
                actionLabel: 'Try again',
                onAction: _retry,
              ),
            );
          } else if (!snapshot.hasData) {
            content = const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: ExpressiveLoadingIndicator()),
            );
          } else if (all.isEmpty) {
            content = const SliverFillRemaining(
              hasScrollBody: false,
              child: StateMessage(
                icon: Icons.groups_outlined,
                title: 'No study groups yet',
                message:
                    'Create one for your course or project and invite '
                    'others to learn together.',
              ),
            );
          } else if (items.isEmpty) {
            content = SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 96),
                child: StateMessage(
                  icon: Icons.search_off,
                  title: 'No matching groups',
                  message: 'Try another keyword, or remove the filter.',
                  actionLabel: 'Clear filters',
                  onAction: _clearFilters,
                ),
              ),
            );
          } else {
            content = SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
              sliver: SliverList.separated(
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, i) =>
                    _GroupCard(group: items[i], uid: uid),
              ),
            );
          }

          return CustomScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              const HubHeader(),
              const SliverToBoxAdapter(child: HubSectionSwitch()),
              if (all.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: SearchBar(
                      controller: _searchController,
                      hintText: 'Search groups',
                      leading: const Icon(Icons.search),
                      onChanged: (v) => setState(() => _query = v),
                      trailing: [
                        if (_query.isNotEmpty)
                          IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                          ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 52,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      children: [
                        for (final (f, label) in [
                          (_GroupFilter.all, 'All groups'),
                          if (!_admin) (_GroupFilter.mine, 'My groups'),
                          (_GroupFilter.public, 'Public'),
                          (_GroupFilter.private, 'Private'),
                          if (_admin) (_GroupFilter.closed, 'Closed'),
                        ])
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: CategoryChip(
                              label: label,
                              isSelected: _filter == f,
                              onTap: () => setState(() => _filter = f),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                    child: Text(
                      '${items.length} ${items.length == 1 ? 'group' : 'groups'}',
                      style: text.titleMedium!.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ],
              content,
            ],
          );
        },
      ),
    );
  }
}

class _GroupCard extends StatelessWidget {
  final StudyGroup group;
  final String uid;

  const _GroupCard({required this.group, required this.uid});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final g = group;
    final member = g.isMember(uid);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => GroupScreen(groupId: g.id)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ShapeBox(
                shape: ExpressiveShapes.clover,
                color: member
                    ? scheme.primaryContainer
                    : scheme.tertiaryContainer,
                size: 52,
                child: Icon(
                  Icons.groups_rounded,
                  color: member
                      ? scheme.onPrimaryContainer
                      : scheme.onTertiaryContainer,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      g.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleLarge!.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (g.description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        g.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodyMedium!.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _Pill(
                          icon: g.isPrivate
                              ? Icons.lock_outline_rounded
                              : Icons.public_rounded,
                          label: g.isPrivate ? 'Private' : 'Public',
                        ),
                        _Pill(
                          icon: Icons.people_outline,
                          label:
                              '${g.memberCount} '
                              '${g.memberCount == 1 ? 'member' : 'members'}',
                        ),
                        _Pill(icon: Icons.label_outline, label: g.subject),
                        if (g.isClosed)
                          _Pill(
                            icon: Icons.block_rounded,
                            label: 'Closed',
                            danger: true,
                          ),
                        if (member)
                          _Pill(
                            icon: Icons.check_rounded,
                            label: g.ownerId == uid ? 'Owner' : 'Joined',
                            highlight: true,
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
    );
  }
}

class _Pill extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool highlight;
  final bool danger;

  const _Pill({
    required this.icon,
    required this.label,
    this.highlight = false,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = danger
        ? scheme.onErrorContainer
        : highlight
        ? scheme.onPrimary
        : scheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: ShapeDecoration(
        color: danger
            ? scheme.errorContainer
            : highlight
            ? scheme.primary
            : scheme.surfaceContainerHighest,
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium!.copyWith(
              color: fg,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Create group
// -----------------------------------------------------------------------------

class CreateGroupScreen extends StatefulWidget {
  const CreateGroupScreen({super.key});

  @override
  State<CreateGroupScreen> createState() => _CreateGroupScreenState();
}

class _CreateGroupScreenState extends State<CreateGroupScreen> {
  final _nameController = TextEditingController();
  final _descController = TextEditingController();
  String _subject = materialSubjects.first;
  String _visibility = GroupVisibility.public;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    final error = await GroupService.create(
      ownerName: _myName(context),
      name: _nameController.text,
      description: _descController.text,
      subject: _subject,
      visibility: _visibility,
    );
    if (!mounted) return;
    if (error == null) {
      _snack(context, 'Group created');
      Navigator.pop(context);
    } else {
      setState(() {
        _saving = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    if (!UserScope.of(context).canContribute) {
      return const Scaffold(
        body: CustomScrollView(
          slivers: [
            SliverAppBar.large(title: Text('Create group')),
            SliverFillRemaining(
              hasScrollBody: false,
              child: StateMessage(
                icon: Icons.hourglass_top_rounded,
                title: 'Waiting for verification',
                message:
                    'Once an admin verifies your account you can create and '
                    'join study groups.',
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      body: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          const SliverAppBar.large(title: Text('Create group')),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            sliver: SliverList.list(
              children: [
                TextField(
                  controller: _nameController,
                  maxLength: GroupService.maxName,
                  textCapitalization: TextCapitalization.words,
                  onChanged: (_) {
                    if (_error != null) setState(() => _error = null);
                  },
                  decoration: const InputDecoration(
                    labelText: 'Group name',
                    hintText: 'e.g. Data Structures study squad',
                    prefixIcon: Icon(Icons.groups_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _descController,
                  minLines: 3,
                  maxLines: 6,
                  maxLength: GroupService.maxDescription,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'What is the group for? (optional)',
                    hintText: 'e.g. Weekly revision for the CSC2103 final exam',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 12),
                Text('Who can join?', style: text.titleMedium),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                      value: GroupVisibility.public,
                      label: Text('Public'),
                      icon: Icon(Icons.public_rounded),
                    ),
                    ButtonSegment(
                      value: GroupVisibility.private,
                      label: Text('Private'),
                      icon: Icon(Icons.lock_outline_rounded),
                    ),
                  ],
                  selected: {_visibility},
                  showSelectedIcon: false,
                  onSelectionChanged: (s) =>
                      setState(() => _visibility = s.first),
                ),
                const SizedBox(height: 8),
                Text(
                  _visibility == GroupVisibility.public
                      ? 'Anyone can join straight away.'
                      : 'Students send a request and you approve who joins.',
                  style: text.bodyMedium!.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 24),
                Text('Subject', style: text.titleMedium),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final s in materialSubjects)
                      ChoiceChip(
                        label: Text(s),
                        selected: _subject == s,
                        onSelected: (_) => setState(() => _subject = s),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: scheme.errorContainer,
                    borderRadius: BorderRadius.circular(AppTheme.cornerLarge),
                  ),
                  child: Text(
                    _error!,
                    style: text.bodyMedium!.copyWith(
                      color: scheme.onErrorContainer,
                    ),
                  ),
                ),
              ),
            FilledButton.icon(
              onPressed: _saving ? null : _create,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(60),
              ),
              icon: _saving
                  ? SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        color: scheme.onSurface,
                      ),
                    )
                  : const Icon(Icons.check_rounded),
              label: Text(_saving ? 'Creating...' : 'Create group'),
            ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Group page
// -----------------------------------------------------------------------------

class GroupScreen extends StatefulWidget {
  final String groupId;
  const GroupScreen({super.key, required this.groupId});

  @override
  State<GroupScreen> createState() => _GroupScreenState();
}

class _GroupScreenState extends State<GroupScreen> {
  late final Stream<StudyGroup?> _group = GroupService.watch(widget.groupId);
  bool _busy = false;

  Future<void> _run(Future<String?> Function() action, String success) async {
    setState(() => _busy = true);
    final error = await action();
    if (!mounted) return;
    setState(() => _busy = false);
    _snack(context, error ?? success, error: error != null);
  }

  Future<bool> _confirm(String title, String message, String action) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message, textAlign: TextAlign.center),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _requestToJoin(StudyGroup g) async {
    final message = await showDialog<String>(
      context: context,
      builder: (_) => _RequestDialog(groupName: g.name),
    );
    if (message == null || !mounted) return;
    final name = _myName(context);
    await _run(
      () => GroupService.requestToJoin(g, myName: name, message: message),
      'Request sent to ${g.ownerName}',
    );
  }

  Future<void> _close(StudyGroup g) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _CloseDialog(groupName: g.name),
    );
    if (reason == null || !mounted) return;
    await _run(() => GroupService.close(g, reason), '${g.name} was closed');
  }

  Future<void> _reopen(StudyGroup g) async {
    if (!await _confirm(
      'Reopen this group?',
      'Students will see "${g.name}" again and members can post.',
      'Reopen',
    )) {
      return;
    }
    await _run(() => GroupService.reopen(g), '${g.name} was reopened');
  }

  Future<void> _delete(StudyGroup g) async {
    if (!await _confirm(
      'Delete this group?',
      '"${g.name}" will be removed for all members.',
      'Delete',
    )) {
      return;
    }
    final error = await GroupService.delete(g);
    if (!mounted) return;
    _snack(context, error ?? 'Group deleted', error: error != null);
    if (error == null) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<StudyGroup?>(
      stream: _group,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            appBar: AppBar(),
            body: const StateMessage(
              icon: Icons.wifi_off_rounded,
              title: "Couldn't load this group",
              message: 'Check your connection and try again.',
            ),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: ExpressiveLoadingIndicator()),
          );
        }
        final g = snapshot.data;
        if (g == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const StateMessage(
              icon: Icons.delete_outline,
              title: 'No longer available',
              message: 'This group has been deleted.',
            ),
          );
        }
        return _content(context, g);
      },
    );
  }

  Widget _content(BuildContext context, StudyGroup g) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final me = UserScope.of(context);
    // Admins manage groups but never take part, even in ones they joined
    // before becoming admin.
    final admin = me.isAdmin;
    final owner = !admin && g.ownerId == me.uid;
    final member = !admin && g.isMember(me.uid);

    return Scaffold(
      appBar: AppBar(
        title: Text(admin ? 'Manage group' : 'Study group'),
        actions: [
          if (admin)
            g.isClosed
                ? TextButton.icon(
                    onPressed: _busy ? null : () => _reopen(g),
                    icon: const Icon(Icons.lock_open_rounded),
                    label: const Text('Reopen'),
                  )
                : TextButton.icon(
                    onPressed: _busy ? null : () => _close(g),
                    style: TextButton.styleFrom(foregroundColor: scheme.error),
                    icon: const Icon(Icons.block_rounded),
                    label: const Text('Close group'),
                  )
          else if (owner)
            IconButton(
              tooltip: 'Delete group',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _delete(g),
            )
          else if (member)
            TextButton(
              onPressed: _busy
                  ? null
                  : () async {
                      if (await _confirm(
                        'Leave this group?',
                        'You will no longer see its discussion.',
                        'Leave',
                      )) {
                        await _run(
                          () => GroupService.leave(g),
                          'You left ${g.name}',
                        );
                      }
                    },
              child: const Text('Leave'),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          // Header card.
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(
                AppTheme.cornerExtraLargeIncreased,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      g.isPrivate
                          ? Icons.lock_outline_rounded
                          : Icons.public_rounded,
                      size: 18,
                      color: scheme.onPrimaryContainer,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${g.isPrivate ? 'Private' : 'Public'} • ${g.subject}',
                      style: text.labelLarge!.copyWith(
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  g.name,
                  style: text.headlineMedium!.copyWith(
                    color: scheme.onPrimaryContainer,
                    height: 1.15,
                  ),
                ),
                if (g.description.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    g.description,
                    style: text.bodyLarge!.copyWith(
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  'Created by ${owner ? 'you' : g.ownerName} • '
                  '${g.memberCount}/${GroupService.maxMembers} members',
                  style: text.bodySmall!.copyWith(
                    color: scheme.onPrimaryContainer,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          if (g.isClosed) ...[
            _Notice(
              icon: Icons.block_rounded,
              danger: true,
              text: g.closedReason.isEmpty
                  ? 'This group was closed by an admin.'
                  : 'This group was closed by an admin: ${g.closedReason}',
            ),
            const SizedBox(height: 16),
          ],

          if (admin) ...[
            const _Notice(
              icon: Icons.admin_panel_settings_outlined,
              text:
                  'Admin view. You can read the discussion, remove members or '
                  "messages, and close the group, but you can't join it.",
            ),
            const SizedBox(height: 16),
          ],

          // Join / request button for students who aren't members.
          if (!member && !admin && !g.isClosed)
            _JoinSection(
              group: g,
              busy: _busy,
              onRequest: _requestToJoin,
              run: _run,
            ),

          // Owner: pending requests.
          if (owner && g.isPrivate && !g.isClosed) _RequestsSection(group: g),

          _MembersSection(group: g, isOwner: owner, isAdmin: admin),
          const SizedBox(height: 24),

          if (member || admin)
            _DiscussionSection(
              group: g,
              readOnly: admin || g.isClosed,
              canModerate: admin,
            )
          else
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: scheme.surfaceContainer,
                borderRadius: BorderRadius.circular(AppTheme.cornerExtraLarge),
              ),
              child: Row(
                children: [
                  Icon(Icons.lock_outline_rounded, color: scheme.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Join the group to see and take part in its discussion.',
                      style: text.bodyLarge,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Join (public) or request to join (private) for non-members.
class _JoinSection extends StatefulWidget {
  final StudyGroup group;
  final bool busy;
  final Future<void> Function(StudyGroup) onRequest;
  final Future<void> Function(Future<String?> Function(), String) run;

  const _JoinSection({
    required this.group,
    required this.busy,
    required this.onRequest,
    required this.run,
  });

  @override
  State<_JoinSection> createState() => _JoinSectionState();
}

class _JoinSectionState extends State<_JoinSection> {
  Stream<bool>? _requested;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _requested ??= GroupService.hasRequested(
      widget.group.id,
      UserScope.of(context).uid,
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.group;
    final me = UserScope.of(context);

    Widget button(Widget child) =>
        Padding(padding: const EdgeInsets.only(bottom: 16), child: child);

    if (!me.canContribute) {
      return button(
        const FilledButton(
          onPressed: null,
          child: Text('Verify your account to join'),
        ),
      );
    }
    if (g.isFull) {
      return button(
        const FilledButton(onPressed: null, child: Text('This group is full')),
      );
    }
    if (!g.isPrivate) {
      return button(
        FilledButton.icon(
          onPressed: widget.busy
              ? null
              : () => widget.run(
                  () => GroupService.join(g, myName: _myName(context)),
                  'You joined ${g.name}',
                ),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
          icon: const Icon(Icons.group_add_outlined),
          label: const Text('Join group'),
        ),
      );
    }
    return StreamBuilder<bool>(
      stream: _requested,
      builder: (context, snapshot) {
        final requested = snapshot.data ?? false;
        if (requested) {
          return button(
            OutlinedButton.icon(
              onPressed: widget.busy
                  ? null
                  : () => widget.run(
                      () => GroupService.cancelRequest(g),
                      'Request cancelled',
                    ),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
              ),
              icon: const Icon(Icons.hourglass_top_rounded),
              label: const Text('Request sent • Cancel'),
            ),
          );
        }
        return button(
          FilledButton.icon(
            onPressed: widget.busy ? null : () => widget.onRequest(g),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
            ),
            icon: const Icon(Icons.lock_open_rounded),
            label: const Text('Request to join'),
          ),
        );
      },
    );
  }
}

/// Owner's list of pending join requests, with Approve / Decline.
class _RequestsSection extends StatefulWidget {
  final StudyGroup group;
  const _RequestsSection({required this.group});

  @override
  State<_RequestsSection> createState() => _RequestsSectionState();
}

class _RequestsSectionState extends State<_RequestsSection> {
  late final Stream<List<JoinRequest>> _requests = GroupService.joinRequests(
    widget.group.id,
  );
  final Set<String> _busy = {};

  Future<void> _act(
    JoinRequest r,
    Future<String?> Function() action,
    String ok,
  ) async {
    setState(() => _busy.add(r.userId));
    final error = await action();
    if (!mounted) return;
    setState(() => _busy.remove(r.userId));
    _snack(context, error ?? ok, error: error != null);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final g = widget.group;

    return StreamBuilder<List<JoinRequest>>(
      stream: _requests,
      builder: (context, snapshot) {
        final requests = snapshot.data ?? const <JoinRequest>[];
        if (requests.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader(
                title: 'Join requests (${requests.length})',
                icon: Icons.person_add_alt_outlined,
                container: scheme.tertiaryContainer,
                onContainer: scheme.onTertiaryContainer,
              ),
              const SizedBox(height: 12),
              for (final r in requests)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            ShapedAvatar(
                              size: 40,
                              background: scheme.tertiary,
                              foreground: scheme.onTertiary,
                              initials: initialsOf(r.userName),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                [
                                  r.userName,
                                  if (r.createdAt != null)
                                    timeAgo(r.createdAt!),
                                ].join(' • '),
                                style: text.titleSmall,
                              ),
                            ),
                          ],
                        ),
                        if (r.message.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            '"${r.message}"',
                            style: text.bodyMedium!.copyWith(
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        if (_busy.contains(r.userId))
                          const Center(
                            child: ExpressiveLoadingIndicator(size: 36),
                          )
                        else
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () => _act(
                                    r,
                                    () => GroupService.decline(g, r),
                                    'Request declined',
                                  ),
                                  child: const Text('Decline'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: FilledButton(
                                  onPressed: () => _act(
                                    r,
                                    () => GroupService.approve(g, r),
                                    '${r.userName} joined the group',
                                  ),
                                  child: const Text('Approve'),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Member list (names looked up from profiles). Owner can remove members.
class _MembersSection extends StatefulWidget {
  final StudyGroup group;
  final bool isOwner;
  final bool isAdmin;

  const _MembersSection({
    required this.group,
    required this.isOwner,
    this.isAdmin = false,
  });

  @override
  State<_MembersSection> createState() => _MembersSectionState();
}

class _MembersSectionState extends State<_MembersSection> {
  Future<Map<String, String>>? _names;
  List<String> _loadedFor = const [];

  void _load() {
    final ids = widget.group.memberIds;
    if (_names != null && _sameIds(ids, _loadedFor)) return;
    _loadedFor = List.of(ids);
    _names = GroupService.memberNames(ids);
  }

  bool _sameIds(List<String> a, List<String> b) =>
      a.length == b.length && a.toSet().containsAll(b);

  Future<void> _remove(String userId, String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Remove $name?'),
        content: const Text(
          'They will lose access to the group discussion.',
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final error = widget.isAdmin
        ? await GroupService.adminRemoveMember(widget.group, userId)
        : await GroupService.removeMember(widget.group, userId);
    if (!mounted) return;
    _snack(context, error ?? '$name was removed', error: error != null);
  }

  @override
  Widget build(BuildContext context) {
    _load();
    final scheme = Theme.of(context).colorScheme;
    final g = widget.group;
    final uid = UserScope.of(context).uid;

    return FutureBuilder<Map<String, String>>(
      future: _names,
      builder: (context, snapshot) {
        final names = snapshot.data ?? const <String, String>{};
        // Owner first, then everyone else.
        final ids = [
          g.ownerId,
          ...g.memberIds.where((id) => id != g.ownerId),
        ].where(g.memberIds.contains).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(
              title: 'Members (${g.memberCount})',
              icon: Icons.people_outline,
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < ids.length; i++)
              _memberTile(context, scheme, g, ids, i, names, uid),
          ],
        );
      },
    );
  }

  Widget _memberTile(
    BuildContext context,
    ColorScheme scheme,
    StudyGroup g,
    List<String> ids,
    int i,
    Map<String, String> names,
    String uid,
  ) {
    final id = ids[i];
    final name = names[id] ?? (id == g.ownerId ? g.ownerName : '…');
    final tile = SegmentedListTile(
      index: i,
      count: ids.length,
      leading: ShapedAvatar(
        size: 40,
        background: id == g.ownerId ? scheme.primary : scheme.secondary,
        foreground: id == g.ownerId ? scheme.onPrimary : scheme.onSecondary,
        initials: initialsOf(name),
      ),
      title: id == uid ? '$name (you)' : name,
      subtitle: id == g.ownerId ? 'Owner' : 'Member',
      onTap: () => openProfile(context, id),
    );
    if (!(widget.isOwner || widget.isAdmin) || id == g.ownerId) return tile;
    return Stack(
      children: [
        tile,
        Positioned(
          right: 4,
          top: 0,
          bottom: 2,
          child: Center(
            child: IconButton(
              tooltip: 'Remove member',
              icon: const Icon(Icons.person_remove_outlined),
              onPressed: () => _remove(id, name),
            ),
          ),
        ),
      ],
    );
  }
}

/// Members-only message board.
class _DiscussionSection extends StatefulWidget {
  final StudyGroup group;

  /// No message box (admins, and closed groups).
  final bool readOnly;

  /// Admins can delete any message.
  final bool canModerate;

  const _DiscussionSection({
    required this.group,
    this.readOnly = false,
    this.canModerate = false,
  });

  @override
  State<_DiscussionSection> createState() => _DiscussionSectionState();
}

class _DiscussionSectionState extends State<_DiscussionSection> {
  final _controller = TextEditingController();
  late final Stream<List<GroupPost>> _posts = GroupService.posts(
    widget.group.id,
  );
  bool _sending = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_controller.text.trim().isEmpty) return;
    setState(() => _sending = true);
    final error = await GroupService.post(
      widget.group,
      myName: _myName(context),
      body: _controller.text,
    );
    if (!mounted) return;
    setState(() => _sending = false);
    if (error == null) {
      _controller.clear();
      FocusScope.of(context).unfocus();
    } else {
      _snack(context, error, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final uid = UserScope.of(context).uid;
    final g = widget.group;

    return StreamBuilder<List<GroupPost>>(
      stream: _posts,
      builder: (context, snapshot) {
        final posts = snapshot.data ?? const <GroupPost>[];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(
              title: 'Discussion',
              icon: Icons.chat_bubble_outline_rounded,
            ),
            const SizedBox(height: 12),
            if (snapshot.hasError)
              Text(
                "Couldn't load the discussion.",
                style: text.bodyMedium!.copyWith(color: scheme.error),
              )
            else if (!snapshot.hasData)
              const Center(child: ExpressiveLoadingIndicator(size: 40))
            else if (posts.isEmpty)
              Text(
                'No messages yet. Say hello to the group!',
                style: text.bodyLarge!.copyWith(color: scheme.onSurfaceVariant),
              )
            else
              for (final p in posts)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _PostBubble(
                    post: p,
                    mine: p.authorId == uid,
                    canDelete:
                        widget.canModerate ||
                        (!widget.readOnly &&
                            (p.authorId == uid || g.ownerId == uid)),
                    onDelete: () async {
                      final error = await GroupService.deletePost(g, p);
                      if (context.mounted && error != null) {
                        _snack(context, error, error: true);
                      }
                    },
                  ),
                ),
            const SizedBox(height: 12),
            if (!widget.readOnly)
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      minLines: 1,
                      maxLines: 5,
                      maxLength: GroupService.maxPost,
                      enabled: !_sending,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        hintText: 'Message the group',
                        counterText: '',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: 'Send',
                    style: IconButton.styleFrom(
                      minimumSize: const Size(56, 56),
                    ),
                    onPressed: _sending ? null : _send,
                    icon: const Icon(Icons.send_rounded),
                  ),
                ],
              ),
          ],
        );
      },
    );
  }
}

class _PostBubble extends StatelessWidget {
  final GroupPost post;
  final bool mine;
  final bool canDelete;
  final VoidCallback onDelete;

  const _PostBubble({
    required this.post,
    required this.mine,
    required this.canDelete,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
      decoration: BoxDecoration(
        color: mine ? scheme.secondaryContainer : scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(AppTheme.cornerLargeIncreased),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [
                    mine ? 'You' : post.authorName,
                    if (post.createdAt != null) timeAgo(post.createdAt!),
                  ].join(' • '),
                  style: text.labelMedium!.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                SelectableText(post.body, style: text.bodyLarge),
              ],
            ),
          ),
          if (canDelete)
            IconButton(
              tooltip: 'Delete message',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.close_rounded, size: 18),
              onPressed: onDelete,
            ),
        ],
      ),
    );
  }
}

/// Optional message to the owner when asking to join a private group.
class _RequestDialog extends StatefulWidget {
  final String groupName;
  const _RequestDialog({required this.groupName});

  @override
  State<_RequestDialog> createState() => _RequestDialogState();
}

class _RequestDialogState extends State<_RequestDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      icon: const Icon(Icons.lock_open_rounded),
      title: const Text('Request to join'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '"${widget.groupName}" is private. The owner will decide.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            maxLines: 3,
            minLines: 1,
            maxLength: 300,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Message to the owner (optional)',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: const Text('Send request'),
        ),
      ],
    );
  }
}

/// An info strip on the group page (admin view, closed group).
class _Notice extends StatelessWidget {
  final IconData icon;
  final String text;
  final bool danger;

  const _Notice({required this.icon, required this.text, this.danger = false});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = danger ? scheme.errorContainer : scheme.secondaryContainer;
    final fg = danger ? scheme.onErrorContainer : scheme.onSecondaryContainer;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppTheme.cornerExtraLarge),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: fg),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium!.copyWith(color: fg),
            ),
          ),
        ],
      ),
    );
  }
}

/// Admin: asks why a group is being closed. Returns the reason, or null.
class _CloseDialog extends StatefulWidget {
  final String groupName;
  const _CloseDialog({required this.groupName});

  @override
  State<_CloseDialog> createState() => _CloseDialogState();
}

class _CloseDialogState extends State<_CloseDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      icon: const Icon(Icons.block_rounded),
      title: const Text('Close this group?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '"${widget.groupName}" will be hidden from students. Nobody can '
            'join or post, and every member is notified with your reason.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            autofocus: true,
            maxLength: 300,
            maxLines: 3,
            minLines: 1,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: 'Reason',
              hintText: 'e.g. Inappropriate content',
              errorText: _error,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
            foregroundColor: Theme.of(context).colorScheme.onError,
          ),
          onPressed: () {
            final reason = _controller.text.trim();
            if (reason.length < 3) {
              setState(() => _error = 'Give a short reason.');
              return;
            }
            Navigator.pop(context, reason);
          },
          child: const Text('Close group'),
        ),
      ],
    );
  }
}
