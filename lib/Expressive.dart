import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Shared Material 3 Expressive building blocks: motion tokens, the shape
/// library, a shape-morphing loading indicator and a few common widgets.

// -----------------------------------------------------------------------------
// Motion (cubic approximations of the M3 Expressive spring tokens)
// -----------------------------------------------------------------------------
class Motion {
  /// Spatial = movement / size / shape. Slight overshoot, like a spring.
  static const Curve spatialFast = Cubic(0.42, 1.67, 0.21, 0.90);
  static const Curve spatial = Cubic(0.38, 1.21, 0.22, 1.00);
  static const Duration spatialFastDuration = Duration(milliseconds: 350);
  static const Duration spatialDuration = Duration(milliseconds: 500);

  /// Effects = colour / opacity. No overshoot.
  static const Curve effectsFast = Cubic(0.31, 0.94, 0.34, 1.00);
  static const Duration effectsFastDuration = Duration(milliseconds: 150);
}

// -----------------------------------------------------------------------------
// Shape library
// -----------------------------------------------------------------------------
class ExpressiveShapes {
  /// Scalloped "cookie" shape, used for avatars.
  static const StarBorder cookie = StarBorder(
    points: 9,
    innerRadiusRatio: 0.84,
    pointRounding: 0.5,
    valleyRounding: 0.5,
  );

  /// Soft four-petal "clover" shape.
  static const StarBorder clover = StarBorder(
    points: 4,
    innerRadiusRatio: 0.55,
    pointRounding: 0.6,
    valleyRounding: 0.4,
  );

  /// Rounded "sunny" burst, used for decorative backgrounds.
  static const StarBorder sunny = StarBorder(
    points: 8,
    innerRadiusRatio: 0.78,
    pointRounding: 0.5,
    valleyRounding: 0.5,
  );

  /// Soft square ("squircle"-like).
  static final RoundedSuperellipseBorder softSquare = RoundedSuperellipseBorder(
    borderRadius: BorderRadius.circular(28),
  );
}

/// A filled shape, e.g. a decorative blob or an icon background.
class ShapeBox extends StatelessWidget {
  final ShapeBorder shape;
  final Color color;
  final double size;
  final Widget? child;

  const ShapeBox({
    super.key,
    required this.shape,
    required this.color,
    required this.size,
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: ShapeDecoration(shape: shape, color: color),
      child: child,
    );
  }
}

/// Avatar clipped to an expressive shape (cookie by default).
class ShapedAvatar extends StatelessWidget {
  final double size;
  final Color background;
  final Color foreground;
  final String initials;
  final ImageProvider? image;
  final ShapeBorder shape;

  const ShapedAvatar({
    super.key,
    required this.size,
    required this.background,
    required this.initials,
    this.foreground = Colors.white,
    this.image,
    this.shape = ExpressiveShapes.cookie,
  });

  @override
  Widget build(BuildContext context) {
    return ClipPath(
      clipper: ShapeBorderClipper(shape: shape),
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: background,
          image: image == null
              ? null
              : DecorationImage(image: image!, fit: BoxFit.cover),
        ),
        child: image == null
            ? Text(
                initials,
                style: TextStyle(
                  color: foreground,
                  fontWeight: FontWeight.w800,
                  fontSize: size * 0.32,
                ),
              )
            : null,
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Loading indicator
// -----------------------------------------------------------------------------

/// M3 Expressive-style loading indicator: a rotating shape that morphs
/// between a scalloped cookie and a pointier burst.
class ExpressiveLoadingIndicator extends StatefulWidget {
  final double size;
  final Color? color;
  final bool contained;

  const ExpressiveLoadingIndicator({
    super.key,
    this.size = 48,
    this.color,
    this.contained = false,
  });

  @override
  State<ExpressiveLoadingIndicator> createState() =>
      _ExpressiveLoadingIndicatorState();
}

class _ExpressiveLoadingIndicatorState extends State<ExpressiveLoadingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat();

  static const _a = StarBorder(
    points: 8,
    innerRadiusRatio: 0.88,
    pointRounding: 0.5,
    valleyRounding: 0.5,
  );
  static const _b = StarBorder(
    points: 8,
    innerRadiusRatio: 0.6,
    pointRounding: 0.4,
    valleyRounding: 0.3,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color =
        widget.color ??
        (widget.contained ? scheme.onPrimaryContainer : scheme.primary);
    final inner = widget.size * 0.76;

    final indicator = AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        // Morph a -> b -> a once per turn, with a springy ease.
        final morph = Curves.easeInOutCubic.transform(
          t < 0.5 ? t * 2 : (1 - t) * 2,
        );
        return Transform.rotate(
          angle: t * 2 * math.pi,
          child: ShapeBox(
            shape: ShapeBorder.lerp(_a, _b, morph) ?? _a,
            color: color,
            size: inner,
          ),
        );
      },
    );

