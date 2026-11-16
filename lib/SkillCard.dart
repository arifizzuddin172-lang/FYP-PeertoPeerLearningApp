import 'package:flutter/material.dart';
import 'package:fyp1/SkillModel.dart';
import 'package:fyp1/AppTheme.dart';
import 'package:fyp1/Expressive.dart';
import 'package:fyp1/SkillDetailScreen.dart';

class SkillCard extends StatelessWidget {
  final SkillModel skill;

  const SkillCard({super.key, required this.skill});

  bool get _hasActivity =>
      skill.sessions > 0 || skill.rating > 0 || skill.ratingCount > 0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final typeColors = SkillTypeColors.of(context);
    final isOffering = skill.type == 'offering';

    final avatar = ShapedAvatar(
      size: 48,
      background: AppTheme.parseHex(
        skill.avatarColor,
        fallback: scheme.primary,
      ),
      initials: skill.avatarInitials,
    );

    return Card(
      // Clips the tap ripple to the card's rounded corners.
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => SkillDetailScreen(skill: skill)),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top row: avatar + name + Offering/Seeking badge
              Row(
                children: [
                  skill.id.isEmpty
                      ? avatar
                      : Hero(tag: 'skill-avatar-${skill.id}', child: avatar),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          skill.studentName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleSmall,
                        ),
                        Text(
                          skill.university,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall!.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  TypeBadge(isOffering: isOffering, colors: typeColors),
                ],
              ),

              const SizedBox(height: 16),

              // Skill title
              Text(
                skill.skillTitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.titleLarge!.copyWith(fontWeight: FontWeight.w800),
              ),

              // Description (hidden when empty)
              if (skill.description.trim().isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  skill.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodyMedium!.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
              ],

              const SizedBox(height: 16),

              // Bottom row: rating + sessions, then category
              Row(
                children: [
                  if (_hasActivity) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            size: 18,
                            color: Colors.amber,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            skill.ratingCount > 0
                                ? '${skill.ratingAvg.toStringAsFixed(1)} '
                                      '(${skill.ratingCount})'
                                : '${skill.rating}',
                            style: text.labelLarge,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${skill.sessions} ${skill.sessions == 1 ? 'session' : 'sessions'}',
                      style: text.bodySmall!.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ] else
                    Text(
                      'No sessions yet',
                      style: text.bodySmall!.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  const Spacer(),
                  if (skill.category.isNotEmpty)
                    Flexible(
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
                          skill.category,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.labelMedium!.copyWith(
                            color: scheme.onSecondaryContainer,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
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

/// "Offering" / "Seeking" pill.
class TypeBadge extends StatelessWidget {
  final bool isOffering;
  final SkillTypeColors colors;

  const TypeBadge({super.key, required this.isOffering, required this.colors});

  @override
  Widget build(BuildContext context) {
    final fg = isOffering
        ? colors.onOfferingContainer
        : colors.onSeekingContainer;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: ShapeDecoration(
        color: isOffering ? colors.offeringContainer : colors.seekingContainer,
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isOffering ? Icons.auto_awesome : Icons.search,
            size: 14,
            color: fg,
          ),
          const SizedBox(width: 4),
          Text(
            isOffering ? 'Offering' : 'Seeking',
            style: Theme.of(context).textTheme.labelMedium!.copyWith(
              color: fg,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
