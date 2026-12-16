import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fyp1/SkillModel.dart';
import 'package:fyp1/SkillCategory.dart';
import 'package:fyp1/AppTheme.dart';
import 'package:fyp1/Expressive.dart';
import 'package:fyp1/SkillCard.dart';
import 'package:fyp1/CategoryChip.dart';
import 'package:fyp1/SkillService.dart';
import 'package:fyp1/NotificationsScreen.dart';
import 'package:fyp1/UserProfile.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const String _offering = 'offering';
  static const String _seeking = 'seeking';
  static const String _all = 'All';

  /// Filter chips: "All" + the same categories offered on Post Skill.
  static final List<String> _filterCategories = [
    _all,
    ...skillCategories.map((c) => c.name),
  ];

  final TextEditingController _searchController = TextEditingController();

  // Kept in state so typing in the search bar does not re-subscribe
  // to the stream (which made the loading spinner flash).
  late Stream<List<Map<String, dynamic>>> _skillsStream;

  String _selectedCategory = _all;
  String? _selectedType; // null = show both Offering and Seeking
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _skillsStream = SkillService.getSkillsStream();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Actions
  // ---------------------------------------------------------------------------

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _selectedCategory = _all;
      _selectedType = null;
      _searchQuery = '';
    });
  }

  void _retry() {
    setState(() => _skillsStream = SkillService.getSkillsStream());
  }

  // ---------------------------------------------------------------------------
  // Data helpers
  // ---------------------------------------------------------------------------

  List<Map<String, dynamic>> _applyFilters(List<Map<String, dynamic>> skills) {
    final query = _searchQuery.trim().toLowerCase();
    final category = _selectedCategory.toLowerCase();

    return skills.where((s) {
      // Case-insensitive, so older posts saved as e.g. "Graphic design"
      // still match the "Graphic Design" chip.
      final matchesCategory =
          _selectedCategory == _all ||
          (s['category'] as String? ?? '').trim().toLowerCase() == category;
      final matchesType = _selectedType == null || s['type'] == _selectedType;
      final matchesSearch =
          query.isEmpty ||
          (s['skillTitle'] as String? ?? '').toLowerCase().contains(query) ||
          (s['studentName'] as String? ?? '').toLowerCase().contains(query) ||
          (s['description'] as String? ?? '').toLowerCase().contains(query);
      return matchesCategory && matchesType && matchesSearch;
    }).toList();
  }

  SkillModel _toSkillModel(Map<String, dynamic> data) {
    return SkillModel(
      id: data['id'] ?? '',
      userId: data['userId'] ?? '',
      studentName: data['studentName'] ?? '',
      university: data['university'] ?? '',
      avatarInitials: data['avatarInitials'] ?? 'ME',
      avatarColor: data['avatarColor'] ?? '#4F46E5',
      skillTitle: data['skillTitle'] ?? '',
      description: data['description'] ?? '',
      category: data['category'] ?? '',
      type: data['type'] ?? 'offering',
      // `as num?` so a value like 4.5 does not crash the cast to int.
      rating: (data['rating'] as num?)?.toInt() ?? 0,
      sessions: (data['sessions'] as num?)?.toInt() ?? 0,
      ratingCount: (data['ratingCount'] as num?)?.toInt() ?? 0,
      ratingSum: (data['ratingSum'] as num?)?.toDouble() ?? 0,
    );
  }

  bool get _hasActiveFilters =>
      _selectedCategory != _all ||
      _selectedType != null ||
      _searchQuery.trim().isNotEmpty;

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final statusBarHeight = MediaQuery.of(context).padding.top;
    final overlay =
        ThemeData.estimateBrightnessForColor(scheme.primary) == Brightness.dark
        ? SystemUiOverlayStyle.light
        : SystemUiOverlayStyle.dark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlay,
      child: Scaffold(
        // Post Skill moved here from the bottom bar (now Explore, Sessions,
        // Hub, Profile). Admins can only view skills, not post them.
        floatingActionButton: UserScope.of(context).isAdmin
            ? null
            : FloatingActionButton.extended(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const PostSkillScreen()),
                ),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Post skill'),
              ),
        body: Column(
          children: [
            // Same colour as the header, so the status bar blends in
            // and stays readable when the list scrolls.
            Container(height: statusBarHeight, color: scheme.primary),
            Expanded(
              child: StreamBuilder<List<Map<String, dynamic>>>(
                stream: _skillsStream,
                builder: (context, snapshot) {
                  final allSkills = snapshot.data ?? <Map<String, dynamic>>[];
                  final filtered = _applyFilters(allSkills);

                  return CustomScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    slivers: [
                      SliverToBoxAdapter(child: _buildHeader(context)),
                      if (UserScope.of(context).isPending)
                        const SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(16, 16, 16, 0),
                            child: PendingVerificationBanner(),
                          ),
                        ),
                      SliverPersistentHeader(
                        pinned: true,
                        delegate: _PinnedBarDelegate(
                          height: 60,
                          child: _buildCategoryBar(),
                        ),
                      ),
                      ..._buildResultSlivers(snapshot, allSkills, filtered),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: scheme.primary,
        borderRadius: const BorderRadius.vertical(
          bottom: Radius.circular(AppTheme.cornerExtraExtraLarge),
        ),
      ),
      child: Stack(
        children: [
          // Decorative expressive shapes
          Positioned(
            top: -40,
            right: -30,
            child: ShapeBox(
              shape: ExpressiveShapes.sunny,
              color: scheme.onPrimary.withAlpha(22),
              size: 170,
            ),
          ),
          Positioned(
            bottom: 70,
            right: 90,
            child: ShapeBox(
              shape: ExpressiveShapes.clover,
              color: scheme.onPrimary.withAlpha(16),
              size: 56,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const UniklLogo(width: 150),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'UniKL Peer Learning',
                        style: text.titleMedium!.copyWith(
                          color: scheme.onPrimary.withAlpha(230),
                        ),
                      ),
                    ),
                    NotificationBell(color: scheme.onPrimary),
                  ],
                ),
                const SizedBox(height: 20),
                Text(
                  'What do you want\nto learn today?',
                  style: text.headlineLarge!.copyWith(
                    color: scheme.onPrimary,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 20),
                _buildSearchBar(context),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return SearchBar(
      controller: _searchController,
      hintText: 'Search skills or students',
      backgroundColor: WidgetStatePropertyAll(scheme.surfaceContainerLowest),
      onChanged: (value) => setState(() => _searchQuery = value),
      textInputAction: TextInputAction.search,
      leading: Icon(Icons.search, color: scheme.onSurfaceVariant),
      trailing: [
        if (_searchQuery.isNotEmpty)
          IconButton(
            tooltip: 'Clear search',
            icon: const Icon(Icons.close),
            onPressed: () {
              _searchController.clear();
              setState(() => _searchQuery = '');
            },
          ),
      ],
    );
  }

  Widget _buildCategoryBar() {
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      itemCount: _filterCategories.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (context, index) {
        final category = _filterCategories[index];
        return CategoryChip(
          label: category,
          isSelected: _selectedCategory == category,
          onTap: () => setState(() => _selectedCategory = category),
        );
      },
    );
  }

  Widget _buildResultsBar(int count) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 16, 12),
      child: Row(
        children: [
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '$count',
                    style: text.headlineSmall!.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  TextSpan(
                    text: count == 1 ? ' skill' : ' skills',
                    style: text.titleSmall!.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Offering / Seeking filter. Tap to filter, tap again to show both.
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(
                value: _offering,
                label: Text('Offering'),
                icon: Icon(Icons.auto_awesome, size: 16),
              ),
              ButtonSegment(
                value: _seeking,
                label: Text('Seeking'),
                icon: Icon(Icons.search, size: 16),
              ),
            ],
            selected: {?_selectedType},
            emptySelectionAllowed: true,
            showSelectedIcon: false,
            onSelectionChanged: (selection) => setState(
              () => _selectedType = selection.isEmpty ? null : selection.first,
            ),
            style: const ButtonStyle(
              visualDensity: VisualDensity.compact,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildResultSlivers(
    AsyncSnapshot<List<Map<String, dynamic>>> snapshot,
    List<Map<String, dynamic>> allSkills,
    List<Map<String, dynamic>> filtered,
  ) {
    // Error or still loading
    if (!snapshot.hasData) {
      if (snapshot.hasError) {
        return [
          SliverFillRemaining(
            hasScrollBody: false,
            child: StateMessage(
              icon: Icons.wifi_off_rounded,
              title: "Couldn't load skills",
              message: 'Check your internet connection and try again.',
              actionLabel: 'Try again',
              onAction: _retry,
            ),
          ),
        ];
      }
      return const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: ExpressiveLoadingIndicator()),
        ),
      ];
    }

    // Nothing posted yet
    if (allSkills.isEmpty) {
      return const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: StateMessage(
            icon: Icons.lightbulb_outline,
            title: 'No skills posted yet',
            message:
                'Be the first. Tap Post Skill to offer something you know or ask for help.',
          ),
        ),
      ];
    }

    final slivers = <Widget>[
      SliverToBoxAdapter(child: _buildResultsBar(filtered.length)),
    ];

    // Filters / search returned nothing
    if (filtered.isEmpty) {
      slivers.add(
        SliverFillRemaining(
          hasScrollBody: false,
          child: StateMessage(
            icon: Icons.search_off,
            title: 'No matching skills',
            message: 'Try another keyword, or remove a filter.',
            actionLabel: _hasActiveFilters ? 'Clear filters' : null,
            onAction: _hasActiveFilters ? _clearFilters : null,
          ),
        ),
      );
      return slivers;
    }

    slivers.add(
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
        sliver: SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SkillCard(skill: _toSkillModel(filtered[index])),
            ),
            childCount: filtered.length,
          ),
        ),
      ),
    );
    return slivers;
  }
}

