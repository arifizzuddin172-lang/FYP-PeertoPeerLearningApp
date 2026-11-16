import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fyp1/AppTheme.dart';
import 'package:fyp1/AvailabilityScreen.dart'
    show formatDay, formatTime, formatDuration;
import 'package:fyp1/AvailabilityService.dart';
import 'package:fyp1/Expressive.dart';
import 'package:fyp1/NotificationsScreen.dart' show timeAgo, NotificationBell;
import 'package:fyp1/SessionService.dart';
import 'package:fyp1/RateSessionSheet.dart';
import 'package:fyp1/UserProfile.dart';
import 'package:fyp1/PublicProfileScreen.dart' show ProfileLink;

/// "Thu, Nov 19, 2:00 PM" for notifications and dialogs.
String sessionWhen(BuildContext context, Session s) =>
    '${formatDay(context, s.start)}, ${formatTime(context, s.start)}';

/// Initials from a name, e.g. "Ahmad Danial" -> "AD".
String initialsOf(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
  final s = parts.take(2).map((p) => p[0]).join().toUpperCase();
  return s.isEmpty ? '?' : s;
}

/// "Today", "Tomorrow", "in 3 days" etc. for an upcoming session.
String startsIn(DateTime start) {
  final now = DateTime.now();
  final days = DateUtils.dateOnly(
    start,
  ).difference(DateUtils.dateOnly(now)).inDays;
  if (days == 0) {
    final mins = start.difference(now).inMinutes;
    if (mins <= 0) return 'Now';
    if (mins < 60) return 'In $mins min';
    return 'Today';
  }
  if (days == 1) return 'Tomorrow';
  return 'In $days days';
}

enum SessionsView { upcoming, requests, past }

/// Sessions tab, for both sides:
/// - Upcoming: accepted sessions not yet finished (mentoring or learning).
/// - Requests: requests waiting for your answer, and requests you sent.
/// - Past: finished, declined and cancelled sessions.
class SessionsScreen extends StatefulWidget {
  const SessionsScreen({super.key});

  /// Selected view. Notifications set this to open the right list.
  static final view = ValueNotifier<SessionsView>(SessionsView.upcoming);

  @override
  State<SessionsScreen> createState() => _SessionsScreenState();
}

class _SessionsScreenState extends State<SessionsScreen> {
  Stream<List<Session>>? _asMentor;
  Stream<List<Session>>? _asMentee;

