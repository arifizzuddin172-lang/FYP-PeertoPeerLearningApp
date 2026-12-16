import 'package:flutter/material.dart';
import 'package:fyp1/AdminService.dart';
import 'package:fyp1/AppTheme.dart';
import 'package:fyp1/Expressive.dart';
import 'package:fyp1/UserProfile.dart';
import 'package:fyp1/PrivateInfoService.dart';

/// Admin console: verify new accounts, suspend and reinstate users.
class AdminScreen extends StatefulWidget {
  /// Which list to open on (e.g. pending, from the Profile entry).
  final String initialStatus;

  const AdminScreen({super.key, this.initialStatus = AccountStatus.pending});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  final _searchController = TextEditingController();
  late final Stream<List<UserProfile>> _usersStream =
      AdminService.usersStream();

  late String _status = widget.initialStatus;
  String _query = '';

  /// uid of the account currently being updated (shows a spinner).
  String? _busyUid;

  /// Email and student ID per uid, read from each user's private document.
  final Map<String, PrivateInfo> _contacts = {};
  final Set<String> _requested = {};

  PrivateInfo _contactOf(UserProfile u) =>
      _contacts[u.uid] ??
      PrivateInfo(email: u.email, studentId: u.studentId);

  /// Fetches private details for users not loaded yet, and moves accounts
  /// that still have them on the public profile (they haven't signed in
  /// since the change).
  void _loadContacts(List<UserProfile> users) {
    for (final u in users) {
      if (!_requested.add(u.uid)) continue;
      final legacy = <String, dynamic>{
        if (u.email.isNotEmpty) 'email': u.email,
        if (u.studentId.isNotEmpty) 'studentId': u.studentId,
      };
      if (legacy.isNotEmpty && u.uid != UserScope.of(context).uid) {
        PrivateInfoService.moveToPrivate(u.uid, legacy);
      }
      PrivateInfoService.get(u.uid, legacy: legacy)
          .then((info) {
            if (mounted) setState(() => _contacts[u.uid] = info);
          })
          .catchError((_) {
            _requested.remove(u.uid);
          });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<UserProfile> _filter(List<UserProfile> users) {
    final q = _query.trim().toLowerCase();
    return users.where((u) {
      if (u.status != _status) return false;
      if (q.isEmpty) return true;
      return u.fullName.toLowerCase().contains(q) ||
          _contactOf(u).email.toLowerCase().contains(q) ||
          _contactOf(u).studentId.toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _run(
    UserProfile user,
    Future<String?> Function() action,
    String successMessage,
  ) async {
    setState(() => _busyUid = user.uid);
    final error = await action();
    if (!mounted) return;
    setState(() => _busyUid = null);

    final scheme = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error ?? successMessage,
          style: error == null
              ? null
              : TextStyle(color: scheme.onErrorContainer),
        ),
        backgroundColor: error == null ? null : scheme.errorContainer,
      ),
    );
  }

  Future<void> _verify(UserProfile user) async {
    final reinstating = user.isSuspended;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.verified_outlined),
        title: Text(reinstating ? 'Reinstate account?' : 'Verify account?'),
        content: Text(
          reinstating
              ? '${user.fullName} will be able to use the app again.'
              : 'Confirm that ${user.fullName} (${_contactOf(user).studentId}) is a '
                    'UniKL student. They will be able to post and request '
                    'sessions.',
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(reinstating ? 'Reinstate' : 'Verify'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _run(
      user,
      () => AdminService.verify(user),
      reinstating
          ? '${user.fullName} has been reinstated'
          : '${user.fullName} is now verified',
    );
  }

  Future<void> _suspend(UserProfile user) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _SuspendDialog(name: user.fullName),
    );
    if (reason == null) return;
    await _run(
      user,
      () => AdminService.suspend(user, reason),
      '${user.fullName} has been suspended',
    );
  }

  @override
  Widget build(BuildContext context) {
    final me = UserScope.of(context);

    if (!me.isAdmin) {
      return Scaffold(
        appBar: AppBar(),
        body: const StateMessage(
          icon: Icons.lock_outline,
          title: 'Admins only',
          message: 'You need an admin account to open this page.',
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Admin console')),
      body: StreamBuilder<List<UserProfile>>(
        stream: _usersStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const StateMessage(
              icon: Icons.lock_outline,
              title: "Couldn't load users",
              message:
                  'Check your connection, and that the latest firestore.rules '
                  'are deployed.',
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: ExpressiveLoadingIndicator());
          }

          final all = snapshot.data!;
          int count(String s) => all.where((u) => u.status == s).length;
          _loadContacts(all);
          final users = _filter(all);

          return CustomScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SearchBar(
                        controller: _searchController,
                        hintText: 'Search name, email or student ID',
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
                      const SizedBox(height: 12),
                      SegmentedButton<String>(
                        segments: [
                          for (final s in AccountStatus.all)
                            ButtonSegment(
                              value: s,
                              label: Text(
                                '${AccountStatus.label(s)} '
                                '(${count(s)})',
                              ),
                            ),
                        ],
                        selected: {_status},
                        showSelectedIcon: false,
                        onSelectionChanged: (s) =>
                            setState(() => _status = s.first),
                      ),
                    ],
                  ),
                ),
              ),
              if (users.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: StateMessage(
                    icon: _status == AccountStatus.pending
                        ? Icons.task_alt_rounded
                        : Icons.person_search_outlined,
                    title: _query.isNotEmpty
                        ? 'No matching users'
                        : _status == AccountStatus.pending
                        ? 'All caught up'
                        : 'No ${AccountStatus.label(_status).toLowerCase()} users',
                    message: _query.isNotEmpty
                        ? 'Try another name, email or student ID.'
                        : _status == AccountStatus.pending
                        ? 'There are no accounts waiting for verification.'
                        : 'Users will appear here when their status changes.',
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  sliver: SliverList.separated(
                    itemCount: users.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, i) {
                      final user = users[i];
                      return _UserCard(
                        user: user,
                        contact: _contactOf(user),
                        isSelf: user.uid == me.uid,
                        busy: _busyUid == user.uid,
                        onVerify: () => _verify(user),
                        onSuspend: () => _suspend(user),
                      );
                    },
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _UserCard extends StatelessWidget {
  final UserProfile user;
  final PrivateInfo contact;
  final bool isSelf;
  final bool busy;
  final VoidCallback onVerify;
  final VoidCallback onSuspend;

  const _UserCard({
    required this.user,
    required this.contact,
    required this.isSelf,
    required this.busy,
    required this.onVerify,
    required this.onSuspend,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final canAct = !isSelf && !user.isAdmin;

    Widget detail(IconData icon, String value) => Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Icon(icon, size: 16, color: scheme.onSurfaceVariant),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value.isEmpty ? '—' : value,
              overflow: TextOverflow.ellipsis,
              style: text.bodyMedium!.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ShapedAvatar(
                  size: 48,
                  background: scheme.primary,
                  foreground: scheme.onPrimary,
                  initials: user.avatarInitials,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.fullName.isEmpty ? '(No name)' : user.fullName,
                        style: text.titleMedium,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (user.createdAt != null)
                        Text(
                          'Joined ${user.createdAt!.day}/'
                          '${user.createdAt!.month}/${user.createdAt!.year}',
                          style: text.bodySmall!.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                if (user.isAdmin || isSelf)
                  Chip(
                    label: Text(isSelf ? 'You' : 'Admin'),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            detail(Icons.badge_outlined, contact.studentId),
            detail(Icons.alternate_email_rounded, contact.email),
            detail(
              Icons.school_outlined,
              [
                user.university,
                user.yearOfStudy,
              ].where((s) => s.isNotEmpty).join(' • '),
            ),
            if (user.isSuspended && (user.statusReason ?? '').isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.errorContainer,
                  borderRadius: BorderRadius.circular(AppTheme.cornerLarge),
                ),
                child: Text(
                  'Reason: ${user.statusReason}',
                  style: text.bodyMedium!.copyWith(
                    color: scheme.onErrorContainer,
                  ),
                ),
              ),
            ],
            if (canAct) ...[
              const SizedBox(height: 16),
              if (busy)
                const Center(child: ExpressiveLoadingIndicator(size: 40))
              else
                Row(
                  children: [
                    if (!user.isSuspended)
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: onSuspend,
                          icon: const Icon(Icons.block_rounded),
                          label: const Text('Suspend'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: scheme.error,
                          ),
                        ),
                      ),
                    if (!user.isSuspended && !user.isVerified)
                      const SizedBox(width: 8),
                    if (!user.isVerified)
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: onVerify,
                          icon: Icon(
                            user.isSuspended
                                ? Icons.settings_backup_restore_rounded
                                : Icons.verified_rounded,
                          ),
                          label: Text(
                            user.isSuspended ? 'Reinstate' : 'Verify',
                          ),
                        ),
                      ),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Asks for a suspension reason (required, shown to the user).
class _SuspendDialog extends StatefulWidget {
  final String name;
  const _SuspendDialog({required this.name});

  @override
  State<_SuspendDialog> createState() => _SuspendDialogState();
}

class _SuspendDialogState extends State<_SuspendDialog> {
  final _controller = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      icon: Icon(Icons.block_rounded, color: scheme.error),
      title: const Text('Suspend account?'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${widget.name} will be signed out and blocked from the app '
              'until reinstated.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _controller,
              autofocus: true,
              maxLines: 3,
              minLines: 1,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Reason (shown to the user)',
              ),
              validator: (v) => (v == null || v.trim().length < 5)
                  ? 'Please give a reason (at least 5 characters)'
                  : null,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: scheme.error,
            foregroundColor: scheme.onError,
          ),
          onPressed: () {
            if (_formKey.currentState!.validate()) {
              Navigator.pop(context, _controller.text.trim());
            }
          },
          child: const Text('Suspend'),
        ),
      ],
    );
  }
}
