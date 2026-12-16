import 'package:flutter/material.dart';
import 'package:fyp1/Expressive.dart';

/// Expressive filter chip: morphs from a rounded rectangle to a full pill
/// with a springy motion when selected.
class CategoryChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const CategoryChip({
    super.key,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(isSelected ? 20 : 12);

    return Semantics(
      selected: isSelected,
      button: true,
      child: AnimatedContainer(
        duration: Motion.spatialFastDuration,
        curve: Motion.spatialFast,
        decoration: BoxDecoration(
          color: isSelected ? scheme.primary : scheme.surfaceContainerHigh,
          borderRadius: radius,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedSize(
                    duration: Motion.spatialFastDuration,
                    curve: Motion.spatialFast,
                    child: isSelected
                        ? Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Icon(
                              Icons.check_rounded,
                              size: 18,
                              color: scheme.onPrimary,
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                  Text(
                    label,
                    style: Theme.of(context).textTheme.labelLarge!.copyWith(
                      fontWeight: isSelected
                          ? FontWeight.w800
                          : FontWeight.w600,
                      color: isSelected
                          ? scheme.onPrimary
                          : scheme.onSurfaceVariant,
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