  /// Session ids currently being updated (shows a spinner).
  final Set<String> _busy = {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final uid = UserScope.of(context).uid;
    _asMentor ??= SessionService.asMentor(uid);
    _asMentee ??= SessionService.asMentee(uid);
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

  Future<void> _run(
    Session s,
    Future<String?> Function() action,
    String success,
  ) async {
    setState(() => _busy.add(s.id));
    final error = await action();
    if (!mounted) return;
    setState(() => _busy.remove(s.id));
    _show(error ?? success, error: error != null);
  }

  Future<void> _accept(Session s, List<Session> allPending) async {
    final competing = allPending
        .where((o) => o.slotId == s.slotId && o.id != s.id)
        .toList();

    if (competing.isNotEmpty) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.event_available_rounded),
          title: const Text('Accept this request?'),
          content: Text(
            '${competing.length} other '
            '${competing.length == 1 ? 'student has' : 'students have'} '
            'asked for this time. '
            '${competing.length == 1 ? 'Their request' : 'Their requests'} '
            'will be declined automatically.',
            textAlign: TextAlign.center,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Accept'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }

    final when = sessionWhen(context, s);
    await _run(
      s,
      () => SessionService.accept(s, competing: competing, whenLabel: when),
      'Session with ${s.menteeName} booked',
    );
  }

  Future<void> _decline(Session s) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _DeclineDialog(menteeName: s.menteeName),
    );
    if (reason == null || !mounted) return;
    final when = sessionWhen(context, s);
    await _run(
      s,
      () => SessionService.decline(s, reason: reason, whenLabel: when),
      'Request declined',
    );
  }

  Future<void> _cancel(Session s, {required bool asMentor}) async {
    final other = asMentor ? s.menteeName : s.mentorName;
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _CancelDialog(otherName: other, withdrawing: s.isPending),
    );
    if (reason == null || !mounted) return;
    final when = sessionWhen(context, s);
    await _run(
      s,
      () => SessionService.cancel(s, reason: reason, whenLabel: when),
      s.isPending ? 'Request withdrawn' : 'Session cancelled',
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Session>>(
      stream: _asMentor,
      builder: (context, mentorSnap) => StreamBuilder<List<Session>>(
        stream: _asMentee,
        builder: (context, menteeSnap) => ValueListenableBuilder<SessionsView>(
          valueListenable: SessionsScreen.view,
          builder: (context, view, _) =>
              _buildBody(context, view, mentorSnap, menteeSnap),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    SessionsView view,
    AsyncSnapshot<List<Session>> mentorSnap,
    AsyncSnapshot<List<Session>> menteeSnap,
  ) {
    final now = DateTime.now();
    final mentoring = mentorSnap.data ?? const <Session>[];
    final learning = menteeSnap.data ?? const <Session>[];

    // Requests waiting for my answer (as mentor).
    final incoming = mentoring.where((s) => s.isPending).toList();
    final incomingLive = incoming.where((s) => s.start.isAfter(now)).toList();
    final incomingExpired = incoming
        .where((s) => !s.start.isAfter(now))
        .toList();
    // Requests I sent that are still waiting (as mentee).
    final outgoing =
        learning.where((s) => s.isPending && s.start.isAfter(now)).toList()
          ..sort((a, b) => a.start.compareTo(b.start));

    final upcoming = [
      ...mentoring.where((s) => s.isUpcoming),
      ...learning.where((s) => s.isUpcoming),
    ]..sort((a, b) => a.start.compareTo(b.start));

    final past = [
      ...mentoring.where((s) => s.isCompleted || s.isRejected || s.isCancelled),
      ...learning.where(
        (s) =>
            s.isCompleted ||
            s.isRejected ||
            s.isCancelled ||
            (s.isPending && !s.start.isAfter(now)),
      ),
    ]..sort((a, b) => b.start.compareTo(a.start));

    final requestCount = incomingLive.length;

    final Widget content;
    if (mentorSnap.hasError || menteeSnap.hasError) {
      content = const SliverFillRemaining(
        hasScrollBody: false,
        child: StateMessage(
          icon: Icons.wifi_off_rounded,
          title: "Couldn't load your sessions",
          message:
              'Check your connection, and that the latest firestore.rules '
              'are published.',
        ),
      );
    } else if (!mentorSnap.hasData || !menteeSnap.hasData) {
      content = const SliverFillRemaining(
        hasScrollBody: false,
        child: Center(child: ExpressiveLoadingIndicator()),
      );
    } else {
      content = switch (view) {
        SessionsView.upcoming => _upcomingList(upcoming),
        SessionsView.requests => _requestsList(
          incomingLive,
          incomingExpired,
          outgoing,
          incoming,
        ),
        SessionsView.past => _pastList(past),
      };
    }

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          HeroSliverAppBar(
            title: 'Sessions',
            subtitle: 'Your mentoring and learning sessions',
            icon: Icons.event_note_rounded,
            background: Theme.of(context).colorScheme.primaryContainer,
            foreground: Theme.of(context).colorScheme.onPrimaryContainer,
            actions: const [NotificationBell(), SizedBox(width: 8)],
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
              child: SegmentedButton<SessionsView>(
                segments: [
                  const ButtonSegment(
                    value: SessionsView.upcoming,
                    label: Text('Upcoming'),
                  ),
                  ButtonSegment(
                    value: SessionsView.requests,
                    label: Badge(
                      isLabelVisible: requestCount > 0,
                      label: Text('$requestCount'),
                      offset: const Offset(14, -6),
                      child: const Text('Requests'),
                    ),
                  ),
                  const ButtonSegment(
                    value: SessionsView.past,
                    label: Text('Past'),
                  ),
                ],
                selected: {view},
                showSelectedIcon: false,
                onSelectionChanged: (v) => SessionsScreen.view.value = v.first,
              ),
            ),
          ),
          content,
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Views
  // ---------------------------------------------------------------------------

  Widget _empty(IconData icon, String title, String message) =>
      SliverFillRemaining(
        hasScrollBody: false,
        child: StateMessage(icon: icon, title: title, message: message),
      );

  Widget _list(List<Widget> children) => SliverPadding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
    sliver: SliverList.list(children: children),
  );

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );

  Widget _upcomingList(List<Session> upcoming) {
    if (upcoming.isEmpty) {
      return _empty(
        Icons.event_available_outlined,
        'Nothing scheduled',
        'Accepted sessions will appear here, whether you are mentoring or '
            'learning. Request one from a skill on Explore.',
      );
    }
    final uid = UserScope.of(context).uid;
    return _list([
      for (final s in upcoming) ...[
        _SessionCard(
          session: s,
          asMentor: s.mentorId == uid,
          busy: _busy.contains(s.id),
          onCancel: s.isLive
              ? null
              : () => _cancel(s, asMentor: s.mentorId == uid),
        ),
        const SizedBox(height: 12),
      ],
    ]);
  }

  Widget _requestsList(
    List<Session> incomingLive,
    List<Session> incomingExpired,
    List<Session> outgoing,
    List<Session> allIncoming,
  ) {
    if (incomingLive.isEmpty && incomingExpired.isEmpty && outgoing.isEmpty) {
      return _empty(
        Icons.inbox_outlined,
        'No requests',
        'Requests students send you, and requests you send to mentors, '
            'will appear here.',
      );
    }
    return _list([
      if (incomingLive.isNotEmpty) ...[
        _heading('Waiting for your answer'),
        for (final s in incomingLive) ...[
          _RequestCard(
            session: s,
            competingCount: incomingLive
                .where((o) => o.slotId == s.slotId && o.id != s.id)
                .length,
            busy: _busy.contains(s.id),
            onAccept: () => _accept(s, allIncoming),
            onDecline: () => _decline(s),
          ),
          const SizedBox(height: 12),
        ],
      ],
      if (outgoing.isNotEmpty) ...[
        _heading('Sent by you'),
        for (final s in outgoing) ...[
          _SessionCard(
            session: s,
            asMentor: false,
            busy: _busy.contains(s.id),
            onCancel: () => _cancel(s, asMentor: false),
          ),
          const SizedBox(height: 12),
        ],
      ],
      if (incomingExpired.isNotEmpty) ...[
        _heading('Time has passed'),
        for (final s in incomingExpired) ...[
          _RequestCard(
            session: s,
            expired: true,
            busy: _busy.contains(s.id),
            onDecline: () => _decline(s),
          ),
          const SizedBox(height: 12),
        ],
      ],
    ]);
  }

  Widget _pastList(List<Session> past) {
    if (past.isEmpty) {
      return _empty(
        Icons.history_rounded,
        'No past sessions',
        'Finished, declined and cancelled sessions will be listed here.',
      );
    }
    final uid = UserScope.of(context).uid;
    return _list([
      for (final s in past) ...[
        _SessionCard(
          session: s,
          asMentor: s.mentorId == uid,
          busy: false,
          onRate: s.menteeId == uid && s.canBeReviewed ? () => _rate(s) : null,
        ),
        const SizedBox(height: 12),
      ],
    ]);
  }

  Future<void> _rate(Session s) async {
    final saved = await showRateSessionSheet(context, s);
    if (saved && mounted) {
      _show('Thanks! Your rating was sent to ${s.mentorName}.');
    }
  }
}