// -----------------------------------------------------------------------------
// Small widgets
// -----------------------------------------------------------------------------

/// Keeps the category chips visible while the list scrolls.
class _PinnedBarDelegate extends SliverPersistentHeaderDelegate {
  final double height;
  final Widget child;

  _PinnedBarDelegate({required this.height, required this.child});

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final scheme = Theme.of(context).colorScheme;
    // Tonal surface instead of a shadow once content scrolls underneath.
    return AnimatedContainer(
      duration: Motion.effectsFastDuration,
      curve: Motion.effectsFast,
      height: height,
      color: overlapsContent || shrinkOffset > 0
          ? scheme.surfaceContainer
          : scheme.surface,
      child: child,
    );
  }

  @override
  bool shouldRebuild(covariant _PinnedBarDelegate oldDelegate) => true;
}

// -----------------------------------------------------------------------------
// UniKL logo
// -----------------------------------------------------------------------------

/// UniKL logo on a white rounded tile, used on the Home header and Login.
///
/// The image file (1920x1080) has a lot of empty space around the actual
/// logo, so it is cropped to the logo itself. [width] is the width of the
/// visible logo; the tile adds [padding] around it.
class UniklLogo extends StatelessWidget {
  final double width;
  final double radius;
  final EdgeInsets padding;
  final String assetPath;

  // Part of the image the logo occupies (measured from unikl20.png).
  static const double _widthFactor = 0.62;
  static const double _heightFactor = 0.46;
  static const Alignment _logoAlignment = Alignment(-0.34, 0);

  const UniklLogo({
    super.key,
    this.width = 220,
    this.radius = 20,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    this.assetPath = 'assets/images/unikl20.png',
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        // White in both themes so the logo's dark lettering stays readable.
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: ClipRect(
        child: Align(
          alignment: _logoAlignment,
          widthFactor: _widthFactor,
          heightFactor: _heightFactor,
          child: Image.asset(
            assetPath,
            width: width / _widthFactor,
            fit: BoxFit.contain,
            semanticLabel: 'Universiti Kuala Lumpur logo',
            // Shown if the asset path or pubspec.yaml entry is wrong.
            errorBuilder: (context, error, stackTrace) => SizedBox(
              width: width / _widthFactor,
              height: width / _widthFactor * 9 / 16,
              child: Center(
                child: Text(
                  'UniKL',
                  style: TextStyle(
                    color: const Color(0xFF0F2A5C),
                    fontSize: width * 0.2,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
