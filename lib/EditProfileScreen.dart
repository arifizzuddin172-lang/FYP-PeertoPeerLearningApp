import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:fyp1/AppTheme.dart';
import 'package:fyp1/Expressive.dart';
import 'package:fyp1/UserProfile.dart';
import 'package:fyp1/PrivateInfoService.dart';

/// Edit your own profile: name, year, about me, and the skills you
/// offer / are seeking. Student ID and email are shown but can't be changed
/// (admins verify the student ID; the email is the login).
class EditProfileScreen extends StatefulWidget {
  /// The current `users/{uid}` data, used to fill the form.
  final Map<String, dynamic> data;

  const EditProfileScreen({super.key, required this.data});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  /// Email and student ID, from the private document (only you and admins
  /// can read it). Starts with any old values still on the profile.
  late PrivateInfo _private = PrivateInfo.fromMap(widget.data);

  @override
  void initState() {
    super.initState();
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      PrivateInfoService.get(uid, legacy: widget.data).then((info) {
        if (mounted) setState(() => _private = info);
      }, onError: (_) {});
    }
  }

  static const _maxBio = 300;
  static const _maxSkills = 10;
  static const _maxSkillLength = 40;

  late final _nameController = TextEditingController(
    text: widget.data['fullName'] as String? ?? '',
  );
  late final _bioController = TextEditingController(
    text: widget.data['bio'] as String? ?? '',
  );
  final _offerController = TextEditingController();
  final _seekController = TextEditingController();

  late String _year = _pick(widget.data['yearOfStudy'], yearsOfStudy);
  late final List<String> _offered = List<String>.from(
    widget.data['skillsOffered'] ?? const <String>[],
  );
  late final List<String> _seeking = List<String>.from(
    widget.data['skillsSeeking'] ?? const <String>[],
  );

  bool _saving = false;
  String? _error;

  /// The stored value if it's one of [options], otherwise the first option.
  static String _pick(Object? value, List<String> options) =>
      value is String && options.contains(value) ? value : options.first;

  @override
  void dispose() {
    _nameController.dispose();
    _bioController.dispose();
    _offerController.dispose();
    _seekController.dispose();
    super.dispose();
  }

  void _addSkill(TextEditingController c, List<String> list) {
    final s = c.text.trim();
    if (s.isEmpty) return;
    if (list.length >= _maxSkills) {
      setState(() => _error = 'Up to $_maxSkills skills in each list.');
      return;
    }
    if (list.any((x) => x.toLowerCase() == s.toLowerCase())) {
      c.clear();
      return;
    }
    setState(() {
      list.add(s);
      c.clear();
      _error = null;
    });
  }

  static String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    final s = parts.take(2).map((p) => p[0]).join().toUpperCase();
    return s.isEmpty ? 'ME' : s;
  }

  Future<void> _save() async {
    // Skills still typed in the boxes count too.
    _addSkill(_offerController, _offered);
    _addSkill(_seekController, _seeking);

    final name = _nameController.text.trim();
    if (name.length < 3) {
      setState(() => _error = 'Your name must be at least 3 characters.');
      return;
    }
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    setState(() {
      _saving = true;
      _error = null;
    });

    final db = FirebaseFirestore.instance;
    final initials = _initials(name);
    final nameChanged = name != (widget.data['fullName'] ?? '');

    try {
      final batch = db.batch();
      batch.update(db.collection('users').doc(uid), {
        'fullName': name,
        'avatarInitials': initials,
        'yearOfStudy': _year,
        'bio': _bioController.text.trim(),
        'skillsOffered': _offered,
        'skillsSeeking': _seeking,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Your skill posts show your name, so keep them in step.
      if (nameChanged) {
        final posts = await db
            .collection('skills')
            .where('userId', isEqualTo: uid)
            .get();
        for (final p in posts.docs) {
          batch.update(p.reference, {
            'studentName': name,
            'avatarInitials': initials,
          });
        }
      }
      await batch.commit();

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Profile updated')));
      Navigator.pop(context);
    } on FirebaseException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.code == 'permission-denied'
            ? 'Permission denied. Check the latest firestore.rules are '
                  'published.'
            : e.message ?? 'Could not save your profile.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final typeColors = SkillTypeColors.of(context);
    final studentId = _private.studentId;
    final email = _private.email.isNotEmpty
        ? _private.email
        : FirebaseAuth.instance.currentUser?.email ?? '';

    return Scaffold(
      body: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          const SliverAppBar.large(title: Text('Edit profile')),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            sliver: SliverList.list(
              children: [
                _label(context, 'About you'),
                TextField(
                  controller: _nameController,
                  maxLength: 60,
                  textCapitalization: TextCapitalization.words,
                  onChanged: (_) {
                    if (_error != null) setState(() => _error = null);
                  },
                  decoration: const InputDecoration(
                    labelText: 'Full name',
                    prefixIcon: Icon(Icons.person_outline_rounded),
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _year,
                  isExpanded: true,
                  borderRadius: BorderRadius.circular(20),
                  decoration: const InputDecoration(
                    labelText: 'Year of study',
                    prefixIcon: Icon(Icons.calendar_today_outlined),
                  ),
                  items: [
                    for (final y in yearsOfStudy)
                      DropdownMenuItem(value: y, child: Text(y)),
                  ],
                  onChanged: (v) => setState(() => _year = v!),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _bioController,
                  minLines: 2,
                  maxLines: 5,
                  maxLength: _maxBio,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'About me (optional)',
                    hintText:
                        'e.g. Year 3 software engineering student. Happy to '
                        'help with Java and databases.',
                    alignLabelWithHint: true,
                  ),
                ),

                const SizedBox(height: 8),
                // Fixed details.
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(
                      AppTheme.cornerExtraLarge,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _fixed(
                        context,
                        Icons.badge_outlined,
                        'Student ID',
                        studentId.isEmpty ? '—' : studentId,
                      ),
                      const SizedBox(height: 10),
                      _fixed(
                        context,
                        Icons.alternate_email_rounded,
                        'Email',
                        email.isEmpty ? '—' : email,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'These are checked when your account is verified. '
                        'Contact an admin if they need to change.',
                        style: text.bodySmall!.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 28),
                _label(context, 'Skills I offer'),
                _SkillEditor(
                  skills: _offered,
                  controller: _offerController,
                  hint: 'e.g. Java OOP',
                  maxLength: _maxSkillLength,
                  background: typeColors.offeringContainer,
                  foreground: typeColors.onOfferingContainer,
                  onAdd: () => _addSkill(_offerController, _offered),
                  onRemove: (s) => setState(() => _offered.remove(s)),
                ),

                const SizedBox(height: 28),
                _label(context, "Skills I'm seeking"),
                _SkillEditor(
                  skills: _seeking,
                  controller: _seekController,
                  hint: 'e.g. UI design',
                  maxLength: _maxSkillLength,
                  background: typeColors.seekingContainer,
                  foreground: typeColors.onSeekingContainer,
                  onAdd: () => _addSkill(_seekController, _seeking),
                  onRemove: (s) => setState(() => _seeking.remove(s)),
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
              onPressed: _saving ? null : _save,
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
                  : const Icon(Icons.save_outlined),
              label: Text(_saving ? 'Saving...' : 'Save changes'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(BuildContext context, String label) => Padding(
    padding: const EdgeInsets.only(left: 4, bottom: 12),
    child: Text(
      label.toUpperCase(),
      style: Theme.of(context).textTheme.labelLarge!.copyWith(
        color: Theme.of(context).colorScheme.primary,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.2,
      ),
    ),
  );

  Widget _fixed(
    BuildContext context,
    IconData icon,
    String label,
    String value,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        Icon(icon, size: 20, color: scheme.onSurfaceVariant),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: text.labelMedium),
              Text(value, style: text.bodyLarge),
            ],
          ),
        ),
        Icon(Icons.lock_outline_rounded, size: 18, color: scheme.outline),
      ],
    );
  }
}

/// Chips you can remove, plus a box to add more.
class _SkillEditor extends StatelessWidget {
  final List<String> skills;
  final TextEditingController controller;
  final String hint;
  final int maxLength;
  final Color background;
  final Color foreground;
  final VoidCallback onAdd;
  final void Function(String) onRemove;

  const _SkillEditor({
    required this.skills,
    required this.controller,
    required this.hint,
    required this.maxLength,
    required this.background,
    required this.foreground,
    required this.onAdd,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (skills.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in skills)
                InputChip(
                  label: Text(s),
                  onDeleted: () => onRemove(s),
                  deleteButtonTooltipMessage: 'Remove $s',
                  backgroundColor: background,
                  labelStyle: text.labelLarge!.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w700,
                  ),
                  deleteIconColor: foreground,
                  side: BorderSide.none,
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                maxLength: maxLength,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => onAdd(),
                decoration: InputDecoration(hintText: hint, counterText: ''),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filledTonal(
              tooltip: 'Add skill',
              style: IconButton.styleFrom(minimumSize: const Size(56, 56)),
              onPressed: onAdd,
              icon: const Icon(Icons.add_rounded),
            ),
          ],
        ),
      ],
    );
  }
}
