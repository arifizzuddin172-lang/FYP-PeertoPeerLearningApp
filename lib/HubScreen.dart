import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fyp1/AppTheme.dart';
import 'package:fyp1/AdminTools.dart';
import 'package:fyp1/CategoryChip.dart';
import 'package:fyp1/Expressive.dart';
import 'package:fyp1/MaterialDetailScreen.dart';
import 'package:fyp1/MaterialFormScreen.dart';
import 'package:fyp1/MaterialService.dart';
import 'package:fyp1/NotificationsScreen.dart' show timeAgo, NotificationBell;
import 'package:fyp1/UserProfile.dart';
import 'package:fyp1/ForumScreen.dart';
import 'package:fyp1/GroupsScreen.dart';

/// Sections of the Hub.
enum HubSection { materials, forum, groups }

/// Collaborative Learning Hub tab (Module 3): Materials, Forum, Groups.
class HubScreen extends StatelessWidget {
  const HubScreen({super.key});

  /// Selected section. Other screens can switch it, e.g. a notification.
  static final section = ValueNotifier<HubSection>(HubSection.materials);

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<HubSection>(
      valueListenable: section,
      // IndexedStack keeps each section's search text and scroll position.
      builder: (context, value, _) => IndexedStack(
        index: value.index,
        children: const [MaterialsTab(), ForumTab(), GroupsTab()],
      ),
    );
  }
}

/// The Hub's big header, shared by its three sections so it looks the same
/// whichever section is open.
class HubHeader extends StatelessWidget {
  const HubHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return HeroSliverAppBar(
      title: 'Learning hub',
      subtitle: 'Share notes, discuss and study together',
      icon: Icons.menu_book_rounded,
      background: scheme.tertiaryContainer,
      foreground: scheme.onTertiaryContainer,
      actions: const [NotificationBell(), SizedBox(width: 8)],
    );
  }
}

/// "Materials | Forum | Groups" switch at the top of each Hub section.
/// Text only, so three segments fit on small phones.
class HubSectionSwitch extends StatelessWidget {
  const HubSectionSwitch({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: ValueListenableBuilder<HubSection>(
        valueListenable: HubScreen.section,
        builder: (context, value, _) => SegmentedButton<HubSection>(
          segments: const [
            ButtonSegment(
              value: HubSection.materials,
              label: Text('Materials'),
            ),
            ButtonSegment(value: HubSection.forum, label: Text('Forum')),
            ButtonSegment(value: HubSection.groups, label: Text('Groups')),
          ],
          selected: {value},
          showSelectedIcon: false,
          onSelectionChanged: (s) => HubScreen.section.value = s.first,
        ),
      ),
    );
  }
}

/// Collaborative Learning Hub tab (Module 3).
/// Functions 12 and 13: share and browse learning materials, with search
/// and filters. (Forum comes in 14, study groups in 15.)
class MaterialsTab extends StatefulWidget {
  const MaterialsTab({super.key});

  @override
  State<MaterialsTab> createState() => _MaterialsTabState();
}

class _MaterialsTabState extends State<MaterialsTab> {
  static const _all = 'All';

  final _searchController = TextEditingController();
  Stream<List<LearningMaterial>>? _materials;
  bool _admin = false;
  bool _hiddenOnly = false;