    return Semantics(
      label: 'Loading',
      child: SizedBox.square(
        dimension: widget.size,
        child: widget.contained
            ? DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Center(child: indicator),
              )
            : Center(child: indicator),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Common widgets
// -----------------------------------------------------------------------------

/// Empty / error state with a big expressive shape behind the icon.
class StateMessage extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const StateMessage({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ShapeBox(
              shape: ExpressiveShapes.sunny,
              color: scheme.tertiaryContainer,
              size: 112,
              child: Icon(icon, size: 48, color: scheme.onTertiaryContainer),
            ),
            const SizedBox(height: 20),
            Text(title, textAlign: TextAlign.center, style: text.headlineSmall),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: text.bodyLarge!.copyWith(color: scheme.onSurfaceVariant),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 20),
              FilledButton.tonal(
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Section heading with an icon in a small tonal shape.
class SectionHeader extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color? container;
  final Color? onContainer;

  const SectionHeader({
    super.key,
    required this.title,
    required this.icon,
    this.container,
    this.onContainer,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        ShapeBox(
          shape: ExpressiveShapes.clover,
          color: container ?? scheme.secondaryContainer,
          size: 36,
          child: Icon(
            icon,
            size: 18,
            color: onContainer ?? scheme.onSecondaryContainer,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
      ],
    );
  }
}

/// Item in an M3 Expressive segmented list: items sit 2px apart, the
/// outer corners of the group are large and the inner ones small.
class SegmentedListTile extends StatelessWidget {
  final int index;
  final int count;
  final Widget leading;
  final String title;
  final String subtitle;

  /// Optional tap action, e.g. open a profile.
  final VoidCallback? onTap;

  const SegmentedListTile({
    super.key,
    required this.index,
    required this.count,
    required this.leading,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    const big = Radius.circular(24);
    const small = Radius.circular(6);
    final first = index == 0;
    final last = index == count - 1;
    final radius = BorderRadius.vertical(
      top: first ? big : small,
      bottom: last ? big : small,
    );

    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 2),
      child: Material(
        color: scheme.surfaceContainer,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                leading,
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: text.titleSmall),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: text.bodyMedium!.copyWith(
                          color: scheme.onSurfaceVariant,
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
    );
  }
}

/// Explains that the account is waiting for admin verification.
/// Shown on screens where pending users can look but not post.
class PendingVerificationBanner extends StatelessWidget {
  /// Optional extra line, e.g. what this screen will allow once verified.
  final String? detail;

  const PendingVerificationBanner({super.key, this.detail});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ShapeBox(
            shape: ExpressiveShapes.cookie,
            color: scheme.tertiary,
            size: 40,
            child: Icon(
              Icons.hourglass_top_rounded,
              size: 20,
              color: scheme.onTertiary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Waiting for verification',
                  style: text.titleSmall!.copyWith(
                    color: scheme.onTertiaryContainer,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  detail ??
                      'An admin will check your student details soon. Until '
                          "then you can browse, but you can't post or request "
                          'sessions.',
                  style: text.bodyMedium!.copyWith(
                    color: scheme.onTertiaryContainer,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Big, colourful collapsing header used by the main tabs (Sessions,
/// Learning hub, My profile).
///
/// Expanded: a tonal panel with rounded bottom corners, decorative shapes,
/// a shaped icon, a large title and a subtitle. As the page scrolls it
/// shrinks into a slim bar showing just the title.
class HeroSliverAppBar extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData icon;
  final List<Widget>? actions;

  /// Panel colour and the text/icon colour on it. Defaults to the primary
  /// container pair.
  final Color? background;
  final Color? foreground;

  /// Bottom corner radius when fully expanded.
  static const double _corner = 40;

  /// Height of the expanded panel, not counting the status bar.
  static const double expandedHeight = 212;

  const HeroSliverAppBar({
    super.key,
    required this.title,
    this.subtitle,
    required this.icon,
    this.actions,
    this.background,
    this.foreground,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final bg = background ?? scheme.primaryContainer;
    final fg = foreground ?? scheme.onPrimaryContainer;

    return SliverAppBar(
      pinned: true,
      expandedHeight: expandedHeight,
      // Same as the page, so the panel's rounded corners blend in. The panel
      // itself paints the collapsed bar colour.
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      automaticallyImplyLeading: false,
      foregroundColor: fg,
      actions: actions,
      flexibleSpace: LayoutBuilder(
        builder: (context, c) {
          final top = MediaQuery.paddingOf(context).top;
          final minH = kToolbarHeight + top;
          final maxH = expandedHeight + top;
          // 1 = fully expanded, 0 = collapsed.
          final t = ((c.maxHeight - minH) / (maxH - minH)).clamp(0.0, 1.0);
          final bigOpacity = Curves.easeIn.transform(t);
          final smallOpacity = (1 - t * 2.5).clamp(0.0, 1.0);

          return Stack(
            fit: StackFit.expand,
            children: [
              // Coloured panel; its corners round off as it expands.
              DecoratedBox(
                decoration: BoxDecoration(
                  color: Color.lerp(scheme.surfaceContainer, bg, t),
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(_corner * t),
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(_corner * t),
                  ),
                  child: Opacity(
                    opacity: t,
                    child: Stack(
                      children: [
                        Positioned(
                          right: -36,
                          top: top - 30,
                          child: ShapeBox(
                            shape: ExpressiveShapes.sunny,
                            color: fg.withAlpha(22),
                            size: 180,
                          ),
                        ),
                        Positioned(
                          right: 110,
                          bottom: -34,
                          child: ShapeBox(
                            shape: ExpressiveShapes.clover,
                            color: fg.withAlpha(16),
                            size: 96,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Expanded content: icon, big title, subtitle.
              Positioned(
                left: 20,
                right: 20,
                bottom: 24,
                child: IgnorePointer(
                  child: Opacity(
                    opacity: bigOpacity,
                    child: Transform.translate(
                      offset: Offset(0, 16 * (1 - t)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ShapeBox(
                            shape: ExpressiveShapes.cookie,
                            color: scheme.surface.withAlpha(200),
                            size: 52,
                            child: Icon(icon, color: fg, size: 26),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.displaySmall!.copyWith(
                              color: fg,
                              height: 1.0,
                            ),
                          ),
                          if (subtitle != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              subtitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodyLarge!.copyWith(
                                color: fg.withAlpha(215),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // Collapsed: small title in the toolbar.
              Positioned(
                left: 20,
                right: 96,
                top: top,
                height: kToolbarHeight,
                child: IgnorePointer(
                  child: Opacity(
                    opacity: smallOpacity,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleLarge!.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
