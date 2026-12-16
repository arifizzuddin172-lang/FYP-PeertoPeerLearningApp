import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:fyp1/AppTheme.dart';
import 'package:fyp1/Expressive.dart';
import 'package:fyp1/NotificationsScreen.dart' show timeAgo;
import 'package:fyp1/RateSessionSheet.dart' show StarRow;
import 'package:fyp1/ReviewService.dart';
import 'package:fyp1/SkillCard.dart';
import 'package:fyp1/SkillModel.dart';
import 'package:fyp1/UserProfile.dart';

/// Opens [userId]'s public profile. Does nothing for an empty id.
void openProfile(BuildContext context, String userId) {
  if (userId.isEmpty) return;
  Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => PublicProfileScreen(userId: userId)),
  );
}

/// Makes [child] (usually an avatar) open [userId]'s profile when tapped.
class ProfileLink extends StatelessWidget {
  final String userId;
  final Widget child;

  const ProfileLink({super.key, required this.userId, required this.child});

  @override
  Widget build(BuildContext context) {
    if (userId.isEmpty) return child;
    return Semantics(
      button: true,
      label: 'View profile',
      child: InkResponse(
        onTap: () => openProfile(context, userId),
        radius: 32,
        child: child,
      ),
    );
  }
}

/// Initials from a name, e.g. "Ahmad Danial" -> "AD".
String _initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
  final s = parts.take(2).map((p) => p[0]).join().toUpperCase();
  return s.isEmpty ? '?' : s;
}

// -----------------------------------------------------------------------------
// Public profile
// -----------------------------------------------------------------------------

/// Another student's profile, as everyone sees it. Shows their name, photo,
/// year, about me, skills, skill posts and ratings. Email, student ID and
/// learning goals are not shown.
class PublicProfileScreen extends StatefulWidget {
  final String userId;
  const PublicProfileScreen({super.key, required this.userId});

  @override
  State<PublicProfileScreen> createState() => _PublicProfileScreenState();
}

class _PublicProfileScreenState extends State<PublicProfileScreen> {
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _user =
      FirebaseFirestore.instance
          .collection('users')
          .doc(widget.userId)
          .snapshots();

