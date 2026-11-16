import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fyp1/AuthService.dart';
import 'package:fyp1/UserProfile.dart';
import 'package:fyp1/PrivateInfoService.dart';
import 'package:fyp1/SessionService.dart';
import 'package:fyp1/SessionsScreen.dart';
import 'package:fyp1/HomeScreen.dart';
import 'package:fyp1/ProfileScreen.dart';
import 'package:fyp1/HubScreen.dart';
import 'package:fyp1/AppTheme.dart';
import 'package:fyp1/LoginScreen.dart';
import 'package:fyp1/Expressive.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const MIITMeshApp());
}

class MIITMeshApp extends StatelessWidget {
  const MIITMeshApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MIITMesh',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      home: const AuthWrapper(),
    );
  }
}

/// The only place that decides what a signed-in or signed-out user sees.
/// Login, register and logout just change the auth state; this widget
/// reacts. That way the account-status check can't be bypassed.
class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  static const _loading = Scaffold(
    body: Center(child: ExpressiveLoadingIndicator(contained: true)),
  );

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _loading;
        }
        final user = snapshot.data;
        if (user == null) return const LoginScreen();
        // Keyed by uid so switching accounts starts a fresh profile stream.
        return _SignedInGate(key: ValueKey(user.uid), uid: user.uid);
      },
    );
  }
}

/// Watches `users/{uid}` live, so a suspension takes effect immediately,
/// and provides the profile to every screen through [UserScope].
class _SignedInGate extends StatefulWidget {
  final String uid;
  const _SignedInGate({super.key, required this.uid});

  @override
  State<_SignedInGate> createState() => _SignedInGateState();
}

class _SignedInGateState extends State<_SignedInGate> {
  late final Stream<UserProfile> _profile = FirebaseFirestore.instance
      .collection('users')
      .doc(widget.uid)
      .snapshots()
      .map((doc) {
        // Older accounts still have email / student ID on the public
        // profile: move them to the private document.
        final data = doc.data();
        if (PrivateInfoService.hasLegacyFields(data)) {
          PrivateInfoService.moveToPrivate(doc.id, data!);
        }
        return UserProfile.fromDoc(doc);
      });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<UserProfile>(
      stream: _profile,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            body: StateMessage(
              icon: Icons.wifi_off_rounded,
              title: "Couldn't load your account",
              message: 'Check your internet connection, then log in again.',
              actionLabel: 'Log out',
              onAction: AuthService.logout,
            ),
          );
        }
        if (!snapshot.hasData) return AuthWrapper._loading;

        final profile = snapshot.data!;
        if (profile.isSuspended) return SuspendedScreen(profile: profile);

        // The signed-in app gets its own Navigator, inside UserScope, so
        // every pushed page can read the profile, and suspending or
        // logging out removes all of them at once.
        return UserScope(
          profile: profile,
          child: NavigatorPopHandler(
            onPopWithResult: (_) => _navigatorKey.currentState?.maybePop(),
            child: Navigator(
              key: _navigatorKey,
              onGenerateRoute: (_) =>
                  MaterialPageRoute(builder: (_) => const MainNavigation()),
            ),
          ),
        );
      },
    );
  }

  final _navigatorKey = GlobalKey<NavigatorState>();
}

/// Shown instead of the app while an account is suspended.
class SuspendedScreen extends StatelessWidget {
  final UserProfile profile;
  const SuspendedScreen({super.key, required this.profile});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final reason = profile.statusReason;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Center(
                child: ShapeBox(
                  shape: ExpressiveShapes.sunny,
                  color: scheme.errorContainer,
                  size: 120,
                  child: Icon(
                    Icons.block_rounded,
                    size: 52,
                    color: scheme.onErrorContainer,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Account suspended',
                textAlign: TextAlign.center,
                style: text.headlineMedium,
              ),
              const SizedBox(height: 8),
              Text(
                'An administrator has suspended your account, so you '
                "can't use the app right now.",
                textAlign: TextAlign.center,
                style: text.bodyLarge!.copyWith(color: scheme.onSurfaceVariant),
              ),
              if (reason != null && reason.isNotEmpty) ...[
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(
                      AppTheme.cornerExtraLarge,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Reason', style: text.labelLarge),
                      const SizedBox(height: 4),
                      Text(reason, style: text.bodyLarge),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Text(
                'If you think this is a mistake, contact the faculty '
                'administrator.',
                textAlign: TextAlign.center,
                style: text.bodyMedium!.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              FilledButton.tonalIcon(
                onPressed: AuthService.logout,
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Log out'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  // Tab positions. (Post Skill is now a button on Explore.)
  static const explore = 0;
  static const sessions = 1;
  static const hub = 2;
  static const profile = 3;

  /// The selected tab. Other screens can switch tabs, e.g. tapping a
  /// session notification: `MainNavigation.tab.value = MainNavigation.sessions`.
  static final tab = ValueNotifier<int>(explore);

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  final List<Widget> _screens = const [
    HomeScreen(),
    SessionsScreen(),
    HubScreen(),
    ProfileScreen(),
  ];

  // Pending requests waiting for this user's answer (badge on Sessions).
  Stream<List<Session>>? _asMentor;

  @override
  void initState() {
    super.initState();
    // Each sign-in starts on Explore.
    MainNavigation.tab.value = MainNavigation.explore;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _asMentor ??= SessionService.asMentor(UserScope.of(context).uid);
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: MainNavigation.tab,
      builder: (context, index, _) => Scaffold(
        // IndexedStack keeps each tab's state (scroll position, typed text).
        body: IndexedStack(index: index, children: _screens),
        bottomNavigationBar: StreamBuilder<List<Session>>(
          stream: _asMentor,
          builder: (context, snapshot) {
            final now = DateTime.now();
            final waiting = (snapshot.data ?? const <Session>[])
                .where((s) => s.isPending && s.start.isAfter(now))
                .length;
            return NavigationBar(
              selectedIndex: index,
              onDestinationSelected: (i) => MainNavigation.tab.value = i,
              animationDuration: Motion.spatialDuration,
              destinations: [
                const NavigationDestination(
                  icon: Icon(Icons.explore_outlined),
                  selectedIcon: Icon(Icons.explore),
                  label: 'Explore',
                ),
                NavigationDestination(
                  icon: Badge(
                    isLabelVisible: waiting > 0,
                    label: Text('$waiting'),
                    child: const Icon(Icons.event_note_outlined),
                  ),
                  selectedIcon: Badge(
                    isLabelVisible: waiting > 0,
                    label: Text('$waiting'),
                    child: const Icon(Icons.event_note),
                  ),
                  label: 'Sessions',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.menu_book_outlined),
                  selectedIcon: Icon(Icons.menu_book),
                  label: 'Hub',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.person_outline),
                  selectedIcon: Icon(Icons.person),
                  label: 'Profile',
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
