import 'package:flutter/material.dart';
import 'package:fyp1/Expressive.dart';
import 'package:fyp1/NotificationService.dart';
import 'package:fyp1/AnnouncementService.dart';
import 'package:fyp1/UserProfile.dart';
import 'package:fyp1/main.dart' show MainNavigation;
import 'package:fyp1/ForumScreen.dart' show ThreadScreen;
import 'package:fyp1/GroupsScreen.dart' show GroupScreen;
import 'package:fyp1/SessionsScreen.dart' show SessionsScreen, SessionsView;

/// Bell icon with an unread-count badge. Opens [NotificationsScreen].
class NotificationBell extends StatefulWidget {
  /// Icon colour, e.g. onPrimary when placed on the brand header.
  final Color? color;

  const NotificationBell({super.key, this.color});

  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> {
  // Kept in state so parent rebuilds don't re-subscribe.
  Stream<List<AppNotification>>? _stream;
  final Stream<List<Announcement>> _announcements =
      AnnouncementService.stream();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _stream ??= NotificationService.stream(UserScope.of(context).uid);
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color;
    final me = UserScope.of(context);
    return StreamBuilder<List<Announcement>>(
      stream: _announcements,
      builder: (context, announcements) => StreamBuilder<List<AppNotification>>(
        stream: _stream,
        builder: (context, snapshot) {
          final unread =
              (snapshot.data?.where((n) => !n.read).length ?? 0) +
              (announcements.data
                      ?.where(
                        (a) => a.isUnreadFor(
                          uid: me.uid,
                          seenAt: me.announcementsSeenAt,
                          joinedAt: me.createdAt,
                        ),
                      )
                      .length ??
                  0);
          return IconButton(
            tooltip: unread == 0
                ? 'Notifications'
                : 'Notifications, $unread unread',
            color: color,
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const NotificationsScreen()),
            ),
            icon: Badge(
              isLabelVisible: unread > 0,
              label: Text(unread > 9 ? '9+' : '$unread'),
              child: Icon(
                unread > 0
                    ? Icons.notifications_rounded
                    : Icons.notifications_none_rounded,
              ),
            ),
          );
        },
      ),
    );
  }
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  Stream<List<AppNotification>>? _stream;
  final Stream<List<Announcement>> _announcements =
      AnnouncementService.stream();

  /// When announcements were last seen, captured on opening so new ones
  /// stay highlighted while this screen is open.
  DateTime? _seenBefore;
  bool _marked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final me = UserScope.of(context);
    _stream ??= NotificationService.stream(me.uid);
    if (!_marked) {
      _marked = true;
      _seenBefore = me.announcementsSeenAt ?? me.createdAt;
      AnnouncementService.markSeen(me.uid);
    }
  }

  /// An announcement shown as a notification.
  AppNotification _asNotification(Announcement a, String uid) =>
      AppNotification(
        id: 'announcement_${a.id}',
        type: NotificationType.announcement,
        title: a.title,
        body: '${a.body}\n— ${a.authorName}, admin',
        read: !a.isUnreadFor(uid: uid, seenAt: _seenBefore),
        createdAt: a.createdAt,
      );

  @override
  Widget build(BuildContext context) {
    final uid = UserScope.of(context).uid;
    return StreamBuilder<List<Announcement>>(
      stream: _announcements,
      builder: (context, announcements) => StreamBuilder<List<AppNotification>>(
        stream: _stream,
        builder: (context, snapshot) {
          final personal = snapshot.data ?? const <AppNotification>[];
          final items =
              [
                ...personal,
                for (final a in announcements.data ?? const <Announcement>[])
                  _asNotification(a, uid),
              ]..sort(
                (a, b) => (b.createdAt ?? DateTime.now()).compareTo(
                  a.createdAt ?? DateTime.now(),
                ),
              );
          final hasUnread = personal.any((n) => !n.read);

          return Scaffold(
            appBar: AppBar(
              title: const Text('Notifications'),
              actions: [
                if (hasUnread)
                  TextButton(
                    onPressed: () => NotificationService.markAllRead(personal),
                    child: const Text('Mark all read'),
                  ),
                const SizedBox(width: 8),
              ],
            ),
            body: Builder(
              builder: (context) {
                if (snapshot.hasError) {
                  return const StateMessage(
                    icon: Icons.wifi_off_rounded,
                    title: "Couldn't load notifications",
                    message: 'Check your internet connection and try again.',
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: ExpressiveLoadingIndicator());
                }
                if (items.isEmpty) {
                  return const StateMessage(
                    icon: Icons.notifications_none_rounded,
                    title: 'No notifications yet',
                    message:
                        'Updates about your account, sessions and discussions '
                        'will appear here.',
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: items.length,
                  itemBuilder: (context, i) => _NotificationTile(
                    item: items[i],
                    index: i,
                    count: items.length,
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final AppNotification item;
  final int index;
  final int count;

  const _NotificationTile({
    required this.item,
    required this.index,
    required this.count,
  });

  ({IconData icon, Color bg, Color fg}) _style(
    ColorScheme s,
  ) => switch (item.type) {
    NotificationType.accountVerified || NotificationType.accountReinstated => (
      icon: Icons.verified_rounded,
      bg: s.primaryContainer,
      fg: s.onPrimaryContainer,
    ),
    NotificationType.accountSuspended => (
      icon: Icons.block_rounded,
      bg: s.errorContainer,
      fg: s.onErrorContainer,
    ),
    NotificationType.sessionRequested => (
      icon: Icons.event_note_rounded,
      bg: s.tertiaryContainer,
      fg: s.onTertiaryContainer,
    ),
    NotificationType.sessionAccepted => (
      icon: Icons.event_available_rounded,
      bg: s.primaryContainer,
      fg: s.onPrimaryContainer,
    ),
    NotificationType.sessionDeclined || NotificationType.sessionCancelled => (
      icon: Icons.event_busy_rounded,
      bg: s.errorContainer,
      fg: s.onErrorContainer,
    ),
    NotificationType.sessionReviewed => (
      icon: Icons.star_rounded,
      bg: s.tertiaryContainer,
      fg: s.onTertiaryContainer,
    ),
    NotificationType.forumReply => (
      icon: Icons.forum_rounded,
      bg: s.secondaryContainer,
      fg: s.onSecondaryContainer,
    ),
    NotificationType.groupJoined ||
    NotificationType.groupJoinRequest ||
    NotificationType.groupJoinApproved => (
      icon: Icons.groups_rounded,
      bg: s.primaryContainer,
      fg: s.onPrimaryContainer,
    ),
    NotificationType.announcement => (
      icon: Icons.campaign_rounded,
      bg: s.tertiary,
      fg: s.onTertiary,
    ),
    NotificationType.groupClosed || NotificationType.groupRemoved => (
      icon: Icons.group_off_rounded,
      bg: s.errorContainer,
      fg: s.onErrorContainer,
    ),
    NotificationType.contentRemoved => (
      icon: Icons.flag_rounded,
      bg: s.errorContainer,
      fg: s.onErrorContainer,
    ),
    NotificationType.contentRestored => (
      icon: Icons.verified_rounded,
      bg: s.primaryContainer,
      fg: s.onPrimaryContainer,
    ),
    NotificationType.groupJoinDeclined => (
      icon: Icons.group_off_rounded,
      bg: s.errorContainer,
      fg: s.onErrorContainer,
    ),
    _ => (
      icon: Icons.notifications_rounded,
      bg: s.secondaryContainer,
      fg: s.onSecondaryContainer,
    ),
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final style = _style(scheme);
    const big = Radius.circular(24);
    const small = Radius.circular(6);
    final radius = BorderRadius.vertical(
      top: index == 0 ? big : small,
      bottom: index == count - 1 ? big : small,
    );

    return Padding(
      padding: EdgeInsets.only(bottom: index == count - 1 ? 0 : 2),
      child: Dismissible(
        key: ValueKey(item.id),
        // Announcements are shared by everyone, so they can't be deleted.
        direction: item.type == NotificationType.announcement
            ? DismissDirection.none
            : DismissDirection.endToStart,
        onDismissed: (_) => NotificationService.delete(item.id),
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 24),
          decoration: BoxDecoration(
            color: scheme.errorContainer,
            borderRadius: radius,
          ),
          child: Icon(Icons.delete_outline, color: scheme.onErrorContainer),
        ),
        child: Material(
          color: item.read
              ? scheme.surfaceContainer
              : scheme.surfaceContainerHighest,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              if (item.type == NotificationType.announcement) return;
              if (!item.read) NotificationService.markRead(item.id);
              // Session notifications open the Sessions tab.
              if (NotificationType.isSession(item.type)) {
                Navigator.of(context).popUntil((r) => r.isFirst);
                MainNavigation.tab.value = MainNavigation.sessions;
                // ...on the view the notification is about.
                SessionsScreen.view.value = switch (item.type) {
                  NotificationType.sessionRequested => SessionsView.requests,
                  NotificationType.sessionAccepted => SessionsView.upcoming,
                  _ => SessionsView.past,
                };
              }
              // Group notifications open the group.
              if (NotificationType.isGroup(item.type) && item.refId != null) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => GroupScreen(groupId: item.refId!),
                  ),
                );
              }
              // Forum notifications open the thread.
              if (item.type == NotificationType.forumReply &&
                  item.refId != null) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ThreadScreen(threadId: item.refId!),
                  ),
                );
              }
            },
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ShapeBox(
                    shape: ExpressiveShapes.cookie,
                    color: style.bg,
                    size: 44,
                    child: Icon(style.icon, size: 22, color: style.fg),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (item.type == NotificationType.announcement)
                          Text(
                            'ANNOUNCEMENT',
                            style: text.labelSmall!.copyWith(
                              color: scheme.tertiary,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1,
                            ),
                          ),
                        Text(
                          item.title,
                          style: text.titleSmall!.copyWith(
                            fontWeight: item.read
                                ? FontWeight.w600
                                : FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.body,
                          style: text.bodyMedium!.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        if (item.createdAt != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            timeAgo(item.createdAt!),
                            style: text.labelSmall!.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (!item.read)
                    Padding(
                      padding: const EdgeInsets.only(left: 8, top: 4),
                      child: CircleAvatar(
                        radius: 5,
                        backgroundColor: scheme.primary,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "just now", "5 min ago", "3 h ago", "2 d ago", then the date.
String timeAgo(DateTime time) {
  final diff = DateTime.now().difference(time);
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24) return '${diff.inHours} h ago';
  if (diff.inDays < 7) return '${diff.inDays} d ago';
  return '${time.day}/${time.month}/${time.year}';
}
