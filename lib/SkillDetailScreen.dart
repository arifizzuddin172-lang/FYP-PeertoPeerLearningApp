import 'package:flutter/material.dart';
import 'package:fyp1/SkillModel.dart';
import 'package:fyp1/AppTheme.dart';
import 'package:fyp1/Expressive.dart';
import 'package:fyp1/SkillCard.dart';
import 'package:fyp1/RequestSessionScreen.dart';
import 'package:fyp1/UserProfile.dart';
import 'package:fyp1/RateSessionSheet.dart' show StarRow;
import 'package:fyp1/ReviewService.dart';
import 'package:fyp1/ModerationScreen.dart' show ReportButton;
import 'package:fyp1/ModerationService.dart' show ReportType;
import 'package:fyp1/PublicProfileScreen.dart' show openProfile;
import 'package:fyp1/NotificationsScreen.dart' show timeAgo;
import 'package:fyp1/SessionsScreen.dart' show initialsOf;

class SkillDetailScreen extends StatelessWidget {
  final SkillModel skill;

  const SkillDetailScreen({super.key, required this.skill});

  /// "Request session" for offered skills. When a request isn't possible,
  /// the button is disabled and its label says why.
  Widget _requestButton(BuildContext context) {
    final me = UserScope.of(context);

    final String? blockedReason;
    if (me.isAdmin) {
      blockedReason = 'Admins can only view posts';
    } else if (skill.userId == me.uid) {
      blockedReason = 'This is your post';
    } else if (skill.type != 'offering') {
      blockedReason = '${skill.studentName} is looking for help';
    } else if (skill.userId.isEmpty) {
      blockedReason = 'Mentor not available';
    } else if (!me.canContribute) {
      blockedReason = 'Verify your account to request';
    } else {
      blockedReason = null;
    }

    return FilledButton.icon(
      onPressed: blockedReason != null
          ? null
          : () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => RequestSessionScreen(skill: skill),
              ),
            ),
      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(60)),
      icon: Icon(
        blockedReason == null
            ? Icons.event_available_rounded
            : Icons.info_outline_rounded,
      ),
      label: Text(
        blockedReason ?? 'Request session',
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final typeColors = SkillTypeColors.of(context);
    final isOffering = skill.type == 'offering';

    final avatar = ShapedAvatar(
      size: 64,
      background: AppTheme.parseHex(
        skill.avatarColor,
        fallback: scheme.primary,
      ),
      initials: skill.avatarInitials,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Skill details'),
        actions: [
          if (skill.id.isNotEmpty && skill.userId.isNotEmpty)
            ReportButton(
              type: ReportType.skill,
              contentId: skill.id,
              title: skill.skillTitle,
              preview: skill.description,
              ownerId: skill.userId,
              ownerName: skill.studentName,
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Hero card
            Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: scheme.primary,
                borderRadius: BorderRadius.circular(
                  AppTheme.cornerExtraLargeIncreased,
                ),
              ),
              child: Stack(
                children: [
                  Positioned(
                    right: -36,
                    bottom: -36,
                    child: ShapeBox(
                      shape: ExpressiveShapes.sunny,
                      color: scheme.onPrimary.withAlpha(24),
                      size: 160,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TypeBadge(isOffering: isOffering, colors: typeColors),
                        const SizedBox(height: 16),
                        Text(
                          skill.skillTitle,
                          style: text.displaySmall!.copyWith(
                            color: scheme.onPrimary,
                            height: 1.1,
                          ),
                        ),
                        if (skill.category.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            skill.category,
                            style: text.titleMedium!.copyWith(
                              color: scheme.onPrimary.withAlpha(210),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Student info — tap to open their profile.
            Card(
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: skill.userId.isEmpty
                    ? null
                    : () => openProfile(context, skill.userId),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: [
                      skill.id.isEmpty
                          ? avatar
                          : Hero(
                              tag: 'skill-avatar-${skill.id}',
                              child: avatar,
                            ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(skill.studentName, style: text.titleLarge),
                            Text(
                              skill.university,
                              style: text.bodyMedium!.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 6),
                            StarRow(value: skill.ratingAvg, size: 20),
                          ],
                        ),
                      ),
                      if (skill.userId.isNotEmpty)
                        Column(
                          children: [
                            Icon(
                              Icons.person_search_outlined,
                              color: scheme.primary,
                            ),
                            Text(
                              'Profile',
                              style: text.labelSmall!.copyWith(
                                color: scheme.primary,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Stats row — each tile a different tonal colour
            Row(
              children: [
                _StatTile(
                  icon: Icons.people_outline,
                  label: 'Sessions',
                  value: '${skill.sessions}',
                  background: scheme.primaryContainer,
                  foreground: scheme.onPrimaryContainer,
                ),
                const SizedBox(width: 8),
                _StatTile(
                  icon: Icons.star_outline_rounded,
                  label: 'Rating',
                  value: skill.ratingCount == 0 && skill.rating == 0
                      ? '–'
                      : skill.ratingAvg.toStringAsFixed(1),
                  background: scheme.secondaryContainer,
                  foreground: scheme.onSecondaryContainer,
                ),
                const SizedBox(width: 8),
                _StatTile(
                  icon: Icons.rate_review_outlined,
                  label: skill.ratingCount == 1 ? 'Review' : 'Reviews',
                  value: '${skill.ratingCount}',
                  background: scheme.tertiaryContainer,
                  foreground: scheme.onTertiaryContainer,
                ),
              ],
            ),

            const SizedBox(height: 28),

            // Description
            const SectionHeader(
              title: 'About this skill',
              icon: Icons.notes_rounded,
            ),
            const SizedBox(height: 12),
            Text(
              skill.description.trim().isEmpty
                  ? 'No description provided.'
                  : skill.description,
              style: text.bodyLarge!.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.6,
              ),
            ),

            if (skill.id.isNotEmpty) ...[
              const SizedBox(height: 28),
              _ReviewsSection(skillId: skill.id),
            ],
          ],
        ),
      ),

      // Actions pinned to the bottom, always within thumb reach.
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Row(
          children: [
            IconButton.filledTonal(
              tooltip: 'Save for later',
              iconSize: 26,
              style: IconButton.styleFrom(minimumSize: const Size(60, 60)),
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Saved to your wishlist! 📌')),
                );
              },
              icon: const Icon(Icons.bookmark_outline),
            ),
            const SizedBox(width: 12),
            Expanded(child: _requestButton(context)),
          ],
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color background;
  final Color foreground;

  const _StatTile({
    required this.icon,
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
            Icon(icon, color: foreground, size: 22),
            const SizedBox(height: 8),
            Text(
              value,
              style: text.headlineSmall!.copyWith(
                color: foreground,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(label, style: text.labelMedium!.copyWith(color: foreground)),
          ],
        ),
      ),
    );
  }
}

/// Reviews from mentees who had a session for this skill (function 11).
class _ReviewsSection extends StatefulWidget {
  final String skillId;
  const _ReviewsSection({required this.skillId});

  @override
  State<_ReviewsSection> createState() => _ReviewsSectionState();
}

class _ReviewsSectionState extends State<_ReviewsSection> {
  late final Stream<List<Review>> _reviews = ReviewService.forSkill(
    widget.skillId,
  );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return StreamBuilder<List<Review>>(
      stream: _reviews,
      builder: (context, snapshot) {
        final reviews = snapshot.data ?? const <Review>[];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(
              title: 'Reviews',
              icon: Icons.rate_review_outlined,
            ),
            const SizedBox(height: 12),
            if (snapshot.hasError)
              Text(
                "Couldn't load reviews.",
                style: text.bodyMedium!.copyWith(color: scheme.error),
              )
            else if (!snapshot.hasData)
              const Center(child: ExpressiveLoadingIndicator(size: 40))
            else if (reviews.isEmpty)
              Text(
                'No reviews yet. Students can rate a session after it ends.',
                style: text.bodyLarge!.copyWith(color: scheme.onSurfaceVariant),
              )
            else
              for (var i = 0; i < reviews.length; i++)
                SegmentedListTile(
                  index: i,
                  count: reviews.length,
                  leading: ShapedAvatar(
                    size: 40,
                    background: scheme.secondary,
                    foreground: scheme.onSecondary,
                    initials: initialsOf(reviews[i].menteeName),
                  ),
                  title: reviews[i].menteeName,
                  subtitle: [
                    '${'★' * reviews[i].rating}'
                        '${'☆' * (5 - reviews[i].rating)}'
                        '${reviews[i].createdAt == null ? '' : '  •  ${timeAgo(reviews[i].createdAt!)}'}',
                    if (reviews[i].comment.isNotEmpty) reviews[i].comment,
                  ].join('\n'),
                  onTap: () => openProfile(context, reviews[i].menteeId),
                ),
          ],
        );
      },
    );
  }
}