  late final Stream<List<SkillModel>> _skills = FirebaseFirestore.instance
      .collection('skills')
      .where('userId', isEqualTo: widget.userId)
      .snapshots()
      .map(
        (s) => s.docs.map((d) => SkillModel.fromMap(d.id, d.data())).toList(),
      );

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _user,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            appBar: AppBar(),
            body: const StateMessage(
              icon: Icons.wifi_off_rounded,
              title: "Couldn't load this profile",
              message: 'Check your connection and try again.',
            ),
          );
        }
        if (!snapshot.hasData) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: ExpressiveLoadingIndicator()),
          );
        }
        final data = snapshot.data!.data();
        if (data == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const StateMessage(
              icon: Icons.person_off_outlined,
              title: 'Profile not found',
              message: 'This account no longer exists.',
            ),
          );
        }
        return _content(context, data);
      },
    );
  }

  Widget _content(BuildContext context, Map<String, dynamic> data) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final typeColors = SkillTypeColors.of(context);
    final isMe = widget.userId == UserScope.of(context).uid;

    final name = data['fullName'] as String? ?? 'Student';
    final initials = data['avatarInitials'] as String? ?? _initials(name);
    final photo = data['photoBase64'] as String?;
    final university = data['university'] as String? ?? '';
    final year = data['yearOfStudy'] as String? ?? '';
    final bio = (data['bio'] as String? ?? '').trim();
    final status = data['status'] as String? ?? AccountStatus.verified;
    final isAdmin = data['role'] == UserRole.admin;
    final offered = List<String>.from(data['skillsOffered'] ?? const []);
    final seeking = List<String>.from(data['skillsSeeking'] ?? const []);
    final sessions = (data['sessions'] as num?)?.toInt() ?? 0;
    final ratingCount = (data['ratingCount'] as num?)?.toInt() ?? 0;
    final ratingSum = (data['ratingSum'] as num?)?.toDouble() ?? 0;

    ImageProvider? image;
    if (photo != null && photo.isNotEmpty) {
      try {
        image = MemoryImage(base64Decode(photo));
      } catch (_) {
        image = null;
      }
    }

    return Scaffold(
      appBar: AppBar(title: Text(isMe ? 'Your public profile' : 'Profile')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          if (isMe)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'This is how other students see your profile.',
                textAlign: TextAlign.center,
                style: text.bodyMedium!.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),

          // Header card.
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
                  right: -50,
                  child: ShapeBox(
                    shape: ExpressiveShapes.sunny,
                    color: scheme.onPrimaryContainer.withAlpha(14),
                    size: 180,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                  child: Column(
                    children: [
                      ShapedAvatar(
                        size: 112,
                        background: scheme.primary,
                        foreground: scheme.onPrimary,
                        initials: initials,
                        image: image,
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
                          if (university.isNotEmpty)
                            _Pill(
                              icon: Icons.school_outlined,
                              label: university,
                            ),
                          if (year.isNotEmpty)
                            _Pill(
                              icon: Icons.calendar_today_outlined,
                              label: year,
                            ),
                          if (isAdmin)
                            const _Pill(
                              icon: Icons.admin_panel_settings_outlined,
                              label: 'Admin',
                            ),
                          if (status == AccountStatus.verified)
                            const _Pill(
                              icon: Icons.verified_rounded,
                              label: 'Verified',
                            ),
                          if (ratingCount > 0)
                            _Pill(
                              icon: Icons.star_rounded,
                              label:
                                  '${(ratingSum / ratingCount).toStringAsFixed(1)} '
                                  '($ratingCount)',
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

          // Admins don't teach or learn: no stats, skills or reviews.
          if (!isAdmin) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                _Stat(
                  value: '$sessions',
                  label: sessions == 1 ? 'Session taught' : 'Sessions taught',
                  bg: scheme.secondaryContainer,
                  fg: scheme.onSecondaryContainer,
                ),
                const SizedBox(width: 8),
                _Stat(
                  value: ratingCount == 0
                      ? '–'
                      : (ratingSum / ratingCount).toStringAsFixed(1),
                  label: 'Rating',
                  bg: scheme.tertiaryContainer,
                  fg: scheme.onTertiaryContainer,
                ),
                const SizedBox(width: 8),
                _Stat(
                  value: '$ratingCount',
                  label: ratingCount == 1 ? 'Review' : 'Reviews',
                  bg: scheme.surfaceContainerHighest,
                  fg: scheme.onSurface,
                ),
              ],
            ),

            if (offered.isNotEmpty) ...[
              const SizedBox(height: 28),
              SectionHeader(
                title: 'Skills offered',
                icon: Icons.auto_awesome,
                container: typeColors.offeringContainer,
                onContainer: typeColors.onOfferingContainer,
              ),
              const SizedBox(height: 12),
              _Badges(
                items: offered,
                bg: typeColors.offeringContainer,
                fg: typeColors.onOfferingContainer,
              ),
            ],
            if (seeking.isNotEmpty) ...[
              const SizedBox(height: 28),
              SectionHeader(
                title: 'Wants to learn',
                icon: Icons.search,
                container: typeColors.seekingContainer,
                onContainer: typeColors.onSeekingContainer,
              ),
              const SizedBox(height: 12),
              _Badges(
                items: seeking,
                bg: typeColors.seekingContainer,
                fg: typeColors.onSeekingContainer,
              ),
            ],

            // Their posts on Explore.
            StreamBuilder<List<SkillModel>>(
              stream: _skills,
              builder: (context, snapshot) {
                final posts = snapshot.data ?? const <SkillModel>[];
                if (posts.isEmpty) return const SizedBox.shrink();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 28),
                    SectionHeader(
                      title: 'Skill posts (${posts.length})',
                      icon: Icons.explore_outlined,
                    ),
                    const SizedBox(height: 12),
                    for (final p in posts) ...[
                      SkillCard(skill: p),
                      const SizedBox(height: 12),
                    ],
                  ],
                );
              },
            ),

            const SizedBox(height: 16),
            RatingsSection(userId: widget.userId),
          ],
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Ratings & reviews (used on both the public and your own profile)
// -----------------------------------------------------------------------------

/// Average rating, a 5-to-1 star breakdown, and the written reviews this
/// user has received as a mentor.
class RatingsSection extends StatefulWidget {
  final String userId;
  const RatingsSection({super.key, required this.userId});

  @override
  State<RatingsSection> createState() => _RatingsSectionState();
}

class _RatingsSectionState extends State<RatingsSection> {
  static const _shown = 3;

