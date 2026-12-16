import 'package:flutter/material.dart';
import 'package:fyp1/AppTheme.dart';
import 'package:fyp1/Expressive.dart';
import 'package:fyp1/SkillService.dart';
import 'package:fyp1/UserProfile.dart';

class SkillCategory {
  final String name;
  final IconData icon;
  final Color color;

  const SkillCategory({
    required this.name,
    required this.icon,
    required this.color,
  });
}

const List<SkillCategory> skillCategories = [
  SkillCategory(name: 'Graphic Design', icon: Icons.brush, color: Colors.pink),
  SkillCategory(name: 'Java', icon: Icons.code, color: Colors.orange),
  SkillCategory(name: 'Cybersecurity', icon: Icons.security, color: Colors.red),
  SkillCategory(name: 'Networking', icon: Icons.wifi, color: Colors.blue),
  SkillCategory(name: 'C++', icon: Icons.memory, color: Colors.indigo),
  SkillCategory(name: 'Python', icon: Icons.code, color: Colors.green),
  SkillCategory(name: 'C#', icon: Icons.developer_mode, color: Colors.purple),
  SkillCategory(name: 'Animation', icon: Icons.movie, color: Colors.teal),
  SkillCategory(
    name: 'Programming',
    icon: Icons.terminal,
    color: Colors.blueGrey,
  ),
];

class PostSkillScreen extends StatefulWidget {
  const PostSkillScreen({super.key});

  @override
  State<PostSkillScreen> createState() => _PostSkillScreenState();
}

class _PostSkillScreenState extends State<PostSkillScreen> {
  final _titleController = TextEditingController();
  final _descController = TextEditingController();

