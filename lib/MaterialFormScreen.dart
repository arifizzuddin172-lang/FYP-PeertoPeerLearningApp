import 'package:flutter/material.dart';
import 'package:fyp1/AppTheme.dart';
import 'package:fyp1/Expressive.dart';
import 'package:fyp1/MaterialService.dart';
import 'package:fyp1/SkillCategory.dart' show skillCategories;
import 'package:fyp1/UserProfile.dart';

/// Subjects for materials: the skill categories, plus "Other".
final List<String> materialSubjects = [
  ...skillCategories.map((c) => c.name),
  'Other',
];

/// Share a new learning material, or edit one of your own ([existing]).
class MaterialFormScreen extends StatefulWidget {
  final LearningMaterial? existing;

  const MaterialFormScreen({super.key, this.existing});

  @override
  State<MaterialFormScreen> createState() => _MaterialFormScreenState();
}

class _MaterialFormScreenState extends State<MaterialFormScreen> {
  late final _titleController = TextEditingController(
    text: widget.existing?.title,
  );
  late final _descController = TextEditingController(
    text: widget.existing?.description,
  );
  late final _urlController = TextEditingController(text: widget.existing?.url);
  late final _bodyController = TextEditingController(
    text: widget.existing?.body,
  );

  late String _kind = widget.existing?.kind ?? MaterialKind.slides;
  late String _subject = widget.existing?.subject ?? materialSubjects.first;
  bool _saving = false;
  String? _error;

  bool get _editing => widget.existing != null;

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _urlController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  void _clearError() {
    if (_error != null) setState(() => _error = null);
  }

