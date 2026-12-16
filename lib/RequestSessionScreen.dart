import 'package:flutter/material.dart';
import 'package:fyp1/AppTheme.dart';
import 'package:fyp1/AvailabilityScreen.dart'
    show formatDay, formatTime, formatDuration;
import 'package:fyp1/AvailabilityService.dart';
import 'package:fyp1/Expressive.dart';
import 'package:fyp1/SessionService.dart';
import 'package:fyp1/SkillModel.dart';
import 'package:fyp1/UserProfile.dart';

/// Mentee picks one of the mentor's open slots and sends a request.
class RequestSessionScreen extends StatefulWidget {
  final SkillModel skill;

  const RequestSessionScreen({super.key, required this.skill});

  @override
  State<RequestSessionScreen> createState() => _RequestSessionScreenState();
}

class _RequestSessionScreenState extends State<RequestSessionScreen> {
  final _noteController = TextEditingController();
  late final Stream<List<AvailabilitySlot>> _slots =
      AvailabilityService.upcomingFor(widget.skill.userId);
  Stream<List<Session>>? _mine;

  String? _selectedSlotId;
  bool _sending = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _mine ??= SessionService.asMentee(UserScope.of(context).uid);
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _send(AvailabilitySlot slot) async {
    final note = _noteController.text.trim();
    if (note.length < 10) {
      setState(
        () => _error =
            'Tell ${widget.skill.studentName} what you need help with '
            '(at least 10 characters).',
      );
      return;
    }

    setState(() {
      _sending = true;
      _error = null;
    });

    final me = UserScope.of(context);
    final error = await SessionService.request(
      slot: slot,
      mentorName: widget.skill.studentName,
      menteeName: me.fullName.isEmpty ? 'A student' : me.fullName,
      skillId: widget.skill.id,
      skillTitle: widget.skill.skillTitle,
      note: note,
      whenLabel:
          '${formatDay(context, slot.start)}, ${formatTime(context, slot.start)}',
    );

    if (!mounted) return;
    if (error == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Request sent to ${widget.skill.studentName}. '
            "You'll be notified when they reply.",
          ),
        ),
      );
      Navigator.pop(context);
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

    return StreamBuilder<List<Session>>(
      stream: _mine,
      builder: (context, mineSnap) {
        // Slots this mentee can't pick: a live request, or one the mentor
        // declined or cancelled. Requests the mentee withdrew themselves
        // are left out, so they can ask for that time again.
        final uid = UserScope.of(context).uid;
        final requested = {
          for (final s in mineSnap.data ?? const <Session>[])
            if (s.isActive ||
                s.isRejected ||
                (s.isCancelled && s.cancelledBy != uid))
              s.slotId: s,
        };

        return StreamBuilder<List<AvailabilitySlot>>(
          stream: _slots,
          builder: (context, slotSnap) {
            final now = DateTime.now();
            final slots = (slotSnap.data ?? const <AvailabilitySlot>[])
                .where((s) => s.start.isAfter(now))
                .where((s) => s.isOpen || requested.containsKey(s.id))
                .toList();

            AvailabilitySlot? selected;
            for (final s in slots) {
              if (s.id == _selectedSlotId && !requested.containsKey(s.id)) {
                selected = s;
              }
            }

            final Widget body;
            if (slotSnap.hasError) {
              body = const SliverFillRemaining(
                hasScrollBody: false,
                child: StateMessage(
                  icon: Icons.wifi_off_rounded,
                  title: "Couldn't load available times",
                  message:
                      'Check your connection, and that the latest '
                      'firestore.rules are published.',
                ),
              );
            } else if (!slotSnap.hasData) {
              body = const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: ExpressiveLoadingIndicator()),
              );
            } else if (slots.isEmpty) {
              body = SliverFillRemaining(
                hasScrollBody: false,
                child: StateMessage(
                  icon: Icons.event_busy_outlined,
                  title: 'No open times',
                  message:
                      '${widget.skill.studentName} has no free slots right '
                      'now. Check back later.',
                ),
              );
            } else {
              body = SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                sliver: SliverList.list(
                  children: [
                    ..._slotList(context, slots, requested),
                    const SizedBox(height: 24),
                    Text(
                      'What do you need help with?',
                      style: text.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _noteController,
                      minLines: 3,
                      maxLines: 6,
                      maxLength: 500,
                      textCapitalization: TextCapitalization.sentences,
                      onChanged: (_) {
                        if (_error != null) setState(() => _error = null);
                      },
                      decoration: const InputDecoration(
                        hintText:
                            'e.g. I am stuck on recursion in my Python '
                            'assignment and want to go through two examples.',
                        alignLabelWithHint: true,
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: scheme.errorContainer,
                          borderRadius: BorderRadius.circular(
                            AppTheme.cornerLarge,
                          ),
                        ),
                        child: Text(
                          _error!,
                          style: text.bodyMedium!.copyWith(
                            color: scheme.onErrorContainer,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }

            return Scaffold(
              body: CustomScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  const SliverAppBar.large(title: Text('Request a session')),
                  SliverToBoxAdapter(child: _header(context)),
                  body,
                ],
              ),
              bottomNavigationBar: slots.isEmpty
                  ? null
                  : SafeArea(
                      minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                      child: FilledButton.icon(
                        onPressed: selected == null || _sending
                            ? null
                            : () => _send(selected!),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(60),
                        ),
                        icon: _sending
                            ? SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 3,
                                  color: scheme.onSurface,
                                ),
                              )
                            : const Icon(Icons.send_rounded),
                        label: Text(
                          _sending
                              ? 'Sending...'
                              : selected == null
                              ? 'Choose a time'
                              : 'Send request',
                        ),
                      ),
                    ),
            );
          },
        );
      },
    );
  }

  Widget _header(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: scheme.primaryContainer,
          borderRadius: BorderRadius.circular(AppTheme.cornerExtraLarge),
        ),
        child: Row(
          children: [
            ShapedAvatar(
              size: 52,
              background: AppTheme.parseHex(
                widget.skill.avatarColor,
                fallback: scheme.primary,
              ),
              initials: widget.skill.avatarInitials,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.skill.skillTitle,
                    style: text.titleLarge!.copyWith(
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                  Text(
                    'with ${widget.skill.studentName}',
                    style: text.bodyMedium!.copyWith(
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _slotList(
    BuildContext context,
    List<AvailabilitySlot> slots,
    Map<String, Session> requested,
  ) {
    final text = Theme.of(context).textTheme;
    final widgets = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 4, 4),
        child: Text('Choose a time', style: text.titleMedium),
      ),
    ];

    DateTime? lastDay;
    for (final slot in slots) {
      final day = DateUtils.dateOnly(slot.start);
      if (day != lastDay) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
            child: Text(
              formatDay(context, day),
              style: text.labelLarge!.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        );
        lastDay = day;
      }
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _SlotOption(
            slot: slot,
            selected: slot.id == _selectedSlotId,
            requested: requested[slot.id],
            onTap: () => setState(() {
              _selectedSlotId = slot.id;
              _error = null;
            }),
          ),
        ),
      );
    }
    return widgets;
  }
}

