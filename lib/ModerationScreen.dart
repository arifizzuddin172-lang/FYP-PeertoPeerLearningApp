import 'package:flutter/material.dart';
import 'package:fyp1/AppTheme.dart';
import 'package:fyp1/Expressive.dart';
import 'package:fyp1/ForumScreen.dart' show ThreadScreen;
import 'package:fyp1/MaterialDetailScreen.dart';
import 'package:fyp1/ModerationService.dart';
import 'package:fyp1/NotificationsScreen.dart' show timeAgo;
import 'package:fyp1/UserProfile.dart';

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

// -----------------------------------------------------------------------------
// Report button (students)
// -----------------------------------------------------------------------------

/// ⚑ button that opens the report sheet for one item. Hidden for the
/// item's owner.
class ReportButton extends StatelessWidget {
  final String type;
  final String contentId;
  final String? parentId;
  final String title;
  final String preview;
  final String ownerId;
  final String ownerName;

  /// Smaller icon, for use inside list items.
  final bool compact;

  const ReportButton({
    super.key,
    required this.type,
    required this.contentId,
    this.parentId,
    required this.title,
    required this.preview,
    required this.ownerId,
    required this.ownerName,
    this.compact = false,
  });

  Future<void> _open(BuildContext context) async {
    if (await ModerationService.alreadyReported(type, contentId)) {
      if (context.mounted) {
        _snack(
          context,
          'You have already reported this. An admin will review it.',
        );
      }
      return;
    }
    if (!context.mounted) return;
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ReportSheet(button: this),
    );
    if (sent == true && context.mounted) {
      _snack(context, 'Thanks. An admin will review your report.');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (UserScope.of(context).uid == ownerId) return const SizedBox.shrink();
    return IconButton(
      tooltip: 'Report',
      visualDensity: compact ? VisualDensity.compact : null,
      icon: Icon(Icons.outlined_flag_rounded, size: compact ? 18 : null),
      onPressed: () => _open(context),
    );
  }
}

