import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:fyp1/AnnouncementsScreen.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:fyp1/AppTheme.dart';
import 'package:fyp1/Expressive.dart';
import 'package:fyp1/AuthService.dart';
import 'package:fyp1/AdminScreen.dart';
import 'package:fyp1/AdminService.dart';
import 'package:fyp1/UserProfile.dart';
import 'package:fyp1/AvailabilityService.dart';
import 'package:fyp1/AvailabilityScreen.dart';
import 'package:fyp1/GoalService.dart';
import 'package:fyp1/GoalsScreen.dart';
import 'package:fyp1/EditProfileScreen.dart';
import 'package:fyp1/PublicProfileScreen.dart';
import 'package:fyp1/ModerationScreen.dart';
import 'package:fyp1/ModerationService.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _isUploading = false;

  /// Latest `users/{uid}` data, passed to Edit profile.
  Map<String, dynamic>? _profileData;

  void _openEditor() {
    final data = _profileData;
    if (data == null) return; // still loading
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => EditProfileScreen(data: data)),
    );
  }

  // Pick image, convert to Base64, and save directly to Firestore (100% Free)
  Future<void> _changeProfileImage(String uid) async {
    final ImagePicker picker = ImagePicker();

    final ImageSource? source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) {
        final text = Theme.of(ctx).textTheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
                  child: Text('Profile photo', style: text.titleLarge),
                ),
                _PhotoSourceTile(
                  icon: Icons.photo_library_outlined,
                  label: 'Choose from gallery',
                  index: 0,
                  onTap: () => Navigator.pop(ctx, ImageSource.gallery),
                ),
                _PhotoSourceTile(
                  icon: Icons.camera_alt_outlined,
                  label: 'Take a photo',
                  index: 1,
                  onTap: () => Navigator.pop(ctx, ImageSource.camera),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (source == null) return;

    // Compress image to small resolution so it fits comfortably in Firestore
    final XFile? pickedFile = await picker.pickImage(
      source: source,
      maxWidth: 350,
      maxHeight: 350,
      imageQuality: 60,
    );

    if (pickedFile == null) return;

    setState(() => _isUploading = true);

    try {
      final File imageFile = File(pickedFile.path);
      final List<int> imageBytes = await imageFile.readAsBytes();
      final String base64Image = base64Encode(imageBytes);

      // Save Base64 string into Firestore document
      await FirebaseFirestore.instance.collection('users').doc(uid).update({
        'photoBase64': base64Image,
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile picture updated successfully!'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        final scheme = Theme.of(context).colorScheme;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Failed to update picture: $e',
              style: TextStyle(color: scheme.onErrorContainer),
            ),
            backgroundColor: scheme.errorContainer,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isUploading = false);
      }
    }
  }

  void _confirmLogout(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.logout_rounded, color: scheme.error),
        title: const Text('Log out?'),
        content: const Text(
          'Are you sure you want to log out of your account?',
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(ctx);
              // AuthWrapper sees the sign-out and shows the Login screen.
              await AuthService.logout();
            },
            style: FilledButton.styleFrom(
              backgroundColor: scheme.error,
              foregroundColor: scheme.onError,
            ),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    if (uid == null) {
      return const Scaffold(body: Center(child: Text('User not logged in')));
    }

    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final typeColors = SkillTypeColors.of(context);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          HeroSliverAppBar(
            title: 'My profile',
            subtitle: 'Your account, skills and goals',
            icon: Icons.person_rounded,
            background: scheme.secondaryContainer,
            foreground: scheme.onSecondaryContainer,
            actions: [
              IconButton(
                icon: const Icon(Icons.edit_outlined),
                tooltip: 'Edit profile',
                onPressed: _openEditor,
              ),
              const SizedBox(width: 8),
            ],
          ),
          SliverToBoxAdapter(
            child: StreamBuilder<DocumentSnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .doc(uid)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.only(top: 96),
                    child: Center(child: ExpressiveLoadingIndicator()),
                  );
                }

                final data =
                    snapshot.data?.data() as Map<String, dynamic>? ?? {};
                // Remember the latest data for the Edit button in the app bar.
                if (snapshot.hasData) _profileData = data;
                final me = UserScope.of(context);
                final bio = (data['bio'] as String? ?? '').trim();
                final name = data['fullName'] ?? 'My Name';
                final initials = data['avatarInitials'] ?? 'ME';
                final photoBase64 = data['photoBase64'] as String?;
                final hasPhoto = photoBase64 != null && photoBase64.isNotEmpty;
                final university = data['university'] ?? 'UNIKL';
                final yearOfStudy = data['yearOfStudy'] ?? 'Year 1';

                final skillsPosted = '${data['skillsPosted'] ?? 0}';
                final sessions = '${data['sessions'] ?? 0}';
                final connections = '${data['connections'] ?? 0}';
                final ratingCount = (data['ratingCount'] as num?)?.toInt() ?? 0;
                final ratingSum = (data['ratingSum'] as num?)?.toDouble() ?? 0;

                // Set in Edit profile. (Previously these showed made-up examples.)
                final List<String> skillsOffered = List<String>.from(
                  data['skillsOffered'] ?? const <String>[],
                );
                final List<String> skillsSeeking = List<String>.from(
                  data['skillsSeeking'] ?? const <String>[],
                );

                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Profile header card
                      Container(
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          color: scheme.primaryContainer,
                          borderRadius: BorderRadius.circular(
                            AppTheme.cornerExtraLargeIncreased,
                          ),
                        ),
                        child: Stack(
                          children: [
                            Positioned(
                              top: -50,
                              left: -50,
                              child: ShapeBox(
                                shape: ExpressiveShapes.sunny,
                                color: scheme.onPrimaryContainer.withAlpha(14),
                                size: 180,
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                24,
                                28,
                                24,
                                24,
                              ),
                              child: Column(
                                children: [
                                  // Avatar (tap to change photo)
                                  Semantics(
                                    button: true,
                                    label: 'Change profile photo',
                                    child: GestureDetector(
                                      onTap: _isUploading
                                          ? null
                                          : () => _changeProfileImage(uid),
                                      child: SizedBox.square(
                                        dimension: 120,
                                        child: Stack(
                                          children: [
                                            ShapedAvatar(
                                              size: 120,
                                              background: scheme.primary,
                                              foreground: scheme.onPrimary,
                                              initials: initials,
                                              image: hasPhoto
                                                  ? MemoryImage(
                                                      base64Decode(photoBase64),
                                                    )
                                                  : null,
                                            ),
                                            if (_isUploading)
                                              Positioned.fill(
                                                child: ClipPath(
                                                  clipper:
                                                      const ShapeBorderClipper(
                                                        shape: ExpressiveShapes
                                                            .cookie,
                                                      ),
                                                  child: ColoredBox(
                                                    color: Colors.black38,
                                                    child: Center(
                                                      child:
                                                          ExpressiveLoadingIndicator(
                                                            size: 44,
                                                            color: scheme
                                                                .onPrimary,
                                                          ),
                                                    ),
                                                  ),
                                                ),
                                              )
                                            else
                                              Positioned(
                                                bottom: 0,
                                                right: 0,
                                                child: ShapeBox(
                                                  shape: const CircleBorder(),
                                                  color: scheme.tertiary,
                                                  size: 40,
                                                  child: Icon(
                                                    Icons.camera_alt_rounded,
                                                    size: 20,
                                                    color: scheme.onTertiary,
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),

                                  const SizedBox(height: 16),
                                  Text(
                                    name,
                                    textAlign: TextAlign.center,
                                    style: text.headlineMedium!.copyWith(
                                      color: scheme.onPrimaryContainer,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    alignment: WrapAlignment.center,
                                    children: [
                                      _InfoPill(
                                        icon: Icons.school_outlined,
                                        label: '$university',
                                      ),
                                      _InfoPill(
                                        icon: Icons.calendar_today_outlined,
                                        label: '$yearOfStudy',
                                      ),
                                      if (me.isAdmin)
                                        const _InfoPill(
                                          icon: Icons
                                              .admin_panel_settings_outlined,
                                          label: 'Admin',
                                        ),
                                      _InfoPill(
                                        icon: me.isVerified
                                            ? Icons.verified_rounded
                                            : Icons.hourglass_top_rounded,
                                        label: me.isVerified
                                            ? 'Verified'
                                            : 'Pending verification',
                                      ),
                                      // Mentor rating from session reviews.
                                      if (ratingCount > 0)
                                        _InfoPill(
                                          icon: Icons.star_rounded,
                                          label:
                                              '${(ratingSum / ratingCount).toStringAsFixed(1)} '
                                              '($ratingCount '
                                              '${ratingCount == 1 ? 'review' : 'reviews'})',
                                        ),
                                    ],
                                  ),
                                  if (bio.isNotEmpty) ...[
                                    const SizedBox(height: 14),
                                    Text(
                                      bio,
                                      textAlign: TextAlign.center,
                                      style: text.bodyLarge!.copyWith(
                                        color: scheme.onPrimaryContainer,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 8),

                      if (me.isAdmin) ...[
                        const _AdminEntry(),
                        const SizedBox(height: 8),
                        const _ModerationEntry(),
                        const SizedBox(height: 8),
                        const _AnnouncementsEntry(),
                        const SizedBox(height: 8),
                      ],

                      // Stats — three tonal tiles
                      Row(
                        children: [
                          _StatTile(
                            value: skillsPosted,
                            label: 'Skills posted',
                            background: scheme.secondaryContainer,
                            foreground: scheme.onSecondaryContainer,
                          ),
                          const SizedBox(width: 8),
                          _StatTile(
                            value: sessions,
                            label: 'Sessions',
                            background: scheme.tertiaryContainer,
                            foreground: scheme.onTertiaryContainer,
                          ),
                          const SizedBox(width: 8),
                          _StatTile(
                            value: connections,
                            label: 'Connections',
                            background: scheme.surfaceContainerHighest,
                            foreground: scheme.onSurface,
                          ),
                        ],
                      ),

                      // Admins don't teach or learn, so the student-only
                      // sections (availability, skills, ratings, goals) are
                      // left out of their profile.
                      if (!me.isAdmin) ...[
                        const SizedBox(height: 8),
                        const _AvailabilityEntry(),

                        const SizedBox(height: 32),

                        // Skills offered
                        SectionHeader(
                          title: 'Skills I offer',
                          icon: Icons.auto_awesome,
                          container: typeColors.offeringContainer,
                          onContainer: typeColors.onOfferingContainer,
                        ),
                        const SizedBox(height: 12),
                        if (skillsOffered.isEmpty)
                          _EmptySkills(
                            message:
                                'Add the skills you can teach other students.',
                            onTap: _openEditor,
                          )
                        else
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: skillsOffered
                                .map(
                                  (skill) => _SkillBadge(
                                    label: skill,
                                    background: typeColors.offeringContainer,
                                    foreground: typeColors.onOfferingContainer,
                                  ),
                                )
                                .toList(),
                          ),

                        const SizedBox(height: 28),

                        // Skills seeking
                        SectionHeader(
                          title: "Skills I'm seeking",
                          icon: Icons.search,
                          container: typeColors.seekingContainer,
                          onContainer: typeColors.onSeekingContainer,
                        ),
                        const SizedBox(height: 12),
                        if (skillsSeeking.isEmpty)
                          _EmptySkills(
                            message: 'Add the skills you want to learn.',
                            onTap: _openEditor,
                          )
                        else
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: skillsSeeking
                                .map(
                                  (skill) => _SkillBadge(
                                    label: skill,
                                    background: typeColors.seekingContainer,
                                    foreground: typeColors.onSeekingContainer,
                                  ),
                                )
                                .toList(),
                          ),

                        const SizedBox(height: 32),

                        // Ratings & reviews received as a mentor.
                        RatingsSection(userId: uid),

                        const SizedBox(height: 32),

                        // Learning goals (function 16). Replaces the old, made-up
                        // "Recent activity" list.
                        const _GoalsSection(),
                      ],

                      const SizedBox(height: 24),
                      OutlinedButton.icon(
                        onPressed: () => openProfile(context, uid),
                        icon: const Icon(Icons.visibility_outlined),
                        label: const Text('View my public profile'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(52),
                        ),
                      ),

                      const SizedBox(height: 32),

                      // Log out
                      FilledButton.tonalIcon(
                        onPressed: () => _confirmLogout(context),
                        icon: const Icon(Icons.logout_rounded),
                        label: const Text('Log out'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(56),
                          backgroundColor: scheme.errorContainer,
                          foregroundColor: scheme.onErrorContainer,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _PhotoSourceTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final int index;
  final VoidCallback onTap;

  const _PhotoSourceTile({
    required this.icon,
    required this.label,
    required this.index,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const big = Radius.circular(24);
    const small = Radius.circular(6);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: index == 0 ? big : small,
        bottom: index == 1 ? big : small,
      ),
    );
    return Padding(
      padding: EdgeInsets.only(bottom: index == 0 ? 2 : 0),
      child: ListTile(
        shape: shape,
        tileColor: scheme.surfaceContainerHigh,
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
        leading: Icon(icon, color: scheme.primary),
        title: Text(label, style: Theme.of(context).textTheme.titleMedium),
        onTap: onTap,
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  final IconData icon;
  final String label;
  const _InfoPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: ShapeDecoration(
        color: scheme.surface.withAlpha(150),
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: scheme.onSurfaceVariant),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.labelLarge!.copyWith(color: scheme.onSurface),
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  final Color background;
  final Color foreground;

  const _StatTile({
    required this.label,
    required this.value,
    required this.background,
    required this.foreground,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(AppTheme.cornerExtraLarge),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: text.headlineMedium!.copyWith(color: foreground),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              style: text.labelMedium!.copyWith(color: foreground),
            ),
          ],
        ),
      ),
    );
  }
}

class _SkillBadge extends StatelessWidget {
  final String label;
  final Color background;
  final Color foreground;

  const _SkillBadge({
    required this.label,
    required this.background,
    required this.foreground,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppTheme.cornerLarge),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelLarge!.copyWith(
          color: foreground,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Admin-only card that opens the admin console, with the number of
/// accounts waiting for verification.
class _AdminEntry extends StatefulWidget {
  const _AdminEntry();

  @override
  State<_AdminEntry> createState() => _AdminEntryState();
}

class _AdminEntryState extends State<_AdminEntry> {
  // Kept in state so profile rebuilds don't re-subscribe.
  final Stream<List<UserProfile>> _users = AdminService.usersStream();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return StreamBuilder<List<UserProfile>>(
      stream: _users,
      builder: (context, snapshot) {
        final pending = snapshot.data?.where((u) => u.isPending).length ?? 0;
        return Material(
          color: scheme.secondaryContainer,
          borderRadius: BorderRadius.circular(AppTheme.cornerExtraLarge),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AdminScreen()),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  ShapeBox(
                    shape: ExpressiveShapes.clover,
                    color: scheme.secondary,
                    size: 48,
                    child: Icon(
                      Icons.admin_panel_settings_outlined,
                      color: scheme.onSecondary,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Admin console',
                          style: text.titleMedium!.copyWith(
                            color: scheme.onSecondaryContainer,
                          ),
                        ),
                        Text(
                          pending == 0
                              ? 'Verify and manage accounts'
                              : '$pending ${pending == 1 ? 'account' : 'accounts'} '
                                    'waiting for verification',
                          style: text.bodyMedium!.copyWith(
                            color: scheme.onSecondaryContainer,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (pending > 0)
                    Badge(
                      label: Text('$pending'),
                      largeSize: 24,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: scheme.onSecondaryContainer,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Opens "My availability", with the number of upcoming open slots.
class _AvailabilityEntry extends StatefulWidget {
  const _AvailabilityEntry();

  @override
  State<_AvailabilityEntry> createState() => _AvailabilityEntryState();
}

class _AvailabilityEntryState extends State<_AvailabilityEntry> {
  // Kept in state so profile rebuilds don't re-subscribe.
  Stream<List<AvailabilitySlot>>? _slots;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _slots ??= AvailabilityService.upcomingFor(UserScope.of(context).uid);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return StreamBuilder<List<AvailabilitySlot>>(
      stream: _slots,
      builder: (context, snapshot) {
        final open = snapshot.data?.where((s) => s.isOpen).length ?? 0;
        final subtitle = snapshot.hasError
            ? "Couldn't load your slots. Tap to open"
            : !snapshot.hasData
            ? 'Set the times you are free to mentor'
            : open == 0
            ? 'No open slots. Add times you are free to mentor'
            : '$open open ${open == 1 ? 'slot' : 'slots'} coming up';

        return Material(
          color: scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(AppTheme.cornerExtraLarge),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AvailabilityScreen()),
              );
              // A Firestore listener that failed (e.g. offline, or rules not
              // yet published) stops for good, and this tab stays alive.
              // Reconnect after visiting the screen so the count is current.
              if (snapshot.hasError && mounted) {
                setState(() {
                  _slots = AvailabilityService.upcomingFor(
                    UserScope.of(context).uid,
                  );
                });
              }
            },
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  ShapeBox(
                    shape: ExpressiveShapes.cookie,
                    color: scheme.primaryContainer,
                    size: 48,
                    child: Icon(
                      Icons.event_available_outlined,
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('My availability', style: text.titleMedium),
                        Text(
                          subtitle,
                          style: text.bodyMedium!.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Profile section showing the user's unfinished goals (up to 3) with
/// progress, and a link to all goals.
class _GoalsSection extends StatefulWidget {
  const _GoalsSection();

  @override
  State<_GoalsSection> createState() => _GoalsSectionState();
}

class _GoalsSectionState extends State<_GoalsSection> {
  // Kept in state so profile rebuilds don't re-subscribe.
  Stream<List<LearningGoal>>? _goals;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _goals ??= GoalService.goals(UserScope.of(context).uid);
  }

  void _openAll() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const GoalsScreen()),
  );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return StreamBuilder<List<LearningGoal>>(
      stream: _goals,
      builder: (context, snapshot) {
        final all = snapshot.data ?? const <LearningGoal>[];
        final active = all.where((g) => !g.isComplete).toList();
        final completed = all.length - active.length;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: SectionHeader(
                    title: 'Learning goals',
                    icon: Icons.flag_outlined,
                  ),
                ),
                TextButton(
                  onPressed: _openAll,
                  child: Text(all.isEmpty ? 'Add' : 'See all'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (snapshot.hasError)
              Text(
                "Couldn't load your goals.",
                style: text.bodyMedium!.copyWith(color: scheme.error),
              )
            else if (!snapshot.hasData)
              const Center(child: ExpressiveLoadingIndicator(size: 40))
            else if (all.isEmpty)
              Material(
                color: scheme.surfaceContainer,
                borderRadius: BorderRadius.circular(AppTheme.cornerExtraLarge),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const GoalEditorScreen()),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Row(
                      children: [
                        ShapeBox(
                          shape: ExpressiveShapes.cookie,
                          color: scheme.primaryContainer,
                          size: 48,
                          child: Icon(
                            Icons.flag_outlined,
                            color: scheme.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Text(
                            'Set a learning goal and track your progress '
                            'with milestones.',
                            style: text.bodyLarge,
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded),
                      ],
                    ),
                  ),
                ),
              )
            else ...[
              for (final g in active.take(3)) ...[
                GoalCard(goal: g),
                const SizedBox(height: 8),
              ],
              if (active.isEmpty)
                Text(
                  'All your goals are completed. Set a new one!',
                  style: text.bodyLarge!.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              if (active.length > 3 || completed > 0)
                Text(
                  [
                    if (active.length > 3)
                      '${active.length - 3} more in progress',
                    if (completed > 0) '$completed completed',
                  ].join(' • '),
                  style: text.bodyMedium!.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
            ],
          ],
        );
      },
    );
  }
}

/// Admin-only card that opens Announcements.
class _AnnouncementsEntry extends StatelessWidget {
  const _AnnouncementsEntry();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Material(
      color: scheme.tertiaryContainer,
      borderRadius: BorderRadius.circular(AppTheme.cornerExtraLarge),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const AnnouncementsScreen()),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              ShapeBox(
                shape: ExpressiveShapes.clover,
                color: scheme.tertiary,
                size: 48,
                child: Icon(Icons.campaign_outlined, color: scheme.onTertiary),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Announcements',
                      style: text.titleMedium!.copyWith(
                        color: scheme.onTertiaryContainer,
                      ),
                    ),
                    Text(
                      'Send a message to every user',
                      style: text.bodyMedium!.copyWith(
                        color: scheme.onTertiaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: scheme.onTertiaryContainer,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Admin-only card that opens the content reports queue, with the number
/// of items waiting for a decision.
class _ModerationEntry extends StatefulWidget {
  const _ModerationEntry();

  @override
  State<_ModerationEntry> createState() => _ModerationEntryState();
}

class _ModerationEntryState extends State<_ModerationEntry> {
  // Kept in state so profile rebuilds don't re-subscribe.
  final Stream<List<ReportGroup>> _groups = ModerationService.groups();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return StreamBuilder<List<ReportGroup>>(
      stream: _groups,
      builder: (context, snapshot) {
        final open = snapshot.data?.where((g) => g.isOpen).length ?? 0;
        return Material(
          color: open > 0 ? scheme.errorContainer : scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(AppTheme.cornerExtraLarge),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ModerationScreen()),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  ShapeBox(
                    shape: ExpressiveShapes.clover,
                    color: open > 0 ? scheme.error : scheme.secondary,
                    size: 48,
                    child: Icon(
                      Icons.flag_outlined,
                      color: open > 0 ? scheme.onError : scheme.onSecondary,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Content reports',
                          style: text.titleMedium!.copyWith(
                            color: open > 0 ? scheme.onErrorContainer : null,
                          ),
                        ),
                        Text(
                          snapshot.hasError
                              ? "Couldn't load reports"
                              : open == 0
                              ? 'Nothing waiting for review'
                              : '$open ${open == 1 ? 'item' : 'items'} '
                                    'waiting for review',
                          style: text.bodyMedium!.copyWith(
                            color: open > 0
                                ? scheme.onErrorContainer
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (open > 0)
                    Badge(
                      label: Text('$open'),
                      largeSize: 24,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                  const SizedBox(width: 8),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Shown when a skills list is empty; tapping opens Edit profile.
class _EmptySkills extends StatelessWidget {
  final String message;
  final VoidCallback onTap;

  const _EmptySkills({required this.message, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainer,
      borderRadius: BorderRadius.circular(AppTheme.cornerLarge),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Icon(Icons.add_circle_outline, color: scheme.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  message,
                  style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
