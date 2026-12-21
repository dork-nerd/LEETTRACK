import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_providers.dart';
import '../services/firebase_service.dart';
import '../theme/app_theme.dart';
import '../widgets/nothing_primitives.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  bool _loading = false;

  Future<void> _signInWithGoogle() async {
    setState(() => _loading = true);
    try {
      await ref.read(firebaseServiceProvider).signInWithGoogle();
    } on LeetTrackException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Google Sign-In failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    return Scaffold(
      backgroundColor: n.canvas,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: SizedBox(
                      width: 112,
                      height: 112,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          ClipOval(
                            child: CustomPaint(
                              size: const Size(112, 112),
                              painter: CornerDotGridPainter(
                                dotColor: n.textMuted.withValues(alpha: 0.35),
                                spacing: 10,
                                radius: 1.1,
                                cornerOnly: false,
                              ),
                            ),
                          ),
                          Container(
                            width: 72,
                            height: 72,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: n.card,
                              border: Border.all(color: n.border, width: 1),
                            ),
                            child: const Center(
                              child: LeetCodeRedLogo(size: 40),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  Text(
                    'LEETTRACK (1)',
                    textAlign: TextAlign.center,
                    style: AppTheme.pixelDisplay(
                      color: n.textPrimary,
                      fontSize: 30,
                      letterSpacing: 2.0,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'DAILY CODING COHORT',
                    textAlign: TextAlign.center,
                    style: AppTheme.mono(
                      color: n.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 1.8,
                    ),
                  ),
                  const SizedBox(height: 44),
                  NothingPillButton(
                    label: 'CONTINUE WITH GOOGLE',
                    leading: const _GoogleBadge(),
                    loading: _loading,
                    height: 52,
                    variant: NothingPillVariant.primary,
                    onPressed: _signInWithGoogle,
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

class _GoogleBadge extends StatelessWidget {
  const _GoogleBadge();

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        color: n.canvas,
        shape: BoxShape.circle,
        border: Border.all(color: n.border),
      ),
      alignment: Alignment.center,
      child: Text(
        'G',
        style: TextStyle(
          color: n.textPrimary,
          fontSize: 12.5,
          fontWeight: FontWeight.w900,
          height: 1,
        ),
      ),
    );
  }
}