  Future<void> _save() async {
    final me = UserScope.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });
    final error = await MaterialService.save(
      existing: widget.existing,
      ownerName: me.fullName.isEmpty ? 'A student' : me.fullName,
      title: _titleController.text,
      description: _descController.text,
      kind: _kind,
      subject: _subject,
      url: _urlController.text,
      body: _bodyController.text,
    );
    if (!mounted) return;
    if (error == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_editing ? 'Changes saved' : 'Material shared')),
      );
      Navigator.pop(context, true);
    } else {
      setState(() {
        _saving = false;
        _error = error;
      });
    }
  }

  String _urlHint() => switch (_kind) {
    MaterialKind.slides => 'Google Slides, Canva or PowerPoint Online link',
    MaterialKind.document => 'Google Drive, Docs or OneDrive link',
    MaterialKind.video => 'YouTube or Google Drive video link',
    _ => 'Any website or online resource',
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final me = UserScope.of(context);
    final title = _editing ? 'Edit material' : 'Share material';

    if (me.isAdmin) {
      return Scaffold(
        body: CustomScrollView(
          slivers: [
            SliverAppBar.large(title: Text(title)),
            const SliverFillRemaining(
              hasScrollBody: false,
              child: StateMessage(
                icon: Icons.admin_panel_settings_outlined,
                title: 'Admins can only manage materials',
                message:
                    'You can view every material, and hide or remove '
                    'inappropriate ones, but not share your own.',
              ),
            ),
          ],
        ),
      );
    }

    if (!me.canContribute) {
      return Scaffold(
        body: CustomScrollView(
          slivers: [
            SliverAppBar.large(title: Text(title)),
            const SliverFillRemaining(
              hasScrollBody: false,
              child: StateMessage(
                icon: Icons.hourglass_top_rounded,
                title: 'Waiting for verification',
                message:
                    'Once an admin verifies your account you can share notes, '
                    'slides and links with other students.',
              ),
            ),
          ],
        ),
      );
    }

    final isLink = MaterialKind.isLink(_kind);

    return Scaffold(
      body: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverAppBar.large(title: Text(title)),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            sliver: SliverList.list(
              children: [
                Text('What are you sharing?', style: text.titleMedium),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final k in MaterialKind.all)
                      _KindChip(
                        kind: k,
                        selected: _kind == k,
                        onTap: () => setState(() {
                          _kind = k;
                          _error = null;
                        }),
                      ),
                  ],
                ),

                const SizedBox(height: 24),
                TextField(
                  controller: _titleController,
                  maxLength: MaterialService.maxTitle,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => _clearError(),
                  decoration: const InputDecoration(
                    labelText: 'Title',
                    hintText: 'e.g. Python loops cheat sheet',
                    prefixIcon: Icon(Icons.title_rounded),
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

                const SizedBox(height: 24),
                // The link or the notes, depending on the kind.
                AnimatedSwitcher(
                  duration: Motion.effectsFastDuration,
                  child: isLink
                      ? Column(
                          key: const ValueKey('link'),
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextField(
                              controller: _urlController,
                              keyboardType: TextInputType.url,
                              autocorrect: false,
                              onChanged: (_) => _clearError(),
                              decoration: InputDecoration(
                                labelText: 'Link',
                                hintText: 'https://',
                                helperText: _urlHint(),
                                prefixIcon: const Icon(Icons.link_rounded),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: scheme.secondaryContainer,
                                borderRadius: BorderRadius.circular(
                                  AppTheme.cornerLarge,
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.info_outline_rounded,
                                    size: 20,
                                    color: scheme.onSecondaryContainer,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Upload your file to Google Drive (or '
                                      'similar) and set sharing to "Anyone '
                                      'with the link", then paste the link '
                                      'here.',
                                      style: text.bodySmall!.copyWith(
                                        color: scheme.onSecondaryContainer,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        )
                      : TextField(
                          key: const ValueKey('note'),
                          controller: _bodyController,
                          minLines: 8,
                          maxLines: 20,
                          maxLength: MaterialService.maxBody,
                          textCapitalization: TextCapitalization.sentences,
                          onChanged: (_) => _clearError(),
                          decoration: const InputDecoration(
                            labelText: 'Your notes',
                            hintText:
                                'Write the key points, steps or examples...',
                            alignLabelWithHint: true,
                          ),
                        ),
                ),

                const SizedBox(height: 16),
                TextField(
                  controller: _descController,
                  minLines: 2,
                  maxLines: 4,
                  maxLength: MaterialService.maxDescription,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Short description (optional)',
                    hintText: 'Who is it for? What does it cover?',
                    alignLabelWithHint: true,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      // The error sits just above the button, so it is always on screen
      // (in the scrolling form it could be hidden below the fold).
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AnimatedSize(
              duration: Motion.spatialFastDuration,
              curve: Motion.spatialFast,
              child: _error == null
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: scheme.errorContainer,
                          borderRadius: BorderRadius.circular(
                            AppTheme.cornerLarge,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.error_outline_rounded,
                              size: 20,
                              color: scheme.onErrorContainer,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _error!,
                                style: text.bodyMedium!.copyWith(
                                  color: scheme.onErrorContainer,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
            ),
            _shareButton(scheme),
          ],
        ),
      ),
    );
  }

  Widget _shareButton(ColorScheme scheme) {
    return FilledButton.icon(
      onPressed: _saving ? null : _save,
      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(60)),
      icon: _saving
          ? SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                color: scheme.onSurface,
              ),
            )
          : Icon(_editing ? Icons.save_outlined : Icons.upload_rounded),
      label: Text(
        _saving
            ? 'Saving...'
            : _editing
            ? 'Save changes'
            : 'Share',
      ),
    );
  }
}

/// Kind picker chip: icon + label, morphs to a filled pill when selected.
class _KindChip extends StatelessWidget {
  final String kind;
  final bool selected;
  final VoidCallback onTap;

  const _KindChip({
    required this.kind,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final radius = BorderRadius.circular(selected ? 28 : AppTheme.cornerLarge);
    final fg = selected ? scheme.onPrimary : scheme.onSurface;

    return Semantics(
      button: true,
      selected: selected,
      child: AnimatedContainer(
        duration: Motion.spatialFastDuration,
        curve: Motion.spatialFast,
        decoration: BoxDecoration(
          color: selected ? scheme.primary : scheme.surfaceContainerHigh,
          borderRadius: radius,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(MaterialKind.icon(kind), size: 20, color: fg),
                  const SizedBox(width: 8),
                  Text(
                    MaterialKind.label(kind),
                    style: text.labelLarge!.copyWith(
                      color: fg,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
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
