import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'firebase_options.dart';
import 'providers/app_providers.dart';
import 'screens/auth_screen.dart';
import 'screens/invite_gate_screen.dart';
import 'screens/main_shell.dart';
import 'theme/app_theme.dart';
import 'widgets/leetcode_card.dart';
import 'widgets/nothing_primitives.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  var firebaseReady = false;
  String? initError;

  try {
    final options = DefaultFirebaseOptions.currentPlatform;
    if (!options.apiKey.startsWith('REPLACE_WITH_')) {
      await Firebase.initializeApp(options: options);
      firebaseReady = true;
    }
  } catch (e) {
    initError = e.toString();
  }

  runApp(
    ProviderScope(
      child: LeetTrackApp(
        firebaseReady: firebaseReady,
        initError: initError,
      ),
    ),
  );
}

class LeetTrackApp extends ConsumerWidget {
  const LeetTrackApp({
    super.key,
    required this.firebaseReady,
    this.initError,
  });

  final bool firebaseReady;
  final String? initError;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp(
      title: 'LeetTrack',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeAnimationDuration: const Duration(milliseconds: 360),
      themeAnimationCurve: Curves.easeOutCubic,
      home: firebaseReady
          ? const _AuthGate()
          : _FirebaseSetupScreen(error: initError),
    );
  }
}

class _AuthGate extends ConsumerWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authAsync = ref.watch(authStateProvider);
    return authAsync.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (err, _) => Scaffold(
        body: Center(
          child: Text(
            'Auth Error: $err',
            style: const TextStyle(color: AppColors.dangerRed),
          ),
        ),
      ),
      data: (user) {
        if (user == null) return const AuthScreen();
        final profileAsync = ref.watch(currentUserProfileProvider);
        final cohortAsync = ref.watch(cohortConfigProvider);
        final cohort = cohortAsync.valueOrNull;

        return profileAsync.when(
          loading: () => const Scaffold(
            body: SafeArea(child: LeetCodeLoadingSkeleton(itemCount: 4)),
          ),
          error: (err, _) => _ProfileErrorScreen(
            error: err.toString(),
            onRetry: () => ref.invalidate(currentUserProfileProvider),
            onSignOut: () => ref.read(firebaseServiceProvider).signOut(),
          ),
          data: (profile) {
            final isAdmin = profile?.isAdmin ?? false;
            if (!isAdmin &&
                cohort != null &&
                !cohort.isEmailAllowed(user.email)) {
              return _AccessRestrictedScreen(
                email: user.email ?? '',
                onSignOut: () => ref.read(firebaseServiceProvider).signOut(),
              );
            }
            return AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              switchInCurve: Curves.easeOutCubic,
              child: profile == null
                  ? InviteGateScreen(firebaseUser: user)
                  : const MainShell(),
            );
          },
        );
      },
    );
  }
}

class _AccessRestrictedScreen extends StatelessWidget {
  const _AccessRestrictedScreen({
    required this.email,
    required this.onSignOut,
  });

  final String email;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    return Scaffold(
      backgroundColor: n.canvas,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: NothingCard(
                padding: const EdgeInsets.all(24),
                showDotGrid: true,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 9,
                          height: 9,
                          decoration: const BoxDecoration(
                            color: AppColors.nothingRed,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'ACCESS RESTRICTED',
                          style: AppTheme.pixelDisplay(
                            color: n.textPrimary,
                            fontSize: 18,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (email.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          email.toUpperCase(),
                          style: AppTheme.mono(
                            color: AppColors.nothingRed,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    Text(
                      'This cohort only permits login from admin-approved email addresses. Ask your cohort admin to add your email in Admin -> Email Access Control.',
                      style: TextStyle(
                        color: n.textSecondary,
                        fontSize: 13.5,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 20),
                    NothingPillButton(
                      label: 'SWITCH GOOGLE ACCOUNT',
                      icon: Icons.logout_rounded,
                      variant: NothingPillVariant.primary,
                      onPressed: onSignOut,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileErrorScreen extends StatelessWidget {
  const _ProfileErrorScreen({
    required this.error,
    required this.onRetry,
    required this.onSignOut,
  });

  final String error;
  final VoidCallback onRetry;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    final isPermDenied = error.contains('permission-denied');
    return Scaffold(
      backgroundColor: n.canvas,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: LeetCodeCard(
                padding: const EdgeInsets.all(22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.lock_outline_rounded,
                          color: AppColors.dangerRed,
                          size: 24,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            isPermDenied
                                ? 'FIRESTORE RULES REQUIRED'
                                : 'PROFILE LOAD ERROR',
                            style: AppTheme.pixelDisplay(
                              color: n.textPrimary,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      isPermDenied
                          ? 'You signed in with Google, but Firestore denied access. Publish the rules from `firestore.rules` in Firebase Console → Firestore Database → Rules, then tap Retry.'
                          : error,
                      style: TextStyle(
                        color: n.textSecondary,
                        fontSize: 13.5,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: onRetry,
                            icon: const Icon(Icons.refresh_rounded, size: 17),
                            label: const Text('RETRY'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        OutlinedButton.icon(
                          onPressed: onSignOut,
                          icon: const Icon(Icons.logout_rounded, size: 17),
                          label: const Text('SIGN OUT'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FirebaseSetupScreen extends StatelessWidget {
  const _FirebaseSetupScreen({this.error});

  final String? error;

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    return Scaffold(
      backgroundColor: n.canvas,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: LeetCodeCard(
                padding: const EdgeInsets.all(22),
                showDotMatrix: true,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.cloud_off_rounded,
                          color: n.accent,
                          size: 26,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Firebase Setup Required',
                            style: AppTheme.pixelDisplay(
                              color: n.textPrimary,
                              fontSize: 17,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      error ??
                          'Run `flutterfire configure` in the project root to generate your Firebase configuration in `lib/firebase_options.dart`, then initialize `app_config/cohort` in Firestore.',
                      style: TextStyle(
                        color: n.textSecondary,
                        fontSize: 13.5,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