/// A selectable slot. Morphs to a pill and fills with colour when chosen.
class _SlotOption extends StatelessWidget {
  final AvailabilitySlot slot;
  final bool selected;
  final Session? requested;
  final VoidCallback onTap;

  const _SlotOption({
    required this.slot,
    required this.selected,
    required this.requested,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final disabled = requested != null;
    final on = selected && !disabled;
    final fg = on ? scheme.onPrimary : scheme.onSurface;
    final radius = BorderRadius.circular(on ? 32 : AppTheme.cornerLarge);

    return Semantics(
      selected: on,
      button: true,
      child: AnimatedContainer(
        duration: Motion.spatialFastDuration,
        curve: Motion.spatialFast,
        decoration: BoxDecoration(
          color: on ? scheme.primary : scheme.surfaceContainer,
          borderRadius: radius,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: disabled ? null : onTap,
            borderRadius: radius,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 16, 14),
              child: Row(
                children: [
                  Icon(
                    slot.mode == SessionMode.online
                        ? Icons.videocam_outlined
                        : Icons.place_outlined,
                    color: on ? fg : scheme.primary,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${formatTime(context, slot.start)} – '
                          '${formatTime(context, slot.end)}',
                          style: text.titleSmall!.copyWith(color: fg),
                        ),
                        Text(
                          [
                            SessionMode.label(slot.mode),
                            formatDuration(slot.duration),
                            if (slot.location.isNotEmpty) slot.location,
                          ].join(' • '),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall!.copyWith(
                            color: on ? fg : scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (disabled)
                    Chip(
                      label: Text(
                        requested!.isAccepted
                            ? 'Booked'
                            : requested!.isPending
                            ? 'Requested'
                            : requested!.isRejected
                            ? 'Declined'
                            : 'Unavailable',
                      ),
                      visualDensity: VisualDensity.compact,
                      side: BorderSide.none,
                      backgroundColor: scheme.tertiaryContainer,
                      labelStyle: text.labelMedium!.copyWith(
                        color: scheme.onTertiaryContainer,
                      ),
                    )
                  else
                    AnimatedSwitcher(
                      duration: Motion.effectsFastDuration,
                      child: Icon(
                        on
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked,
                        key: ValueKey(on),
                        color: on ? fg : scheme.outline,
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