  late final Stream<List<Review>> _reviews = ReviewService.forMentor(
    widget.userId,
  );
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return StreamBuilder<List<Review>>(
      stream: _reviews,
      builder: (context, snapshot) {
        final reviews = snapshot.data ?? const <Review>[];
        final count = reviews.length;
        final avg = count == 0
            ? 0.0
            : reviews.fold<int>(0, (s, r) => s + r.rating) / count;
        final byStars = List<int>.filled(6, 0);
        for (final r in reviews) {
          if (r.rating >= 1 && r.rating <= 5) byStars[r.rating]++;
        }
        final visible = _showAll ? reviews : reviews.take(_shown).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(
              title: 'Ratings & reviews',
              icon: Icons.star_outline_rounded,
            ),
            const SizedBox(height: 12),
            if (snapshot.hasError)
              Text(
                "Couldn't load ratings.",
                style: text.bodyMedium!.copyWith(color: scheme.error),
              )
            else if (!snapshot.hasData)
              const Center(child: ExpressiveLoadingIndicator(size: 40))
            else if (count == 0)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(
                    AppTheme.cornerExtraLarge,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.star_border_rounded, color: scheme.outline),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'No ratings yet. Mentees rate a session after it ends.',
                        style: text.bodyLarge!.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else ...[
              // Summary card: big average + star breakdown.
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(
                    AppTheme.cornerExtraLarge,
                  ),
                ),
                child: Row(
                  children: [
                    Column(
                      children: [
                        Text(
                          avg.toStringAsFixed(1),
                          style: text.displayMedium!.copyWith(
                            color: scheme.primary,
                          ),
                        ),
                        StarRow(value: avg, size: 18),
                        const SizedBox(height: 4),
                        Text(
                          '$count ${count == 1 ? 'review' : 'reviews'}',
                          style: text.labelMedium!.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      child: Column(
                        children: [
                          for (var s = 5; s >= 1; s--)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 14,
                                    child: Text('$s', style: text.labelMedium),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: LinearProgressIndicator(
                                      value: byStars[s] / count,
                                      minHeight: 8,
                                      borderRadius: BorderRadius.circular(4),
                                      color: Colors.amber,
                                      stopIndicatorColor: Colors.transparent,
                                      backgroundColor:
                                          scheme.surfaceContainerHighest,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  SizedBox(
                                    width: 18,
                                    child: Text(
                                      '${byStars[s]}',
                                      textAlign: TextAlign.end,
                                      style: text.labelSmall,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              for (var i = 0; i < visible.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _ReviewTile(review: visible[i]),
                ),
              if (count > _shown)
                TextButton(
                  onPressed: () => setState(() => _showAll = !_showAll),
                  child: Text(
                    _showAll ? 'Show fewer' : 'Show all $count reviews',
                  ),
                ),
            ],
          ],
        );
      },
    );
  }
}

class _ReviewTile extends StatelessWidget {
  final Review review;
  const _ReviewTile({required this.review});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final r = review;

    return Material(
      color: scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(AppTheme.cornerLargeIncreased),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        // Tap a reviewer to see their profile.
        onTap: () => openProfile(context, r.menteeId),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ShapedAvatar(
                size: 40,
                background: scheme.secondary,
                foreground: scheme.onSecondary,
                initials: _initials(r.menteeName),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            r.menteeName,
                            overflow: TextOverflow.ellipsis,
                            style: text.titleSmall,
                          ),
                        ),
                        StarRow(value: r.rating.toDouble(), size: 16),
                      ],
                    ),
                    Text(
                      [
                        r.skillTitle,
                        if (r.createdAt != null) timeAgo(r.createdAt!),
                      ].join(' • '),
                      style: text.bodySmall!.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    if (r.comment.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(r.comment, style: text.bodyMedium),
                    ],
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

// -----------------------------------------------------------------------------
// Small widgets
// -----------------------------------------------------------------------------

class _Pill extends StatelessWidget {
  final IconData icon;
  final String label;
  const _Pill({required this.icon, required this.label});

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
          Text(label, style: Theme.of(context).textTheme.labelLarge),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String value;
  final String label;
  final Color bg;
  final Color fg;

  const _Stat({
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
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppTheme.cornerExtraLarge),
        ),
        child: Column(
          children: [
            Text(value, style: text.headlineMedium!.copyWith(color: fg)),
            const SizedBox(height: 2),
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

class _Badges extends StatelessWidget {
  final List<String> items;
  final Color bg;
  final Color fg;

  const _Badges({required this.items, required this.bg, required this.fg});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final s in items)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(AppTheme.cornerLarge),
            ),
            child: Text(
              s,
              style: Theme.of(context).textTheme.labelLarge!.copyWith(
                color: fg,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
      ],
    );
  }
}
