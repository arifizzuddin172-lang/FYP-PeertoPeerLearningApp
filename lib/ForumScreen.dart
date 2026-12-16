import 'package:flutter/material.dart';
import 'package:fyp1/AppTheme.dart';
import 'package:fyp1/AdminTools.dart';
import 'package:fyp1/CategoryChip.dart';
import 'package:fyp1/Expressive.dart';
import 'package:fyp1/ForumService.dart';
import 'package:fyp1/HubScreen.dart' show HubSectionSwitch, HubHeader;
import 'package:fyp1/MaterialFormScreen.dart' show materialSubjects;
import 'package:fyp1/NotificationsScreen.dart' show timeAgo, NotificationBell;
import 'package:fyp1/SessionsScreen.dart' show initialsOf;
import 'package:fyp1/UserProfile.dart';
import 'package:fyp1/PublicProfileScreen.dart' show ProfileLink;
import 'package:fyp1/ModerationScreen.dart' show ReportButton;
import 'package:fyp1/ModerationService.dart' show ReportType;

/// Forum section of the Hub: list of discussion threads.
class ForumTab extends StatefulWidget {
  const ForumTab({super.key});

  @override
  State<ForumTab> createState() => _ForumTabState();
}

class _ForumTabState extends State<ForumTab> {
  static const _all = 'All';

  final _searchController = TextEditingController();
  Stream<List<ForumThread>>? _threads;
  bool _admin = false;
  bool _hiddenOnly = false;