class _ReportSheet extends StatefulWidget {
  final ReportButton button;
  const _ReportSheet({required this.button});

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  final _detailsController = TextEditingController();
  String? _reason;
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _detailsController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_reason == null) {
      setState(() => _error = 'Choose a reason.');
      return;
    }
    final b = widget.button;
    final me = UserScope.of(context);
    setState(() {
      _sending = true;
      _error = null;
    });
    final error = await ModerationService.report(
      type: b.type,
      contentId: b.contentId,
      parentId: b.parentId,
      title: b.title,
      preview: b.preview,
      ownerId: b.ownerId,
      ownerName: b.ownerName,
      reason: _reason!,
      details: _detailsController.text,
      reporterName: me.fullName.isEmpty ? 'A student' : me.fullName,
    );
    if (!mounted) return;
    if (error == null) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _sending = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Report ${ReportType.label(widget.button.type).toLowerCase()}',
                style: text.headlineSmall,
              ),
              const SizedBox(height: 4),
              Text(
                'Reports are private. An admin will review it and may hide '
                'or remove it.',
                style: text.bodyMedium!.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              RadioGroup<String>(
                groupValue: _reason,
                onChanged: (v) {
                  if (_sending) return;
                  setState(() {
                    _reason = v;
                    _error = null;
                  });
                },
                child: Column(
                  children: [
                    for (final r in ReportReason.all)
                      RadioListTile<String>(
                        value: r,
                        title: Text(ReportReason.label(r)),
                        contentPadding: EdgeInsets.zero,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _detailsController,
                minLines: 2,
                maxLines: 4,
                maxLength: 500,
                enabled: !_sending,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'More details (optional)',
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
                  backgroundColor: scheme.error,
                  foregroundColor: scheme.onError,
                ),
                icon: _sending
                    ? SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 3,
                          color: scheme.onSurface,
                        ),
                      )
                    : const Icon(Icons.flag_rounded),
                label: Text(_sending ? 'Sending...' : 'Send report'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Admin moderation queue
// -----------------------------------------------------------------------------

class ModerationScreen extends StatefulWidget {
  const ModerationScreen({super.key});

  @override
  State<ModerationScreen> createState() => _ModerationScreenState();
}

class _ModerationScreenState extends State<ModerationScreen> {
  final Stream<List<ReportGroup>> _groups = ModerationService.groups();
  bool _showResolved = false;
  final Set<String> _busy = {};

  Future<void> _act(ReportGroup g, String action) async {
    final r = g.first;
    String note = '';

    // Hiding or deleting: confirm and optionally explain to the owner.
    if (action == ReportAction.hidden || action == ReportAction.deleted) {
      final result = await showDialog<String>(
        context: context,
        builder: (_) => _ActionDialog(
          action: action,
          ownerName: r.ownerName,
          what: ReportType.label(r.type).toLowerCase(),
        ),
      );
      if (result == null || !mounted) return;
      note = result;
    }

    setState(() => _busy.add(r.contentKey));
    final error = await ModerationService.resolve(g, action, note: note);
    if (!mounted) return;
    setState(() => _busy.remove(r.contentKey));
    _snack(
      context,
      error ??
          switch (action) {
            ReportAction.hidden => 'Hidden. ${r.ownerName} was notified.',
            ReportAction.deleted => 'Deleted. ${r.ownerName} was notified.',
            ReportAction.restored => 'Restored',
            _ => 'Report dismissed',
          },
      error: error != null,
    );
  }

  void _view(ContentReport r) {
    final Widget? page = switch (r.type) {
      ReportType.material => MaterialDetailScreen(materialId: r.contentId),
      ReportType.thread => ThreadScreen(threadId: r.contentId),
      ReportType.reply when r.parentId != null => ThreadScreen(
        threadId: r.parentId!,
      ),
      _ => null,
    };
    if (page == null) {
      _snack(context, 'The report shows the reported text above.');
      return;
    }
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    if (!UserScope.of(context).isAdmin) {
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
      body: StreamBuilder<List<ReportGroup>>(
        stream: _groups,
        builder: (context, snapshot) {
          final all = snapshot.data ?? const <ReportGroup>[];
          final open = all.where((g) => g.isOpen).toList();
          final resolved = all.where((g) => !g.isOpen).toList();
          final shown = _showResolved ? resolved : open;

          final Widget content;
          if (snapshot.hasError) {
            content = const SliverFillRemaining(
              hasScrollBody: false,
              child: StateMessage(
                icon: Icons.lock_outline,
                title: "Couldn't load reports",
                message:
                    'Check your connection, and that the latest '
                    'firestore.rules are published.',
              ),
            );
          } else if (!snapshot.hasData) {
            content = const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: ExpressiveLoadingIndicator()),
            );
          } else if (shown.isEmpty) {
            content = SliverFillRemaining(
              hasScrollBody: false,
              child: StateMessage(
                icon: _showResolved
                    ? Icons.history_rounded
                    : Icons.verified_user_outlined,
                title: _showResolved ? 'Nothing resolved yet' : 'All clear',
                message: _showResolved
                    ? 'Reports you act on will be listed here.'
                    : 'There are no open reports.',
              ),
            );
          } else {
            content = SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              sliver: SliverList.separated(
                itemCount: shown.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, i) {
                  final g = shown[i];
                  return _ReportCard(
                    group: g,
                    busy: _busy.contains(g.first.contentKey),
                    onAct: (a) => _act(g, a),
                    onView: () => _view(g.first),
                  );
                },
              ),
            );
          }

          return CustomScrollView(
            slivers: [
              const SliverAppBar.large(title: Text('Content reports')),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: SegmentedButton<bool>(
                    segments: [
                      ButtonSegment(
                        value: false,
                        label: Text('Open (${open.length})'),
                      ),
                      ButtonSegment(
                        value: true,
                        label: Text('Resolved (${resolved.length})'),
                      ),
                    ],
                    selected: {_showResolved},
                    showSelectedIcon: false,
                    onSelectionChanged: (s) =>
                        setState(() => _showResolved = s.first),
                  ),
                ),
              ),
              content,
            ],
          );
        },
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  final ReportGroup group;
  final bool busy;
  final void Function(String action) onAct;
  final VoidCallback onView;

  const _ReportCard({
    required this.group,
    required this.busy,
    required this.onAct,
    required this.onView,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final r = group.first;
    final n = group.reports.length;
    final resolution = group.reports
        .map((x) => x.resolution)
        .whereType<String>()
        .firstOrNull;
    final canHide = ReportType.canHide(r.type);
    final canView = r.type != ReportType.skill;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ShapeBox(
                  shape: ExpressiveShapes.cookie,
                  color: group.isOpen
                      ? scheme.errorContainer
                      : scheme.surfaceContainerHighest,
                  size: 44,
                  child: Icon(
                    Icons.flag_rounded,
                    size: 22,
                    color: group.isOpen
                        ? scheme.onErrorContainer
                        : scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ReportType.label(r.type),
                        style: text.labelMedium!.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'By ${r.ownerName} • $n '
                        '${n == 1 ? 'report' : 'reports'}',
                        style: text.bodySmall!.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!group.isOpen && resolution != null)
                  Chip(
                    label: Text(ReportAction.label(resolution)),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(r.title, style: text.titleMedium),
            if (r.preview.isNotEmpty && r.preview != r.title) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(AppTheme.cornerLarge),
                ),
                child: Text(
                  r.preview,
                  maxLines: 5,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodyMedium,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final e in group.reasonCounts)
                  Chip(
                    label: Text(
                      e.value > 1
                          ? '${ReportReason.label(e.key)} ×${e.value}'
                          : ReportReason.label(e.key),
                    ),
                    visualDensity: VisualDensity.compact,
                    backgroundColor: scheme.errorContainer,
                    labelStyle: text.labelMedium!.copyWith(
                      color: scheme.onErrorContainer,
                    ),
                    side: BorderSide.none,
                  ),
              ],
            ),
            // Reporters' details.
            for (final x in group.reports.where((x) => x.details.isNotEmpty))
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  '${x.reporterName}: "${x.details}"'
                  '${x.createdAt == null ? '' : ' • ${timeAgo(x.createdAt!)}'}',
                  style: text.bodySmall!.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            const SizedBox(height: 16),
            if (busy)
              const Center(child: ExpressiveLoadingIndicator(size: 40))
            else if (group.isOpen)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: [
                  if (canView)
                    TextButton(onPressed: onView, child: const Text('View')),
                  OutlinedButton(
                    onPressed: () => onAct(ReportAction.dismissed),
                    child: const Text('Dismiss'),
                  ),
                  if (canHide)
                    FilledButton.tonal(
                      onPressed: () => onAct(ReportAction.hidden),
                      child: const Text('Hide'),
                    ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: scheme.error,
                      foregroundColor: scheme.onError,
                    ),
                    onPressed: () => onAct(ReportAction.deleted),
                    child: const Text('Delete'),
                  ),
                ],
              )
            else if (resolution == ReportAction.hidden)
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  onPressed: () => onAct(ReportAction.restored),
                  icon: const Icon(Icons.settings_backup_restore_rounded),
                  label: const Text('Restore'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Confirms hide/delete, with an optional reason sent to the owner.
class _ActionDialog extends StatefulWidget {
  final String action;
  final String ownerName;
  final String what;

  const _ActionDialog({
    required this.action,
    required this.ownerName,
    required this.what,
  });

  @override
  State<_ActionDialog> createState() => _ActionDialogState();
}

class _ActionDialogState extends State<_ActionDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hiding = widget.action == ReportAction.hidden;
    return AlertDialog(
      icon: Icon(
        hiding ? Icons.visibility_off_outlined : Icons.delete_outline,
        color: scheme.error,
      ),
      title: Text(
        hiding ? 'Hide this ${widget.what}?' : 'Delete this ${widget.what}?',
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            hiding
                ? 'Students will no longer see it. You can restore it later. '
                      '${widget.ownerName} will be notified.'
                : 'It will be removed permanently. ${widget.ownerName} will '
                      'be notified.',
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
              labelText: 'Reason for the owner (optional)',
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
            backgroundColor: scheme.error,
            foregroundColor: scheme.onError,
          ),
          onPressed: () => Navigator.pop(context, _controller.text),
          child: Text(hiding ? 'Hide' : 'Delete'),
        ),
      ],
    );
  }
}
