import 'package:flutter/material.dart';
import 'package:fyp1/AppTheme.dart';
import 'package:fyp1/AvailabilityScreen.dart' show formatDay;
import 'package:fyp1/Expressive.dart';
import 'package:fyp1/GoalService.dart';
import 'package:fyp1/MaterialFormScreen.dart' show materialSubjects;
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

/// "Due in 5 days", "Due today", "3 days overdue", "Completed".
String dueLabel(BuildContext context, LearningGoal g) {
  if (g.isComplete) return 'Completed';
  final d = g.daysLeft;
  if (d == null) return 'No target date';
  if (d < 0) return '${-d} ${d == -1 ? 'day' : 'days'} overdue';
  if (d == 0) return 'Due today';
  if (d == 1) return 'Due tomorrow';
  if (d <= 30) return 'Due in $d days';
  return 'Due ${formatDay(context, g.targetDate!)}';
}

/// Progress bar with the M3 Expressive rounded, gapped style (theme sets
/// year2023: false).
class GoalProgressBar extends StatelessWidget {
  final double value;
  final bool complete;

  const GoalProgressBar({
    super.key,
    required this.value,
    this.complete = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: Motion.spatialDuration,
      curve: Motion.spatial,
      builder: (context, v, _) => LinearProgressIndicator(
        value: v.clamp(0, 1),
        minHeight: 10,
        borderRadius: BorderRadius.circular(5),
        color: complete ? scheme.tertiary : scheme.primary,
        backgroundColor: complete
            ? scheme.tertiaryContainer
            : scheme.primaryContainer,
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Goals list
// -----------------------------------------------------------------------------

class GoalsScreen extends StatefulWidget {
  const GoalsScreen({super.key});

  @override
  State<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends State<GoalsScreen> {
  Stream<List<LearningGoal>>? _goals;
  bool _showCompleted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _goals ??= GoalService.goals(UserScope.of(context).uid);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const GoalEditorScreen()),
        ),
        icon: const Icon(Icons.flag_outlined),
        label: const Text('New goal'),
      ),
      body: StreamBuilder<List<LearningGoal>>(
        stream: _goals,
        builder: (context, snapshot) {
          final all = snapshot.data ?? const <LearningGoal>[];
          final active = all.where((g) => !g.isComplete).toList();
          final done = all.where((g) => g.isComplete).toList();
          final shown = _showCompleted ? done : active;

          final Widget content;
          if (snapshot.hasError) {
            content = const SliverFillRemaining(
              hasScrollBody: false,
              child: StateMessage(
                icon: Icons.wifi_off_rounded,
                title: "Couldn't load your goals",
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
              child: Padding(
                padding: const EdgeInsets.only(bottom: 96),
                child: StateMessage(
                  icon: _showCompleted
                      ? Icons.emoji_events_outlined
                      : Icons.flag_outlined,
                  title: _showCompleted
                      ? 'No completed goals yet'
                      : all.isEmpty
                      ? 'Set your first goal'
                      : 'All goals completed!',
                  message: _showCompleted
                      ? 'Tick off every milestone of a goal to complete it.'
                      : 'Break what you want to learn into milestones and '
                            'tick them off as you go.',
                ),
              ),
            );
          } else {
            content = SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
              sliver: SliverList.separated(
                itemCount: shown.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, i) => GoalCard(goal: shown[i]),
              ),
            );
          }

          // Overall progress across unfinished goals.
          final totalMilestones = active.fold<int>(
            0,
            (s, g) => s + g.milestones.length,
          );
          final doneMilestones = active.fold<int>(0, (s, g) => s + g.doneCount);

          return CustomScrollView(
            slivers: [
              const SliverAppBar.large(title: Text('Learning goals')),
              if (all.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Row(
                      children: [
                        _StatTile(
                          value: '${active.length}',
                          label: 'In progress',
                          bg: scheme.primaryContainer,
                          fg: scheme.onPrimaryContainer,
                        ),
                        const SizedBox(width: 8),
                        _StatTile(
                          value: '${done.length}',
                          label: 'Completed',
                          bg: scheme.tertiaryContainer,
                          fg: scheme.onTertiaryContainer,
                        ),
                        const SizedBox(width: 8),
                        _StatTile(
                          value: totalMilestones == 0
                              ? '–'
                              : '${(doneMilestones * 100 / totalMilestones).round()}%',
                          label: 'Milestones done',
                          bg: scheme.secondaryContainer,
                          fg: scheme.onSecondaryContainer,
                        ),
                      ],
                    ),
                  ),
                ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: SegmentedButton<bool>(
                    segments: [
                      ButtonSegment(
                        value: false,
                        label: Text('In progress (${active.length})'),
                      ),
                      ButtonSegment(
                        value: true,
                        label: Text('Completed (${done.length})'),
                      ),
                    ],
                    selected: {_showCompleted},
                    showSelectedIcon: false,
                    onSelectionChanged: (s) =>
                        setState(() => _showCompleted = s.first),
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

class _StatTile extends StatelessWidget {
  final String value;
  final String label;
  final Color bg;
  final Color fg;

  const _StatTile({
    required this.value,
    required this.label,
    required this.bg,
    required this.fg,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppTheme.cornerExtraLarge),
        ),
        child: Column(
          children: [
            Text(value, style: text.headlineSmall!.copyWith(color: fg)),
            Text(
              label,
              textAlign: TextAlign.center,
              style: text.labelMedium!.copyWith(color: fg),
            ),
          ],
        ),
      ),
    );
  }
}

/// Goal summary card: title, progress bar, x/y milestones, due date.
class GoalCard extends StatelessWidget {
  final LearningGoal goal;
  const GoalCard({super.key, required this.goal});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final g = goal;
    final dueColor = g.isComplete
        ? scheme.tertiary
        : g.isOverdue
        ? scheme.error
        : scheme.onSurfaceVariant;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => GoalDetailScreen(goalId: g.id)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  ShapeBox(
                    shape: ExpressiveShapes.cookie,
                    color: g.isComplete
                        ? scheme.tertiaryContainer
                        : scheme.primaryContainer,
                    size: 44,
                    child: Icon(
                      g.isComplete
                          ? Icons.emoji_events_rounded
                          : Icons.flag_rounded,
                      size: 22,
                      color: g.isComplete
                          ? scheme.onTertiaryContainer
                          : scheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          g.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleMedium,
                        ),
                        Text(
                          g.subject,
                          style: text.bodySmall!.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${(g.progress * 100).round()}%',
                    style: text.titleLarge!.copyWith(
                      color: g.isComplete ? scheme.tertiary : scheme.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              GoalProgressBar(value: g.progress, complete: g.isComplete),
              const SizedBox(height: 10),
              Row(
                children: [
                  Text(
                    '${g.doneCount} of ${g.milestones.length} milestones',
                    style: text.labelLarge,
                  ),
                  const Spacer(),
                  Icon(
                    g.isOverdue
                        ? Icons.warning_amber_rounded
                        : Icons.event_outlined,
                    size: 16,
                    color: dueColor,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    dueLabel(context, g),
                    style: text.labelMedium!.copyWith(color: dueColor),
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
// Goal page: big progress ring and milestone checklist
// -----------------------------------------------------------------------------

class GoalDetailScreen extends StatefulWidget {
  final String goalId;
  const GoalDetailScreen({super.key, required this.goalId});

  @override
  State<GoalDetailScreen> createState() => _GoalDetailScreenState();
}

class _GoalDetailScreenState extends State<GoalDetailScreen> {
  Stream<LearningGoal?>? _goal;
  final Set<String> _busy = {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _goal ??= GoalService.watch(UserScope.of(context).uid, widget.goalId);
  }

  Future<void> _toggle(LearningGoal g, Milestone m) async {
    final completing = !m.done && g.doneCount == g.milestones.length - 1;
    setState(() => _busy.add(m.id));
    final error = await GoalService.toggle(g, m);
    if (!mounted) return;
    setState(() => _busy.remove(m.id));
    if (error != null) {
      _snack(context, error, error: true);
    } else if (completing) {
      _snack(context, 'Goal completed! Well done 🎉');
    }
  }

  Future<void> _delete(LearningGoal g) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.delete_outline),
        title: const Text('Delete this goal?'),
        content: Text(
          '"${g.title}" and its milestones will be removed.',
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
    final error = await GoalService.delete(g);
    if (!mounted) return;
    _snack(context, error ?? 'Goal deleted', error: error != null);
    if (error == null) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<LearningGoal?>(
      stream: _goal,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            appBar: AppBar(),
            body: const StateMessage(
              icon: Icons.wifi_off_rounded,
              title: "Couldn't load this goal",
              message: 'Check your connection and try again.',
            ),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: ExpressiveLoadingIndicator()),
          );
        }
        final g = snapshot.data;
        if (g == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const StateMessage(
              icon: Icons.delete_outline,
              title: 'Goal deleted',
              message: 'This goal no longer exists.',
            ),
          );
        }
        return _content(context, g);
      },
    );
  }

  Widget _content(BuildContext context, LearningGoal g) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final bg = g.isComplete
        ? scheme.tertiaryContainer
        : scheme.primaryContainer;
    final fg = g.isComplete
        ? scheme.onTertiaryContainer
        : scheme.onPrimaryContainer;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Goal'),
        actions: [
          IconButton(
            tooltip: 'Edit goal',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => GoalEditorScreen(existing: g)),
            ),
          ),
          IconButton(
            tooltip: 'Delete goal',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _delete(g),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(
                AppTheme.cornerExtraLargeIncreased,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        g.subject,
                        style: text.labelLarge!.copyWith(color: fg),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        g.title,
                        style: text.headlineSmall!.copyWith(
                          color: fg,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        dueLabel(context, g) +
                            (g.targetDate == null || g.isComplete
                                ? ''
                                : ' • ${formatDay(context, g.targetDate!)}'),
                        style: text.bodyMedium!.copyWith(
                          color: g.isOverdue ? scheme.error : fg,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                // Big progress ring.
                SizedBox.square(
                  dimension: 96,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: g.progress),
                        duration: Motion.spatialDuration,
                        curve: Motion.spatial,
                        builder: (context, v, _) => SizedBox.expand(
                          child: CircularProgressIndicator(
                            value: v.clamp(0, 1),
                            strokeWidth: 10,
                            strokeCap: StrokeCap.round,
                            color: g.isComplete
                                ? scheme.tertiary
                                : scheme.primary,
                            backgroundColor: scheme.surface.withAlpha(140),
                          ),
                        ),
                      ),
                      g.isComplete
                          ? Icon(
                              Icons.emoji_events_rounded,
                              size: 40,
                              color: scheme.tertiary,
                            )
                          : Text(
                              '${(g.progress * 100).round()}%',
                              style: text.titleLarge!.copyWith(
                                color: fg,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          if (g.description.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text(
              g.description,
              style: text.bodyLarge!.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.5,
              ),
            ),
          ],

          const SizedBox(height: 24),
          SectionHeader(
            title: 'Milestones (${g.doneCount}/${g.milestones.length})',
            icon: Icons.checklist_rounded,
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < g.milestones.length; i++)
            _MilestoneTile(
              milestone: g.milestones[i],
              index: i,
              count: g.milestones.length,
              busy: _busy.contains(g.milestones[i].id),
              onToggle: () => _toggle(g, g.milestones[i]),
            ),
          const SizedBox(height: 12),
          Text(
            'Tap a milestone to tick it off.',
            textAlign: TextAlign.center,
            style: text.bodySmall!.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

/// Checklist row in a segmented list. Done rows fill with colour.
class _MilestoneTile extends StatelessWidget {
  final Milestone milestone;
  final int index;
  final int count;
  final bool busy;
  final VoidCallback onToggle;

  const _MilestoneTile({
    required this.milestone,
    required this.index,
    required this.count,
    required this.busy,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final m = milestone;
    const big = Radius.circular(24);
    const small = Radius.circular(6);
    final radius = BorderRadius.vertical(
      top: index == 0 ? big : small,
      bottom: index == count - 1 ? big : small,
    );

    return Padding(
      padding: EdgeInsets.only(bottom: index == count - 1 ? 0 : 2),
      child: AnimatedContainer(
        duration: Motion.effectsFastDuration,
        decoration: BoxDecoration(
          color: m.done ? scheme.secondaryContainer : scheme.surfaceContainer,
          borderRadius: radius,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            onTap: busy ? null : onToggle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  SizedBox.square(
                    dimension: 48,
                    child: busy
                        ? const Padding(
                            padding: EdgeInsets.all(12),
                            child: CircularProgressIndicator(strokeWidth: 3),
                          )
                        : Checkbox(value: m.done, onChanged: (_) => onToggle()),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m.title,
                          style: text.bodyLarge!.copyWith(
                            decoration: m.done
                                ? TextDecoration.lineThrough
                                : null,
                            color: m.done
                                ? scheme.onSecondaryContainer
                                : scheme.onSurface,
                          ),
                        ),
                        if (m.done && m.doneAt != null)
                          Text(
                            'Done ${formatDay(context, m.doneAt!)}',
                            style: text.labelSmall!.copyWith(
                              color: scheme.onSecondaryContainer,
                            ),
                          ),
                      ],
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

// -----------------------------------------------------------------------------
// Create / edit goal
// -----------------------------------------------------------------------------

class GoalEditorScreen extends StatefulWidget {
  final LearningGoal? existing;
  const GoalEditorScreen({super.key, this.existing});

  @override
  State<GoalEditorScreen> createState() => _GoalEditorScreenState();
}

class _GoalEditorScreenState extends State<GoalEditorScreen> {
  late final _titleController = TextEditingController(
    text: widget.existing?.title,
  );
  late final _descController = TextEditingController(
    text: widget.existing?.description,
  );
  final _milestoneController = TextEditingController();

  late String _subject = widget.existing?.subject ?? materialSubjects.first;
  late DateTime? _target = widget.existing?.targetDate;
  late final List<Milestone> _milestones = List.of(
    widget.existing?.milestones ?? const [],
  );
  bool _saving = false;
  String? _error;

  bool get _editing => widget.existing != null;

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _milestoneController.dispose();
    super.dispose();
  }

  void _addMilestone() {
    final t = _milestoneController.text.trim();
    if (t.isEmpty) return;
    if (_milestones.length >= GoalService.maxMilestones) {
      setState(
        () =>
            _error = 'Up to ${GoalService.maxMilestones} milestones per goal.',
      );
      return;
    }
    setState(() {
      _milestones.add(Milestone(id: GoalService.newMilestoneId(), title: t));
      _milestoneController.clear();
      _error = null;
    });
  }

  Future<void> _pickDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _target ?? today.add(const Duration(days: 14)),
      firstDate: _target != null && _target!.isBefore(today) ? _target! : today,
      lastDate: today.add(const Duration(days: 730)),
    );
    if (picked != null) setState(() => _target = picked);
  }

  Future<void> _save() async {
    // A milestone still typed in the box counts too.
    if (_milestoneController.text.trim().isNotEmpty) _addMilestone();
    setState(() {
      _saving = true;
      _error = null;
    });
    final error = await GoalService.save(
      existing: widget.existing,
      title: _titleController.text,
      description: _descController.text,
      subject: _subject,
      targetDate: _target,
      milestones: _milestones,
    );
    if (!mounted) return;
    if (error == null) {
      _snack(context, _editing ? 'Goal updated' : 'Goal created');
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

    return Scaffold(
      body: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverAppBar.large(title: Text(_editing ? 'Edit goal' : 'New goal')),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            sliver: SliverList.list(
              children: [
                TextField(
                  controller: _titleController,
                  maxLength: GoalService.maxTitle,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (_) {
                    if (_error != null) setState(() => _error = null);
                  },
                  decoration: const InputDecoration(
                    labelText: 'What do you want to achieve?',
                    hintText: 'e.g. Pass the Java OOP final with an A',
                    prefixIcon: Icon(Icons.flag_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _descController,
                  minLines: 2,
                  maxLines: 4,
                  maxLength: GoalService.maxDescription,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Notes (optional)',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 12),

                // Target date.
                Material(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(
                    AppTheme.cornerLargeIncreased,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: _pickDate,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 8, 8),
                      child: Row(
                        children: [
                          Icon(Icons.event_outlined, color: scheme.primary),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              _target == null
                                  ? 'Target date (optional)'
                                  : 'Target: ${formatDay(context, _target!)}',
                              style: text.bodyLarge,
                            ),
                          ),
                          if (_target != null)
                            IconButton(
                              tooltip: 'Remove date',
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () => setState(() => _target = null),
                            )
                          else
                            const SizedBox(height: 48),
                        ],
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 24),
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
                Text(
                  'Milestones (${_milestones.length})',
                  style: text.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'Small steps you can tick off, e.g. "Finish chapter 3 '
                  'exercises".',
                  style: text.bodyMedium!.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                for (var i = 0; i < _milestones.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainer,
                        borderRadius: BorderRadius.circular(
                          AppTheme.cornerLarge,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _milestones[i].done
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked,
                            size: 20,
                            color: scheme.primary,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              _milestones[i].title,
                              style: text.bodyLarge,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Remove milestone',
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () =>
                                setState(() => _milestones.removeAt(i)),
                          ),
                        ],
                      ),
                    ),
                  ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _milestoneController,
                        maxLength: GoalService.maxMilestoneTitle,
                        textCapitalization: TextCapitalization.sentences,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _addMilestone(),
                        decoration: const InputDecoration(
                          hintText: 'Add a milestone',
                          counterText: '',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      tooltip: 'Add milestone',
                      style: IconButton.styleFrom(
                        minimumSize: const Size(56, 56),
                      ),
                      onPressed: _addMilestone,
                      icon: const Icon(Icons.add_rounded),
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
                  : const Icon(Icons.check_rounded),
              label: Text(
                _saving
                    ? 'Saving...'
                    : _editing
                    ? 'Save changes'
                    : 'Create goal',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