  // Admins see every material, hidden ones included, so they can manage them.
  Stream<List<LearningMaterial>> _load() =>
      _admin ? MaterialService.all() : MaterialService.visible();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _admin = UserScope.of(context).isAdmin;
    _materials ??= _load();
  }

  String _query = '';
  String? _kind; // null = every type
  String _subject = _all;
  bool _mineOnly = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _retry() => setState(() => _materials = _load());

  bool get _hasFilters =>
      _query.trim().isNotEmpty ||
      _kind != null ||
      _subject != _all ||
      _mineOnly ||
      _hiddenOnly;

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _query = '';
      _kind = null;
      _subject = _all;
      _mineOnly = false;
      _hiddenOnly = false;
    });
  }

  /// Search and filters run on the phone, like Explore.
  List<LearningMaterial> _filter(List<LearningMaterial> items, String uid) {
    final q = _query.trim().toLowerCase();
    return items.where((m) {
      if (_kind != null && m.kind != _kind) return false;
      if (_subject != _all && m.subject != _subject) return false;
      if (_mineOnly && m.ownerId != uid) return false;
      if (_hiddenOnly && !m.isHidden) return false;
      if (q.isEmpty) return true;
      return m.title.toLowerCase().contains(q) ||
          m.description.toLowerCase().contains(q) ||
          m.body.toLowerCase().contains(q) ||
          m.ownerName.toLowerCase().contains(q) ||
          m.subject.toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _share() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const MaterialFormScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = UserScope.of(context).uid;

    return Scaffold(
      // Admins view and moderate; they don't share materials.
      floatingActionButton: _admin
          ? null
          : FloatingActionButton.extended(
              heroTag: 'fab-materials',
              onPressed: _share,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Share material'),
            ),
      body: StreamBuilder<List<LearningMaterial>>(
        stream: _materials,
        builder: (context, snapshot) {
          final all = snapshot.data ?? const <LearningMaterial>[];
          final items = _filter(all, uid);

          final Widget content;
          if (snapshot.hasError) {
            content = SliverFillRemaining(
              hasScrollBody: false,
              child: StateMessage(
                icon: Icons.wifi_off_rounded,
                title: "Couldn't load materials",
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
                icon: Icons.menu_book_outlined,
                title: 'No materials yet',
                message:
                    'Be the first to share notes, slides or useful links '
                    'with other students.',
              ),
            );
          } else if (items.isEmpty) {
            content = SliverFillRemaining(
              hasScrollBody: false,
              // Bottom padding keeps the button clear of "Share material".
              child: Padding(
                padding: const EdgeInsets.only(bottom: 96),
                child: StateMessage(
                  icon: Icons.search_off,
                  title: 'No matching materials',
                  message: 'Try another keyword, or remove a filter.',
                  actionLabel: 'Clear filters',
                  onAction: _clearFilters,
                ),
              ),
            );
          } else {
            content = SliverPadding(
              // Room at the bottom so the button doesn't cover the last card.
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
              sliver: SliverList.separated(
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, i) => MaterialCard(
                  material: items[i],
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          MaterialDetailScreen(materialId: items[i].id),
                    ),
                  ),
                ),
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
                      hintText: 'Search materials',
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
                // Type filter (+ "Mine").
                SliverToBoxAdapter(child: _typeBar()),
                // Subject filter.
                SliverToBoxAdapter(child: _subjectBar()),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 12, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${items.length} '
                            '${items.length == 1 ? 'material' : 'materials'}',
                            style: Theme.of(context).textTheme.titleMedium!
                                .copyWith(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                ),
                          ),
                        ),
                        if (_hasFilters)
                          TextButton(
                            onPressed: _clearFilters,
                            child: const Text('Clear filters'),
                          ),
                      ],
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

  Widget _chipBar(List<Widget> chips) => SizedBox(
    height: 52,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      itemCount: chips.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (_, i) => chips[i],
    ),
  );

  Widget _typeBar() => _chipBar([
    CategoryChip(
      label: 'All types',
      isSelected: _kind == null,
      onTap: () => setState(() => _kind = null),
    ),
    for (final k in MaterialKind.all)
      CategoryChip(
        label: MaterialKind.label(k),
        isSelected: _kind == k,
        onTap: () => setState(() => _kind = _kind == k ? null : k),
      ),
    if (_admin)
      CategoryChip(
        label: 'Hidden',
        isSelected: _hiddenOnly,
        onTap: () => setState(() => _hiddenOnly = !_hiddenOnly),
      )
    else
      CategoryChip(
        label: 'Shared by me',
        isSelected: _mineOnly,
        onTap: () => setState(() => _mineOnly = !_mineOnly),
      ),
  ]);

  Widget _subjectBar() => _chipBar([
    for (final s in [_all, ...materialSubjects])
      CategoryChip(
        label: s == _all ? 'All subjects' : s,
        isSelected: _subject == s,
        onTap: () => setState(() => _subject = s),
      ),
  ]);
}

/// Colours for each kind, from the theme's tonal palettes.
({Color bg, Color fg}) materialKindColors(ColorScheme s, String kind) =>
    switch (kind) {
      MaterialKind.note => (bg: s.tertiaryContainer, fg: s.onTertiaryContainer),
      MaterialKind.slides => (bg: s.primaryContainer, fg: s.onPrimaryContainer),
      MaterialKind.document => (
        bg: s.secondaryContainer,
        fg: s.onSecondaryContainer,
      ),
      MaterialKind.video => (bg: s.errorContainer, fg: s.onErrorContainer),
      _ => (bg: s.surfaceContainerHighest, fg: s.onSurface),
    };

class MaterialCard extends StatelessWidget {
  final LearningMaterial material;
  final VoidCallback? onTap;

  const MaterialCard({super.key, required this.material, this.onTap});

  Future<void> _delete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.delete_outline),
        title: const Text('Delete this material?'),
        content: Text(
          '"${material.title}" will be removed for everyone.',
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
    if (ok != true || !context.mounted) return;
    final error = await MaterialService.delete(material);
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(error ?? 'Material deleted')));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final m = material;
    final colors = materialKindColors(scheme, m.kind);
    final mine = m.ownerId == UserScope.of(context).uid;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 8, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  ShapeBox(
                    shape: ExpressiveShapes.cookie,
                    color: colors.bg,
                    size: 44,
                    child: Icon(
                      MaterialKind.icon(m.kind),
                      size: 22,
                      color: colors.fg,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          MaterialKind.label(m.kind),
                          style: text.labelMedium!.copyWith(
                            color: scheme.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          [
                            mine ? 'You' : m.ownerName,
                            if (m.createdAt != null) timeAgo(m.createdAt!),
                          ].join(' • '),
                          style: text.bodySmall!.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (m.isHidden) ...[
                    const HiddenTag(),
                    const SizedBox(width: 4),
                  ],
                  if (mine)
                    PopupMenuButton<String>(
                      tooltip: 'More',
                      onSelected: (v) {
                        if (v == 'edit') {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => MaterialFormScreen(existing: m),
                            ),
                          );
                        } else if (v == 'delete') {
                          _delete(context);
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'edit',
                          child: ListTile(
                            leading: Icon(Icons.edit_outlined),
                            title: Text('Edit'),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: ListTile(
                            leading: Icon(Icons.delete_outline),
                            title: Text('Delete'),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ],
                    )
                  else
                    const SizedBox(width: 12),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 14),
                    Text(
                      m.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleLarge!.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (m.description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        m.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodyMedium!.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    if (m.isLink)
                      _LinkRow(url: m.url)
                    else
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(
                            AppTheme.cornerLarge,
                          ),
                        ),
                        child: Text(
                          m.body,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodyMedium,
                        ),
                      ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.secondaryContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          m.subject,
                          style: text.labelMedium!.copyWith(
                            color: scheme.onSecondaryContainer,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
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

/// The material's link with a copy button.
class _LinkRow extends StatelessWidget {
  final String url;
  const _LinkRow({required this.url});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppTheme.cornerLarge),
      ),
      child: Row(
        children: [
          Icon(Icons.link_rounded, size: 18, color: scheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              url,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.bodyMedium!.copyWith(color: scheme.primary),
            ),
          ),
          IconButton(
            tooltip: 'Copy link',
            icon: const Icon(Icons.copy_rounded, size: 18),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: url));
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text('Link copied')));
            },
          ),
        ],
      ),
    );
  }
}
