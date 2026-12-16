import 'package:flutter/material.dart';
import 'package:fyp1/AnnouncementService.dart';
import 'package:fyp1/AppTheme.dart';
import 'package:fyp1/Expressive.dart';
import 'package:fyp1/NotificationsScreen.dart' show timeAgo;
import 'package:fyp1/UserProfile.dart';

/// Admin: post announcements that appear in every user's notifications,
/// and delete old ones.
class AnnouncementsScreen extends StatefulWidget {
  const AnnouncementsScreen({super.key});

  @override
  State<AnnouncementsScreen> createState() => _AnnouncementsScreenState();
}

class _AnnouncementsScreenState extends State<AnnouncementsScreen> {
  final Stream<List<Announcement>> _stream = AnnouncementService.stream();

  void _snack(String message, {bool error = false}) {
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

  Future<void> _compose() async {
    final posted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => UserScope(
        profile: UserScope.of(context),
        child: const _ComposeSheet(),
      ),
    );
    if (posted == true && mounted) {
      _snack('Announcement sent to everyone');
    }
  }

  Future<void> _delete(Announcement a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete announcement?'),
        content: Text(
          '"${a.title}" will disappear from everyone\'s notifications.',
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
    if (ok != true) return;
    final error = await AnnouncementService.delete(a.id);
    if (!mounted) return;
    _snack(error ?? 'Announcement deleted', error: error != null);
  }

  @override
  Widget build(BuildContext context) {
    final me = UserScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    if (!me.isAdmin) {
      return Scaffold(
        appBar: AppBar(),
        body: const StateMessage(
          icon: Icons.lock_outline,
          title: 'Admins only',
          message: 'Only admins can post announcements.',
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Announcements')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _compose,
        icon: const Icon(Icons.campaign_outlined),
        label: const Text('New announcement'),
      ),
      body: StreamBuilder<List<Announcement>>(
        stream: _stream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const StateMessage(
              icon: Icons.wifi_off_rounded,
              title: "Couldn't load announcements",
              message:
                  'Check your connection, and that the latest '
                  'firestore.rules are published.',
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: ExpressiveLoadingIndicator());
          }
          final items = snapshot.data!;
          if (items.isEmpty) {
            return const StateMessage(
              icon: Icons.campaign_outlined,
              title: 'No announcements yet',
              message:
                  'Announcements appear in every student\'s notifications, '
                  'with a count on their bell.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, i) {
              final a = items[i];
              return Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 8, 16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ShapeBox(
                        shape: ExpressiveShapes.cookie,
                        color: scheme.tertiary,
                        size: 44,
                        child: Icon(
                          Icons.campaign_rounded,
                          color: scheme.onTertiary,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(a.title, style: text.titleMedium),
                            const SizedBox(height: 4),
                            Text(
                              a.body,
                              style: text.bodyMedium!.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              [
                                a.authorName,
                                if (a.createdAt != null) timeAgo(a.createdAt!),
                              ].join(' • '),
                              style: text.labelSmall!.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Delete',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _delete(a),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _ComposeSheet extends StatefulWidget {
  const _ComposeSheet();

  @override
  State<_ComposeSheet> createState() => _ComposeSheetState();
}

class _ComposeSheetState extends State<_ComposeSheet> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  String? _error;
  bool _sending = false;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final problem = AnnouncementService.validate(_title.text, _body.text);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    final me = UserScope.of(context);
    final error = await AnnouncementService.post(
      title: _title.text,
      body: _body.text,
      authorName: me.fullName.isEmpty ? 'Admin' : me.fullName,
    );
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _sending = false;
        _error = error;
      });
      return;
    }
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        24 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('New announcement', style: text.headlineSmall),
          const SizedBox(height: 4),
          Text(
            'Everyone will see this in their notifications.',
            style: text.bodyMedium!.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _title,
            maxLength: AnnouncementService.maxTitle,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Title',
              hintText: 'e.g. System maintenance on Friday',
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _body,
            minLines: 3,
            maxLines: 6,
            maxLength: AnnouncementService.maxBody,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Message',
              alignLabelWithHint: true,
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Container(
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
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _sending ? null : _send,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
            ),
            icon: const Icon(Icons.send_rounded),
            label: Text(_sending ? 'Sending...' : 'Send to everyone'),
          ),
        ],
      ),
    );
  }
}
