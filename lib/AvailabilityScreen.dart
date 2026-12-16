import 'package:flutter/material.dart';
import 'package:fyp1/AppTheme.dart';
import 'package:fyp1/AvailabilityService.dart';
import 'package:fyp1/Expressive.dart';
import 'package:fyp1/UserProfile.dart';

/// "Mon, 18 Nov" style date, using the app's localisation (no extra package).
String formatDay(BuildContext context, DateTime d) =>
    MaterialLocalizations.of(context).formatMediumDate(d);

/// "2:30 PM" style time.
String formatTime(BuildContext context, DateTime d) => MaterialLocalizations.of(
  context,
).formatTimeOfDay(TimeOfDay.fromDateTime(d));

String formatDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes % 60;
  if (h == 0) return '$m min';
  if (m == 0) return h == 1 ? '1 hour' : '$h hours';
  return '$h h $m min';
}

/// Mentor's availability: add, view and delete time slots.
class AvailabilityScreen extends StatefulWidget {
  const AvailabilityScreen({super.key});

  @override
  State<AvailabilityScreen> createState() => _AvailabilityScreenState();
}

class _AvailabilityScreenState extends State<AvailabilityScreen> {
  Stream<List<AvailabilitySlot>>? _stream;
  List<AvailabilitySlot> _slots = const [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _stream ??= AvailabilityService.upcomingFor(UserScope.of(context).uid);
  }

  void _showMessage(String message, {bool error = false}) {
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

  Future<void> _add() async {
    final added = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _AddSlotSheet(existing: _slots),
    );
    if (added == null || !mounted) return;
    _showMessage(added == 1 ? 'Slot added' : '$added slots added');
  }