  // Admins see every thread, hidden ones included, so they can manage them.
  Stream<List<ForumThread>> _load() =>
      _admin ? ForumService.allThreads() : ForumService.threads();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _admin = UserScope.of(context).isAdmin;
    _threads ??= _load();
  }

  String _query = '';
  String _subject = _all;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _retry() => setState(() => _threads = _load());

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _query = '';
      _subject = _all;
      _hiddenOnly = false;
    });
  }

  List<ForumThread> _filter(List<ForumThread> items) {
    final q = _query.trim().toLowerCase();
    return items.where((t) {
      if (_hiddenOnly && !t.isHidden) return false;
      if (_subject != _all && t.subject != _subject) return false;
      if (q.isEmpty) return true;
      return t.title.toLowerCase().contains(q) ||
          t.body.toLowerCase().contains(q) ||
          t.authorName.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      // Admins read and moderate; they don't start threads.
      floatingActionButton: _admin
          ? null
          : FloatingActionButton.extended(
              heroTag: 'fab-forum',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const NewThreadScreen()),
              ),
              icon: const Icon(Icons.add_comment_outlined),
              label: const Text('New thread'),
            ),
      body: StreamBuilder<List<ForumThread>>(
        stream: _threads,
        builder: (context, snapshot) {
          final all = snapshot.data ?? const <ForumThread>[];
          final items = _filter(all);

          final Widget content;
          if (snapshot.hasError) {
            content = SliverFillRemaining(
              hasScrollBody: false,
              child: StateMessage(
                icon: Icons.wifi_off_rounded,
                title: "Couldn't load the forum",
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
                icon: Icons.forum_outlined,
                title: 'No discussions yet',
                message:
                    'Ask a question or start a topic. Other students can '
                    'reply and you will be notified.',
              ),
            );
          } else if (items.isEmpty) {
            content = SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 96),
                child: StateMessage(
                  icon: Icons.search_off,
                  title: 'No matching threads',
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
                itemBuilder: (context, i) => _ThreadCard(thread: items[i]),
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
                      hintText: 'Search discussions',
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
                        if (_admin)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: CategoryChip(
                              label: 'Hidden',
                              isSelected: _hiddenOnly,
                              onTap: () =>
                                  setState(() => _hiddenOnly = !_hiddenOnly),
                            ),
                          ),
                        for (final s in [_all, ...materialSubjects])
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: CategoryChip(
                              label: s == _all ? 'All subjects' : s,
                              isSelected: _subject == s,
                              onTap: () => setState(() => _subject = s),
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
                      '${items.length} '
                      '${items.length == 1 ? 'discussion' : 'discussions'}',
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

class _ThreadCard extends StatelessWidget {
  final ForumThread thread;
  const _ThreadCard({required this.thread});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final t = thread;
    final mine = t.authorId == UserScope.of(context).uid;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ThreadScreen(threadId: t.id)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  ShapedAvatar(
                    size: 40,
                    background: mine ? scheme.primary : scheme.secondary,
                    foreground: mine ? scheme.onPrimary : scheme.onSecondary,
                    initials: initialsOf(t.authorName),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      [
                        mine ? 'You' : t.authorName,
                        if (t.createdAt != null) timeAgo(t.createdAt!),
                      ].join(' • '),
                      style: text.bodySmall!.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                t.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.titleLarge!.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                t.body,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.bodyMedium!.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      t.subject,
                      style: text.labelMedium!.copyWith(
                        color: scheme.onSecondaryContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (t.isHidden) ...[
                    const SizedBox(width: 8),
                    const HiddenTag(),
                  ],
                  const Spacer(),
                  Icon(
                    Icons.chat_bubble_outline_rounded,
                    size: 18,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    t.replyCount == 0
                        ? 'No replies yet'
                        : '${t.replyCount} '
                              '${t.replyCount == 1 ? 'reply' : 'replies'}',
                    style: text.labelLarge!.copyWith(color: scheme.primary),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// New thread
// -----------------------------------------------------------------------------

class NewThreadScreen extends StatefulWidget {
  const NewThreadScreen({super.key});

  @override
  State<NewThreadScreen> createState() => _NewThreadScreenState();
}

class _NewThreadScreenState extends State<NewThreadScreen> {
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();
  String _subject = materialSubjects.first;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  void _clearError() {
    if (_error != null) setState(() => _error = null);
  }

  Future<void> _post() async {
    final me = UserScope.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });
    final error = await ForumService.createThread(
      authorName: me.fullName.isEmpty ? 'A student' : me.fullName,
      title: _titleController.text,
      body: _bodyController.text,
      subject: _subject,
    );
    if (!mounted) return;
    if (error == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Thread posted')));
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

    if (UserScope.of(context).isAdmin) {
      return const Scaffold(
        body: CustomScrollView(
          slivers: [
            SliverAppBar.large(title: Text('New thread')),
            SliverFillRemaining(
              hasScrollBody: false,
              child: StateMessage(
                icon: Icons.admin_panel_settings_outlined,
                title: 'Admins can only manage the forum',
                message:
                    'You can read every discussion, and hide or remove '
                    'inappropriate ones, but not post.',
              ),
            ),
          ],
        ),
      );
    }

    if (!UserScope.of(context).canContribute) {
      return const Scaffold(
        body: CustomScrollView(
          slivers: [
            SliverAppBar.large(title: Text('New thread')),
            SliverFillRemaining(
              hasScrollBody: false,
              child: StateMessage(
                icon: Icons.hourglass_top_rounded,
                title: 'Waiting for verification',
                message:
                    'Once an admin verifies your account you can start and '
                    'join discussions.',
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
          const SliverAppBar.large(title: Text('New thread')),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            sliver: SliverList.list(
              children: [
                TextField(
                  controller: _titleController,
                  maxLength: ForumService.maxTitle,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => _clearError(),
                  decoration: const InputDecoration(
                    labelText: 'Title',
                    hintText: 'e.g. How do I reverse a linked list in Java?',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _bodyController,
                  minLines: 5,
                  maxLines: 12,
                  maxLength: ForumService.maxBody,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (_) => _clearError(),
                  decoration: const InputDecoration(
                    labelText: 'Your question or topic',
                    hintText:
                        'Give enough detail for others to help: what you '
                        'tried, and where you are stuck.',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 12),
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
              onPressed: _saving ? null : _post,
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
                  : const Icon(Icons.send_rounded),
              label: Text(_saving ? 'Posting...' : 'Post thread'),
            ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Thread page: the post, its replies, and a reply box
// -----------------------------------------------------------------------------

class ThreadScreen extends StatefulWidget {
  final String threadId;
  const ThreadScreen({super.key, required this.threadId});

  @override
  State<ThreadScreen> createState() => _ThreadScreenState();
}

class _ThreadScreenState extends State<ThreadScreen> {
  final _replyController = TextEditingController();
  late final Stream<ForumThread?> _thread = ForumService.watch(widget.threadId);
  late final Stream<List<ForumReply>> _replies = ForumService.replies(
    widget.threadId,
  );
  bool _sending = false;

  @override
  void dispose() {
    _replyController.dispose();
    super.dispose();
  }

  void _show(String message, {bool error = false}) {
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

  Future<void> _send(ForumThread thread) async {
    final me = UserScope.of(context);
    if (_replyController.text.trim().isEmpty) return;
    setState(() => _sending = true);
    final error = await ForumService.reply(
      thread: thread,
      authorName: me.fullName.isEmpty ? 'A student' : me.fullName,
      body: _replyController.text,
    );
    if (!mounted) return;
    setState(() => _sending = false);
    if (error == null) {
      _replyController.clear();
      FocusScope.of(context).unfocus();
    } else {
      _show(error, error: true);
    }
  }

  Future<void> _delete(ForumThread thread) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.delete_outline),
        title: const Text('Delete this thread?'),
        content: const Text(
          'The thread and its replies will be removed for everyone.',
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final error = await ForumService.deleteThread(thread);
    if (!mounted) return;
    _show(error ?? 'Thread deleted', error: error != null);
    if (error == null) Navigator.pop(context);
  }

  // --- Admin moderation ------------------------------------------------------

  Future<void> _hide(ForumThread t) async {
    final reason = await askAdminReason(
      context,
      icon: Icons.visibility_off_outlined,
      title: 'Hide this thread?',
      message:
          'Students will no longer see it. ${t.authorName} is notified '
          'with your reason. You can restore it later.',
      action: 'Hide',
    );
    if (reason == null || !mounted) return;
    final error = await ForumService.setHidden(t, hide: true, reason: reason);
    if (!mounted) return;
    _show(error ?? 'Thread hidden', error: error != null);
  }

  Future<void> _restore(ForumThread t) async {
    final ok = await confirmAdmin(
      context,
      title: 'Restore this thread?',
      message: 'It will be visible to every student again.',
      action: 'Restore',
    );
    if (!ok || !mounted) return;
    final error = await ForumService.setHidden(t, hide: false);
    if (!mounted) return;
    _show(error ?? 'Thread restored', error: error != null);
  }

  Future<void> _adminDelete(ForumThread t) async {
    final reason = await askAdminReason(
      context,
      icon: Icons.delete_outline,
      title: 'Delete this thread?',
      message:
          'The thread is removed for good. ${t.authorName} is notified '
          'with your reason.',
      action: 'Delete',
    );
    if (reason == null || !mounted) return;
    final error = await ForumService.adminDeleteThread(t, reason);
    if (!mounted) return;
    _show(error ?? 'Thread deleted', error: error != null);
    if (error == null) Navigator.pop(context);
  }

  Future<void> _removeReply(ForumThread t, ForumReply r) async {
    final reason = await askAdminReason(
      context,
      icon: Icons.delete_outline,
      title: 'Remove this reply?',
      message: '${r.authorName} is notified with your reason.',
      action: 'Remove',
    );
    if (reason == null || !mounted) return;
    final error = await ForumService.adminRemoveReply(t, r, reason);
    if (!mounted) return;
    _show(error ?? 'Reply removed', error: error != null);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<ForumThread?>(
      stream: _thread,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            appBar: AppBar(),
            body: const StateMessage(
              icon: Icons.wifi_off_rounded,
              title: "Couldn't load this thread",
              message: 'It may have been hidden, or you are offline.',
            ),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: ExpressiveLoadingIndicator()),
          );
        }
        final thread = snapshot.data;
        if (thread == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const StateMessage(
              icon: Icons.delete_outline,
              title: 'No longer available',
              message: 'This thread has been deleted.',
            ),
          );
        }
        return _content(context, thread);
      },
    );
  }

  Widget _content(BuildContext context, ForumThread t) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final me = UserScope.of(context);
    final mine = t.authorId == me.uid;
    final admin = me.isAdmin;

    return Scaffold(
      appBar: AppBar(
        title: Text(admin ? 'Manage discussion' : 'Discussion'),
        actions: [
          if (admin) ...[
            if (t.isHidden)
              TextButton.icon(
                onPressed: () => _restore(t),
                icon: const Icon(Icons.visibility_outlined),
                label: const Text('Restore'),
              )
            else
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: scheme.error),
                onPressed: () => _hide(t),
                icon: const Icon(Icons.visibility_off_outlined),
                label: const Text('Hide'),
              ),
            IconButton(
              tooltip: 'Delete thread',
              color: scheme.error,
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _adminDelete(t),
            ),
          ] else if (mine)
            IconButton(
              tooltip: 'Delete thread',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _delete(t),
            )
          else
            ReportButton(
              type: ReportType.thread,
              contentId: t.id,
              title: t.title,
              preview: t.body,
              ownerId: t.authorId,
              ownerName: t.authorName,
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: StreamBuilder<List<ForumReply>>(
        stream: _replies,
        builder: (context, snapshot) {
          final replies = snapshot.data ?? const <ForumReply>[];
          return ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              if (t.isHidden) ...[
                AdminNotice(
                  icon: Icons.visibility_off_rounded,
                  danger: true,
                  text: [
                    'Hidden by an admin. Students can\'t see this thread.',
                    if (t.moderationReason.isNotEmpty)
                      'Reason: ${t.moderationReason}',
                  ].join('\n'),
                ),
                const SizedBox(height: 12),
              ] else if (admin) ...[
                const AdminNotice(
                  icon: Icons.admin_panel_settings_outlined,
                  text:
                      'Admin view: you can hide or delete this thread and '
                      'remove replies, but not reply.',
                ),
                const SizedBox(height: 12),
              ],
              // The original post.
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
                        ProfileLink(
                          userId: t.authorId,
                          child: ShapedAvatar(
                            size: 40,
                            background: scheme.primary,
                            foreground: scheme.onPrimary,
                            initials: initialsOf(t.authorName),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            [
                              mine ? 'You' : t.authorName,
                              t.subject,
                              if (t.createdAt != null) timeAgo(t.createdAt!),
                            ].join(' • '),
                            style: text.bodySmall!.copyWith(
                              color: scheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      t.title,
                      style: text.headlineSmall!.copyWith(
                        color: scheme.onPrimaryContainer,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SelectableText(
                      t.body,
                      style: text.bodyLarge!.copyWith(
                        color: scheme.onPrimaryContainer,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 24, 4, 12),
                child: Text(
                  replies.isEmpty
                      ? 'Replies'
                      : '${replies.length} '
                            '${replies.length == 1 ? 'reply' : 'replies'}',
                  style: text.titleMedium,
                ),
              ),
              if (snapshot.hasError)
                Text(
                  "Couldn't load replies.",
                  style: text.bodyMedium!.copyWith(color: scheme.error),
                )
              else if (!snapshot.hasData)
                const Center(child: ExpressiveLoadingIndicator(size: 40))
              else if (replies.isEmpty)
                Text(
                  'No replies yet. Be the first to help.',
                  style: text.bodyLarge!.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                )
              else
                for (final r in replies)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _ReplyBubble(
                      reply: r,
                      threadId: t.id,
                      threadTitle: t.title,
                      mine: r.authorId == me.uid,
                      byAuthor: r.authorId == t.authorId,
                      onRemove: admin ? () => _removeReply(t, r) : null,
                    ),
                  ),
            ],
          );
        },
      ),
      // Reply box, pinned above the keyboard.
      bottomNavigationBar: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SafeArea(
          minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: admin || t.isHidden
              ? Text(
                  admin
                      ? "Admins read discussions but don't reply."
                      : 'This thread was hidden by an admin, so replies are closed.',
                  textAlign: TextAlign.center,
                  style: text.bodyMedium!.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                )
              : me.canContribute
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _replyController,
                        minLines: 1,
                        maxLines: 5,
                        maxLength: ForumService.maxReply,
                        enabled: !_sending,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          hintText: 'Write a reply',
                          counterText: '',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      tooltip: 'Send reply',
                      iconSize: 24,
                      style: IconButton.styleFrom(
                        minimumSize: const Size(56, 56),
                      ),
                      onPressed: _sending ? null : () => _send(t),
                      icon: _sending
                          ? const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(strokeWidth: 3),
                            )
                          : const Icon(Icons.send_rounded),
                    ),
                  ],
                )
              : Text(
                  'Your account must be verified before you can reply.',
                  textAlign: TextAlign.center,
                  style: text.bodyMedium!.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
        ),
      ),
    );
  }
}

class _ReplyBubble extends StatelessWidget {
  final ForumReply reply;
  final bool mine;

  /// Written by the person who started the thread.
  final bool byAuthor;
  final String threadId;
  final String threadTitle;

  /// Set for admins: removes the reply.
  final VoidCallback? onRemove;

  const _ReplyBubble({
    this.onRemove,
    required this.reply,
    required this.threadId,
    required this.threadTitle,
    required this.mine,
    required this.byAuthor,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: mine ? scheme.secondaryContainer : scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(AppTheme.cornerLargeIncreased),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ProfileLink(
            userId: reply.authorId,
            child: ShapedAvatar(
              size: 36,
              background: mine ? scheme.secondary : scheme.tertiary,
              foreground: mine ? scheme.onSecondary : scheme.onTertiary,
              initials: initialsOf(reply.authorName),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [
                    mine ? 'You' : reply.authorName,
                    if (byAuthor) 'Author',
                    if (reply.createdAt != null) timeAgo(reply.createdAt!),
                  ].join(' • '),
                  style: text.labelMedium!.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                SelectableText(reply.body, style: text.bodyLarge),
              ],
            ),
          ),
          // Admins remove a reply; students report someone else's.
          if (onRemove != null)
            IconButton(
              tooltip: 'Remove reply',
              color: scheme.error,
              icon: const Icon(Icons.delete_outline),
              onPressed: onRemove,
            )
          else
            ReportButton(
              type: ReportType.reply,
              contentId: reply.id,
              parentId: threadId,
              title: 'Reply in "$threadTitle"',
              preview: reply.body,
              ownerId: reply.authorId,
              ownerName: reply.authorName,
              compact: true,
            ),
        ],
      ),
    );
  }
}