// -----------------------------------------------------------------------------
// Session card (upcoming, sent requests, past)
// -----------------------------------------------------------------------------

class _SessionCard extends StatelessWidget {
  final Session session;

  /// True when the signed-in user is the mentor of this session.
  final bool asMentor;
  final bool busy;
  final VoidCallback? onCancel;

  /// Shown on finished sessions the mentee hasn't rated yet.
  final VoidCallback? onRate;

  const _SessionCard({
    required this.session,
    required this.asMentor,
    required this.busy,
    this.onCancel,
    this.onRate,
  });

  /// Label and colours for the status chip.
  ({String label, Color bg, Color fg}) _status(ColorScheme c) {
    final s = session;
    if (s.isLive) {
      return (label: 'Happening now', bg: c.primary, fg: c.onPrimary);
    }
    if (s.isUpcoming) {
      return (
        label: startsIn(s.start),
        bg: c.primaryContainer,
        fg: c.onPrimaryContainer,
      );
    }
    if (s.isCompleted) {
      return (
        label: 'Completed',
        bg: c.secondaryContainer,
        fg: c.onSecondaryContainer,
      );
    }
    if (s.isPending) {
      return s.start.isAfter(DateTime.now())
          ? (
              label: 'Waiting for answer',
              bg: c.tertiaryContainer,
              fg: c.onTertiaryContainer,
            )
          : (
              label: 'No answer',
              bg: c.surfaceContainerHighest,
              fg: c.onSurfaceVariant,
            );
    }
    if (s.isRejected) {
      return (label: 'Declined', bg: c.errorContainer, fg: c.onErrorContainer);
    }
    return (
      label: 'Cancelled',
      bg: c.surfaceContainerHighest,
      fg: c.onSurfaceVariant,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final s = session;
    final uid = UserScope.of(context).uid;
    final otherName = asMentor ? s.menteeName : s.mentorName;
    final status = _status(scheme);
    final online = s.mode == SessionMode.online;
    final link = online && s.location.isNotEmpty ? s.location : null;
    final faded = s.isRejected || s.isCancelled;

    // Why it ended, if declined or cancelled.
    String? endNote;
    if (s.isRejected && (s.responseNote ?? '').isNotEmpty) {
      endNote = s.responseNote;
    } else if (s.isCancelled) {
      final who = s.cancelledBy == uid ? 'You' : otherName;
      endNote = (s.cancelReason ?? '').isEmpty
          ? '$who cancelled'
          : '$who cancelled: ${s.cancelReason}';
    }

    Widget info(IconData icon, String value, {Widget? trailing}) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: scheme.primary),
          const SizedBox(width: 10),
          Expanded(child: Text(value, style: text.bodyMedium)),
          ?trailing,
        ],
      ),
    );

    return Opacity(
      opacity: faded ? 0.75 : 1,
      child: Card(
        color: s.isLive ? scheme.primaryContainer : null,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  ProfileLink(
                    userId: asMentor ? s.menteeId : s.mentorId,
                    child: ShapedAvatar(
                      size: 48,
                      background: asMentor ? scheme.tertiary : scheme.primary,
                      foreground: asMentor
                          ? scheme.onTertiary
                          : scheme.onPrimary,
                      initials: initialsOf(otherName),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.skillTitle, style: text.titleMedium),
                        Text(
                          asMentor
                              ? 'You are mentoring $otherName'
                              : 'Learning with $otherName',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall!.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: ShapeDecoration(
                      color: status.bg,
                      shape: const StadiumBorder(),
                    ),
                    child: Text(
                      status.label,
                      style: text.labelMedium!.copyWith(
                        color: status.fg,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              info(
                Icons.event_rounded,
                '${formatDay(context, s.start)}, '
                '${formatTime(context, s.start)} – '
                '${formatTime(context, s.end)} '
                '(${formatDuration(s.end.difference(s.start))})',
              ),
              info(
                online ? Icons.videocam_outlined : Icons.place_outlined,
                s.location.isEmpty
                    ? (online
                          ? 'Online • link to be shared'
                          : SessionMode.label(s.mode))
                    : '${SessionMode.label(s.mode)} • ${s.location}',
                trailing: link == null || faded
                    ? null
                    : IconButton(
                        tooltip: 'Copy meeting link',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.copy_rounded, size: 18),
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: link));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Meeting link copied'),
                            ),
                          );
                        },
                      ),
              ),
              if (s.note.isNotEmpty && !s.isCompleted) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(AppTheme.cornerLarge),
                  ),
                  child: Text(
                    '"${s.note}"',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodyMedium!.copyWith(
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
              ],
              if (endNote != null) ...[
                const SizedBox(height: 10),
                Text(
                  endNote,
                  style: text.bodyMedium!.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              // Function 11: rating.
              if (s.isCompleted && s.reviewed && s.rating != null) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text(
                      asMentor ? 'Rated by $otherName' : 'You rated',
                      style: text.labelLarge,
                    ),
                    const SizedBox(width: 8),
                    StarRow(value: s.rating!.toDouble()),
                  ],
                ),
              ] else if (s.canBeReviewed && asMentor) ...[
                const SizedBox(height: 10),
                Text(
                  'Waiting for $otherName to rate this session',
                  style: text.bodyMedium!.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (onRate != null) ...[
                const SizedBox(height: 16),
                FilledButton.tonalIcon(
                  onPressed: onRate,
                  icon: const Icon(Icons.star_rounded),
                  label: const Text('Rate session'),
                ),
              ],
              if (onCancel != null) ...[
                const SizedBox(height: 16),
                if (busy)
                  const Center(child: ExpressiveLoadingIndicator(size: 40))
                else
                  OutlinedButton.icon(
                    onPressed: onCancel,
                    icon: const Icon(Icons.close_rounded),
                    label: Text(
                      s.isPending ? 'Withdraw request' : 'Cancel session',
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: scheme.error,
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Confirms a cancellation, with an optional reason for the other person.
class _CancelDialog extends StatefulWidget {
  final String otherName;
  final bool withdrawing;

  const _CancelDialog({required this.otherName, required this.withdrawing});

  @override
  State<_CancelDialog> createState() => _CancelDialogState();
}

class _CancelDialogState extends State<_CancelDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      icon: Icon(Icons.event_busy_outlined, color: scheme.error),
      title: Text(widget.withdrawing ? 'Withdraw request?' : 'Cancel session?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${widget.otherName} will be notified.'
            '${widget.withdrawing ? '' : ' The time will open up for other students.'}',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            maxLines: 3,
            minLines: 1,
            maxLength: 200,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Reason (optional)'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Keep it'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: scheme.error,
            foregroundColor: scheme.onError,
          ),
          onPressed: () => Navigator.pop(context, _controller.text),
          child: Text(widget.withdrawing ? 'Withdraw' : 'Cancel session'),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Request card (mentor answering)
// -----------------------------------------------------------------------------

class _RequestCard extends StatelessWidget {
  final Session session;
  final int competingCount;
  final bool expired;
  final bool busy;
  final VoidCallback? onAccept;
  final VoidCallback onDecline;

  const _RequestCard({
    required this.session,
    this.competingCount = 0,
    this.expired = false,
    required this.busy,
    this.onAccept,
    required this.onDecline,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final s = session;
    final online = s.mode == SessionMode.online;

    Widget info(IconData icon, String value) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: scheme.primary),
          const SizedBox(width: 10),
          Expanded(child: Text(value, style: text.bodyMedium)),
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
                // The mentor can check the student's profile before
                // accepting.
                ProfileLink(
                  userId: s.menteeId,
                  child: ShapedAvatar(
                    size: 48,
                    background: scheme.tertiary,
                    foreground: scheme.onTertiary,
                    initials: initialsOf(s.menteeName),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.menteeName, style: text.titleMedium),
                      Text(
                        s.createdAt == null
                            ? s.skillTitle
                            : '${s.skillTitle} • ${timeAgo(s.createdAt!)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall!.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            info(
              Icons.event_rounded,
              '${formatDay(context, s.start)}, '
              '${formatTime(context, s.start)} – ${formatTime(context, s.end)}'
              ' (${formatDuration(s.end.difference(s.start))})',
            ),
            info(
              online ? Icons.videocam_outlined : Icons.place_outlined,
              s.location.isEmpty
                  ? SessionMode.label(s.mode)
                  : '${SessionMode.label(s.mode)} • ${s.location}',
            ),
            if (s.note.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(AppTheme.cornerLarge),
                ),
                child: Text(
                  '"${s.note}"',
                  style: text.bodyMedium!.copyWith(fontStyle: FontStyle.italic),
                ),
              ),
            ],
            if (competingCount > 0) ...[
              const SizedBox(height: 10),
              Text(
                '+$competingCount other '
                '${competingCount == 1 ? 'request' : 'requests'} for this time',
                style: text.labelMedium!.copyWith(color: scheme.tertiary),
              ),
            ],
            const SizedBox(height: 16),
            if (busy)
              const Center(child: ExpressiveLoadingIndicator(size: 40))
            else
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: onDecline,
                      child: Text(expired ? 'Dismiss' : 'Decline'),
                    ),
                  ),
                  if (!expired) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: onAccept,
                        icon: const Icon(Icons.check_rounded),
                        label: const Text('Accept'),
                      ),
                    ),
                  ],
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Optional reason when declining, shown to the mentee.
class _DeclineDialog extends StatefulWidget {
  final String menteeName;
  const _DeclineDialog({required this.menteeName});

  @override
  State<_DeclineDialog> createState() => _DeclineDialogState();
}

class _DeclineDialogState extends State<_DeclineDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      icon: const Icon(Icons.event_busy_outlined),
      title: const Text('Decline request?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${widget.menteeName} will be notified. The time stays open for '
            'other students.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            maxLines: 3,
            minLines: 1,
            maxLength: 200,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Reason (optional)',
              hintText: 'e.g. I am not familiar with that topic',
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
          child: const Text('Decline'),
        ),
      ],
    );
  }
}