  late SkillCategory _selectedCategory;
  String _selectedType = 'offering';
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _selectedCategory = skillCategories.first;
  }

  void _submit() async {
    final scheme = Theme.of(context).colorScheme;

    if (_titleController.text.trim().isEmpty ||
        _descController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Please fill in all fields',
            style: TextStyle(color: scheme.onErrorContainer),
          ),
          backgroundColor: scheme.errorContainer,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      await SkillService.postSkill(
        title: _titleController.text.trim(),
        description: _descController.text.trim(),
        category: _selectedCategory.name,
        type: _selectedType,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Could not post skill: $e',
            style: TextStyle(color: scheme.onErrorContainer),
          ),
          backgroundColor: scheme.errorContainer,
        ),
      );
      return;
    }

    if (!mounted) return;
    setState(() => _isLoading = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Posted: ${_titleController.text} (${_selectedCategory.name})',
        ),
      ),
    );

    _titleController.clear();
    _descController.clear();

    // Opened from the Explore button: go back to Explore after posting.
    if (Navigator.of(context).canPop()) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final typeColors = SkillTypeColors.of(context);
    final isOffering = _selectedType == 'offering';

    // Admins only view skills.
    if (UserScope.of(context).isAdmin) {
      return const Scaffold(
        body: CustomScrollView(
          slivers: [
            SliverAppBar.large(
              title: Text('Post a skill'),
              expandedHeight: 152,
            ),
            SliverFillRemaining(
              hasScrollBody: false,
              child: StateMessage(
                icon: Icons.admin_panel_settings_outlined,
                title: 'Admins can only view skills',
                message:
                    'Skill posts are for students. As an admin you can browse '
                    'and moderate them.',
              ),
            ),
          ],
        ),
      );
    }

    // Pending accounts can browse but not post until an admin verifies them.
    if (!UserScope.of(context).canContribute) {
      return const Scaffold(
        body: CustomScrollView(
          slivers: [
            SliverAppBar.large(
              title: Text('Post a skill'),
              expandedHeight: 152,
            ),
            SliverFillRemaining(
              hasScrollBody: false,
              child: StateMessage(
                icon: Icons.hourglass_top_rounded,
                title: 'Waiting for verification',
                message:
                    'An admin will check your student details soon. Once your '
                    "account is verified you'll be able to post skills here.",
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
          SliverAppBar.large(
            title: const Text('Post a skill'),
            expandedHeight: 152,
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            sliver: SliverList.list(
              children: [
                // Hero card that changes colour with Offering / Seeking
                AnimatedContainer(
                  duration: Motion.spatialDuration,
                  curve: Motion.spatial,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: isOffering
                        ? typeColors.offeringContainer
                        : typeColors.seekingContainer,
                    borderRadius: BorderRadius.circular(
                      AppTheme.cornerExtraLargeIncreased,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'I am...',
                        style: text.titleMedium!.copyWith(
                          color: isOffering
                              ? typeColors.onOfferingContainer
                              : typeColors.onSeekingContainer,
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<String>(
                          segments: const [
                            ButtonSegment(
                              value: 'offering',
                              label: Text('Offering'),
                              icon: Icon(Icons.auto_awesome),
                            ),
                            ButtonSegment(
                              value: 'seeking',
                              label: Text('Seeking'),
                              icon: Icon(Icons.search),
                            ),
                          ],
                          selected: {_selectedType},
                          showSelectedIcon: false,
                          onSelectionChanged: (s) =>
                              setState(() => _selectedType = s.first),
                          style: ButtonStyle(
                            minimumSize: const WidgetStatePropertyAll(
                              Size(0, 52),
                            ),
                            backgroundColor: WidgetStateProperty.resolveWith(
                              (states) => states.contains(WidgetState.selected)
                                  ? (isOffering
                                        ? typeColors.offering
                                        : typeColors.seeking)
                                  : scheme.surface,
                            ),
                            foregroundColor: WidgetStateProperty.resolveWith(
                              (states) => states.contains(WidgetState.selected)
                                  ? scheme.surface
                                  : scheme.onSurface,
                            ),
                            side: const WidgetStatePropertyAll(BorderSide.none),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        isOffering
                            ? 'Share something you know and help other students.'
                            : 'Ask for help with something you want to learn.',
                        style: text.bodyMedium!.copyWith(
                          color: isOffering
                              ? typeColors.onOfferingContainer
                              : typeColors.onSeekingContainer,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 28),

                TextField(
                  controller: _titleController,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Skill title',
                    hintText: 'e.g. Python for beginners',
                    prefixIcon: Icon(Icons.title_rounded),
                  ),
                ),

                const SizedBox(height: 28),

                Text('Category', style: text.titleMedium),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: skillCategories.map((c) {
                    final selected = c == _selectedCategory;
                    return ChoiceChip(
                      label: Text(c.name),
                      selected: selected,
                      showCheckmark: false,
                      avatar: Icon(
                        c.icon,
                        size: 18,
                        color: selected ? scheme.onPrimary : c.color,
                      ),
                      selectedColor: scheme.primary,
                      labelStyle: text.labelLarge!.copyWith(
                        color: selected ? scheme.onPrimary : scheme.onSurface,
                        fontWeight: selected
                            ? FontWeight.w800
                            : FontWeight.w600,
                      ),
                      side: selected
                          ? BorderSide.none
                          : BorderSide(color: scheme.outlineVariant),
                      // Selected chip morphs into a pill.
                      shape: selected
                          ? const StadiumBorder()
                          : RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                AppTheme.cornerMedium,
                              ),
                            ),
                      onSelected: (_) => setState(() => _selectedCategory = c),
                    );
                  }).toList(),
                ),

                const SizedBox(height: 28),

                TextField(
                  controller: _descController,
                  minLines: 4,
                  maxLines: 8,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    hintText: 'What will you cover? Who is it for?',
                    alignLabelWithHint: true,
                  ),
                ),

                const SizedBox(height: 32),

                FilledButton.icon(
                  onPressed: _isLoading ? null : _submit,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(60),
                  ),
                  icon: _isLoading
                      ? SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 3,
                            color: scheme.onSurface,
                          ),
                        )
                      : const Icon(Icons.send_rounded),
                  label: Text(_isLoading ? 'Posting...' : 'Post skill'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