  Future<void> _delete(AvailabilitySlot slot) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.event_busy_outlined),
        title: const Text('Delete this slot?'),
        content: Text(
          '${formatDay(context, slot.start)}, '
          '${formatTime(context, slot.start)} – ${formatTime(context, slot.end)}'
          '\n\nMentees will no longer be able to request it.',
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
    final error = await AvailabilityService.delete(slot);
    if (!mounted) return;
    _showMessage(error ?? 'Slot deleted', error: error != null);
  }

  @override
  Widget build(BuildContext context) {
    final me = UserScope.of(context);

    if (!me.canContribute) {
      return const Scaffold(
        body: CustomScrollView(
          slivers: [
            SliverAppBar.large(title: Text('My availability')),
            SliverFillRemaining(
              hasScrollBody: false,
              child: StateMessage(
                icon: Icons.hourglass_top_rounded,
                title: 'Waiting for verification',
                message:
                    'Once an admin verifies your account you can set the times '
                    "you're free to mentor.",
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add slot'),
      ),
      body: StreamBuilder<List<AvailabilitySlot>>(
        stream: _stream,
        builder: (context, snapshot) {
          if (snapshot.hasData) _slots = snapshot.data!;

          final Widget content;
          if (snapshot.hasError) {
            content = const SliverFillRemaining(
              hasScrollBody: false,
              child: StateMessage(
                icon: Icons.wifi_off_rounded,
                title: "Couldn't load your availability",
                message:
                    'Check your connection, and that the latest firestore.rules '
                    'are published.',
              ),
            );
          } else if (!snapshot.hasData) {
            content = const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: ExpressiveLoadingIndicator()),
            );
          } else if (_slots.isEmpty) {
            content = const SliverFillRemaining(
              hasScrollBody: false,
              child: StateMessage(
                icon: Icons.event_available_outlined,
                title: 'No times set yet',
                message:
                    'Add the times you are free to mentor. Mentees can then '
                    'request a session in one of your slots.',
              ),
            );
          } else {
            content = SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
              sliver: SliverList.list(children: _buildDays(context)),
            );
          }

          final open = _slots.where((s) => s.isOpen).length;
          final booked = _slots.length - open;

          return CustomScrollView(
            slivers: [
              const SliverAppBar.large(title: Text('My availability')),
              if (_slots.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Row(
                      children: [
                        _CountTile(
                          value: open,
                          label: open == 1 ? 'Open slot' : 'Open slots',
                          tone: _Tone.primary,
                        ),
                        const SizedBox(width: 8),
                        _CountTile(
                          value: booked,
                          label: 'Booked',
                          tone: _Tone.tertiary,
                        ),
                      ],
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

  /// Slots grouped under a heading per day, as segmented lists.
  List<Widget> _buildDays(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final byDay = <DateTime, List<AvailabilitySlot>>{};
    for (final s in _slots) {
      final day = DateUtils.dateOnly(s.start);
      byDay.putIfAbsent(day, () => []).add(s);
    }

    final today = DateUtils.dateOnly(DateTime.now());
    final widgets = <Widget>[];
    byDay.forEach((day, slots) {
      final diff = day.difference(today).inDays;
      final label = diff == 0
          ? 'Today'
          : diff == 1
          ? 'Tomorrow'
          : formatDay(context, day);
      widgets.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
          child: Text(label, style: text.titleMedium),
        ),
      );
      for (var i = 0; i < slots.length; i++) {
        widgets.add(
          _SlotTile(
            slot: slots[i],
            index: i,
            count: slots.length,
            onDelete: () => _delete(slots[i]),
          ),
        );
      }
    });
    return widgets;
  }
}

enum _Tone { primary, tertiary }

class _CountTile extends StatelessWidget {
  final int value;
  final String label;
  final _Tone tone;

  const _CountTile({
    required this.value,
    required this.label,
    required this.tone,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final bg = tone == _Tone.primary
        ? scheme.primaryContainer
        : scheme.tertiaryContainer;
    final fg = tone == _Tone.primary
        ? scheme.onPrimaryContainer
        : scheme.onTertiaryContainer;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppTheme.cornerExtraLarge),
        ),
        child: Row(
          children: [
            Text('$value', style: text.headlineMedium!.copyWith(color: fg)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(label, style: text.labelLarge!.copyWith(color: fg)),
            ),
          ],
        ),
      ),
    );
  }
}

class _SlotTile extends StatelessWidget {
  final AvailabilitySlot slot;
  final int index;
  final int count;
  final VoidCallback onDelete;

  const _SlotTile({
    required this.slot,
    required this.index,
    required this.count,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    const big = Radius.circular(24);
    const small = Radius.circular(6);
    final online = slot.mode == SessionMode.online;

    return Padding(
      padding: EdgeInsets.only(bottom: index == count - 1 ? 0 : 2),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        decoration: BoxDecoration(
          color: scheme.surfaceContainer,
          borderRadius: BorderRadius.vertical(
            top: index == 0 ? big : small,
            bottom: index == count - 1 ? big : small,
          ),
        ),
        child: Row(
          children: [
            ShapeBox(
              shape: ExpressiveShapes.cookie,
              color: slot.isBooked
                  ? scheme.tertiaryContainer
                  : scheme.primaryContainer,
              size: 44,
              child: Icon(
                online ? Icons.videocam_outlined : Icons.place_outlined,
                size: 22,
                color: slot.isBooked
                    ? scheme.onTertiaryContainer
                    : scheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${formatTime(context, slot.start)} – '
                    '${formatTime(context, slot.end)}',
                    style: text.titleSmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      SessionMode.label(slot.mode),
                      formatDuration(slot.duration),
                      if (slot.location.isNotEmpty) slot.location,
                    ].join(' • '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodyMedium!.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (slot.isBooked)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Chip(
                  label: const Text('Booked'),
                  visualDensity: VisualDensity.compact,
                  backgroundColor: scheme.tertiaryContainer,
                  labelStyle: text.labelMedium!.copyWith(
                    color: scheme.onTertiaryContainer,
                  ),
                  side: BorderSide.none,
                ),
              )
            else
              IconButton(
                tooltip: 'Delete slot',
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline),
              ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Add slot sheet
// -----------------------------------------------------------------------------

class _AddSlotSheet extends StatefulWidget {
  final List<AvailabilitySlot> existing;
  const _AddSlotSheet({required this.existing});

  @override
  State<_AddSlotSheet> createState() => _AddSlotSheetState();
}

class _AddSlotSheetState extends State<_AddSlotSheet> {
  static const _durations = [
    Duration(minutes: 30),
    Duration(hours: 1),
    Duration(minutes: 90),
    Duration(hours: 2),
  ];

  /// Number of weeks the slot is repeated (1 = just once).
  static const _repeats = [1, 2, 4, 8];

  final _locationController = TextEditingController();

  late DateTime _date = DateUtils.dateOnly(
    DateTime.now().add(const Duration(days: 1)),
  );
  TimeOfDay _time = const TimeOfDay(hour: 14, minute: 0);
  Duration _duration = const Duration(hours: 1);
  String _mode = SessionMode.online;
  int _weeks = 1;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _locationController.dispose();
    super.dispose();
  }

  DateTime get _start =>
      DateTime(_date.year, _date.month, _date.day, _time.hour, _time.minute);

  List<DateTime> get _starts => [
    for (var w = 0; w < _weeks; w++) _start.add(Duration(days: 7 * w)),
  ];

  Future<void> _pickDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.isBefore(today) ? today : _date,
      firstDate: today,
      lastDate: today.add(
        const Duration(days: AvailabilityService.maxDaysAhead),
      ),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _time);
    if (picked != null) setState(() => _time = picked);
  }

  Future<void> _save() async {
    final location = _locationController.text.trim();
    if (_mode == SessionMode.inPerson && location.isEmpty) {
      setState(() => _error = 'Enter where you will meet.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    final starts = _starts;
    final error = await AvailabilityService.addSlots(
      starts: starts,
      duration: _duration,
      mode: _mode,
      location: location,
      existing: widget.existing,
    );

    if (!mounted) return;
    if (error == null) {
      Navigator.pop(context, starts.length);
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
    final end = _start.add(_duration);

    Widget pickerTile({
      required IconData icon,
      required String label,
      required String value,
      required VoidCallback onTap,
    }) {
      return Expanded(
        child: Material(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(AppTheme.cornerLargeIncreased),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(icon, size: 18, color: scheme.primary),
                      const SizedBox(width: 6),
                      Text(label, style: text.labelMedium),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(value, style: text.titleMedium),
                ],
              ),
            ),
          ),
        ),
      );
    }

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
              Text('Add availability', style: text.headlineSmall),
              const SizedBox(height: 20),

              Row(
                children: [
                  pickerTile(
                    icon: Icons.calendar_today_outlined,
                    label: 'Date',
                    value: formatDay(context, _date),
                    onTap: _pickDate,
                  ),
                  const SizedBox(width: 8),
                  pickerTile(
                    icon: Icons.schedule_rounded,
                    label: 'Start',
                    value: _time.format(context),
                    onTap: _pickTime,
                  ),
                ],
              ),

              const SizedBox(height: 20),
              Text('Length', style: text.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final d in _durations)
                    ChoiceChip(
                      label: Text(formatDuration(d)),
                      selected: _duration == d,
                      onSelected: (_) => setState(() => _duration = d),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Ends at ${formatTime(context, end)}',
                style: text.bodyMedium!.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),

              const SizedBox(height: 20),
              Text('Where', style: text.titleSmall),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: SessionMode.online,
                    label: Text('Online'),
                    icon: Icon(Icons.videocam_outlined),
                  ),
                  ButtonSegment(
                    value: SessionMode.inPerson,
                    label: Text('In person'),
                    icon: Icon(Icons.place_outlined),
                  ),
                ],
                selected: {_mode},
                showSelectedIcon: false,
                onSelectionChanged: (s) => setState(() {
                  _mode = s.first;
                  _error = null;
                }),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _locationController,
                // Clear an old error as soon as the user fixes the field.
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: _mode == SessionMode.online
                      ? 'Meeting link (optional)'
                      : 'Meeting place',
                  hintText: _mode == SessionMode.online
                      ? 'e.g. Google Meet or Teams link'
                      : 'e.g. MIIT library, level 2',
                  prefixIcon: Icon(
                    _mode == SessionMode.online
                        ? Icons.link_rounded
                        : Icons.place_outlined,
                  ),
                ),
              ),

              const SizedBox(height: 20),
              Text('Repeat weekly', style: text.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final w in _repeats)
                    ChoiceChip(
                      label: Text(w == 1 ? 'Just once' : '$w weeks'),
                      selected: _weeks == w,
                      onSelected: (_) => setState(() => _weeks = w),
                    ),
                ],
              ),

              if (_error != null) ...[
                const SizedBox(height: 16),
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

              const SizedBox(height: 24),
              FilledButton(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                ),
                child: _saving
                    ? SizedBox.square(
                        dimension: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 3,
                          color: scheme.onSurface,
                        ),
                      )
                    : Text(_weeks == 1 ? 'Add slot' : 'Add $_weeks slots'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
