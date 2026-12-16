import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fyp1/AppTheme.dart';
import 'package:fyp1/AdminTools.dart';
import 'package:fyp1/Expressive.dart';
import 'package:fyp1/HubScreen.dart' show materialKindColors;
import 'package:fyp1/MaterialFormScreen.dart';
import 'package:fyp1/MaterialService.dart';
import 'package:fyp1/NotificationsScreen.dart' show timeAgo;
import 'package:fyp1/SessionsScreen.dart' show initialsOf;
import 'package:fyp1/UserProfile.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:fyp1/ModerationScreen.dart' show ReportButton;
import 'package:fyp1/ModerationService.dart' show ReportType;

/// Full view of one learning material: the whole note, or the link with an
/// "Open" button. Live, so edits show up straight away.
class MaterialDetailScreen extends StatefulWidget {
  final String materialId;

  const MaterialDetailScreen({super.key, required this.materialId});

  @override
  State<MaterialDetailScreen> createState() => _MaterialDetailScreenState();
}

class _MaterialDetailScreenState extends State<MaterialDetailScreen> {
  late final Stream<LearningMaterial?> _material = MaterialService.watch(
    widget.materialId,
  );

  void _show(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _open(String url) async {
    final uri = Uri.tryParse(url);
    var opened = false;
    if (uri != null) {
      try {
        opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (_) {
        opened = false;
      }
    }
    if (!opened && mounted) {
      _show("Couldn't open the link. Copy it and open it in your browser.");
    }
  }

  void _copy(String value, String message) {
    Clipboard.setData(ClipboardData(text: value));
    _show(message);
  }

  Future<void> _delete(LearningMaterial m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.delete_outline),
        title: const Text('Delete this material?'),
        content: Text(
          '"${m.title}" will be removed for everyone.',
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
    final error = await MaterialService.delete(m);
    if (!mounted) return;
    _show(error ?? 'Material deleted');
    if (error == null) Navigator.pop(context);
  }

  // --- Admin moderation ------------------------------------------------------

  Future<void> _hide(LearningMaterial m) async {
    final reason = await askAdminReason(
      context,
      icon: Icons.visibility_off_outlined,
      title: 'Hide this material?',
      message:
          'Students will no longer see it. ${m.ownerName} is notified '
          'with your reason. You can restore it later.',
      action: 'Hide',
    );
    if (reason == null || !mounted) return;
    final error = await MaterialService.setHidden(
      m,
      hide: true,
      reason: reason,
    );
    if (!mounted) return;
    _show(error ?? 'Material hidden');
  }

  Future<void> _restore(LearningMaterial m) async {
    final ok = await confirmAdmin(
      context,
      title: 'Restore this material?',
      message: 'It will be visible to every student again.',
      action: 'Restore',
    );
    if (!ok || !mounted) return;
    final error = await MaterialService.setHidden(m, hide: false);
    if (!mounted) return;
    _show(error ?? 'Material restored');
  }

  Future<void> _adminDelete(LearningMaterial m) async {
    final reason = await askAdminReason(
      context,
      icon: Icons.delete_outline,
      title: 'Delete this material?',
      message:
          '"${m.title}" is removed for good. ${m.ownerName} is notified '
          'with your reason.',
      action: 'Delete',
    );
    if (reason == null || !mounted) return;
    final error = await MaterialService.adminDelete(m, reason);
    if (!mounted) return;
    _show(error ?? 'Material deleted');
    if (error == null) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<LearningMaterial?>(
      stream: _material,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            appBar: AppBar(),
            body: const StateMessage(
              icon: Icons.wifi_off_rounded,
              title: "Couldn't load this material",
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
        final m = snapshot.data;
        if (m == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const StateMessage(
              icon: Icons.delete_outline,
              title: 'No longer available',
              message: 'This material has been deleted.',
            ),
          );
        }
        return _content(context, m);
      },
    );
  }

  Widget _content(BuildContext context, LearningMaterial m) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final colors = materialKindColors(scheme, m.kind);
    final mine = m.ownerId == UserScope.of(context).uid;
    final admin = UserScope.of(context).isAdmin;
    final edited =
        m.updatedAt != null &&
        m.createdAt != null &&
        m.updatedAt!.difference(m.createdAt!).inMinutes >= 1;

    return Scaffold(
      appBar: AppBar(
        title: Text(MaterialKind.label(m.kind)),
        actions: [
          if (admin) ...[
            if (m.isHidden)
              TextButton.icon(
                onPressed: () => _restore(m),
                icon: const Icon(Icons.visibility_outlined),
                label: const Text('Restore'),
              )
            else
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: scheme.error),
                onPressed: () => _hide(m),
                icon: const Icon(Icons.visibility_off_outlined),
                label: const Text('Hide'),
              ),
            IconButton(
              tooltip: 'Delete',
              color: scheme.error,
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _adminDelete(m),
            ),
          ] else if (mine) ...[
            IconButton(
              tooltip: 'Edit',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => MaterialFormScreen(existing: m),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _delete(m),
            ),
          ] else
            ReportButton(
              type: ReportType.material,
              contentId: m.id,
              title: m.title,
              preview: m.isLink ? m.url : m.body,
              ownerId: m.ownerId,
              ownerName: m.ownerName,
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (m.isHidden) ...[
              AdminNotice(
                icon: Icons.visibility_off_rounded,
                danger: true,
                text: [
                  'Hidden by an admin. Students can\'t see this material.',
                  if (m.moderationReason.isNotEmpty)
                    'Reason: ${m.moderationReason}',
                ].join('\n'),
              ),
              const SizedBox(height: 12),
            ] else if (admin) ...[
              const AdminNotice(
                icon: Icons.admin_panel_settings_outlined,
                text:
                    'Admin view: you can hide or delete this material, but '
                    'not edit it.',
              ),
              const SizedBox(height: 12),
            ],
            // Hero card in the kind's colour.
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: colors.bg,
                borderRadius: BorderRadius.circular(
                  AppTheme.cornerExtraLargeIncreased,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(MaterialKind.icon(m.kind), color: colors.fg),
                      const SizedBox(width: 8),
                      Text(
                        '${MaterialKind.label(m.kind)} • ${m.subject}',
                        style: text.labelLarge!.copyWith(color: colors.fg),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    m.title,
                    style: text.headlineMedium!.copyWith(
                      color: colors.fg,
                      height: 1.15,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Who shared it.
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    ShapedAvatar(
                      size: 44,
                      background: scheme.primary,
                      foreground: scheme.onPrimary,
                      initials: initialsOf(m.ownerName),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            mine ? 'Shared by you' : 'Shared by ${m.ownerName}',
                            style: text.titleSmall,
                          ),
                          Text(
                            [
                              if (m.createdAt != null) timeAgo(m.createdAt!),
                              if (edited) 'edited',
                            ].join(' • '),
                            style: text.bodySmall!.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            if (m.description.isNotEmpty) ...[
              const SizedBox(height: 24),
              const SectionHeader(
                title: 'About',
                icon: Icons.info_outline_rounded,
              ),
              const SizedBox(height: 12),
              Text(
                m.description,
                style: text.bodyLarge!.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.5,
                ),
              ),
            ],

            const SizedBox(height: 24),
            if (m.isLink) ...[
              const SectionHeader(title: 'Link', icon: Icons.link_rounded),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(AppTheme.cornerLarge),
                ),
                child: SelectableText(
                  m.url,
                  style: text.bodyMedium!.copyWith(color: scheme.primary),
                ),
              ),
            ] else ...[
              const SectionHeader(
                title: 'Notes',
                icon: Icons.sticky_note_2_outlined,
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(
                    AppTheme.cornerExtraLarge,
                  ),
                ),
                child: SelectableText(
                  m.body,
                  style: text.bodyLarge!.copyWith(height: 1.6),
                ),
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: m.isLink
            ? Row(
                children: [
                  IconButton.filledTonal(
                    tooltip: 'Copy link',
                    iconSize: 24,
                    style: IconButton.styleFrom(
                      minimumSize: const Size(60, 60),
                    ),
                    onPressed: () => _copy(m.url, 'Link copied'),
                    icon: const Icon(Icons.copy_rounded),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => _open(m.url),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(60),
                      ),
                      icon: const Icon(Icons.open_in_new_rounded),
                      label: Text(
                        'Open ${MaterialKind.label(m.kind).toLowerCase()}',
                      ),
                    ),
                  ),
                ],
              )
            : FilledButton.tonalIcon(
                onPressed: () => _copy(m.body, 'Notes copied'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(60),
                ),
                icon: const Icon(Icons.copy_rounded),
                label: const Text('Copy notes'),
              ),
      ),
    );
  }
}
