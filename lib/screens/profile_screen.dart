import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/user_profile.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/leetcode_badges.dart';
import '../widgets/leetcode_card.dart';
import '../widgets/leetcode_progress_ring.dart';
import '../widgets/nothing_primitives.dart';
import '../widgets/presence_avatar.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _editProfileDialog(
    BuildContext context,
    WidgetRef ref,
    UserProfile profile,
  ) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: profile.username);
    final handleCtrl =
        TextEditingController(text: profile.leetcodeHandle ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Profile'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Display Name'),
                validator: (v) =>
                    (v == null || v.trim().length < 2) ? 'Min 2 chars' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: handleCtrl,
                decoration: const InputDecoration(
                  labelText: 'LeetCode Profile Username *',
                ),
                validator: (v) {
                  final cleaned =
                      (v ?? '').trim().replaceFirst(RegExp(r'^@+'), '');
                  if (cleaned.length < 2 || cleaned.contains(' ')) {
                    return 'Enter a valid LeetCode username (no spaces)';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('CANCEL'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.of(ctx).pop(true);
              }
            },
            child: const Text('SAVE'),
          ),
        ],
      ),
    );

    if (saved == true) {
      try {
        await ref.read(firebaseServiceProvider).updateProfile(
              uid: profile.uid,
              username: nameCtrl.text,
              leetcodeHandle: handleCtrl.text,
            );
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Profile updated.')),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to update profile: $e')),
          );
        }
      }
    }

    nameCtrl.dispose();
    handleCtrl.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = context.nothing;
    final profileAsync = ref.watch(currentUserProfileProvider);
    final cohort = ref.watch(cohortConfigProvider).valueOrNull;
    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: const LeetCodeTopBar(title: 'Profile'),
      body: profileAsync.when(
        loading: () => const LeetCodeLoadingSkeleton(itemCount: 3),
        error: (err, _) => Center(
          child: Text(
            'Error loading profile: $err',
            style: const TextStyle(color: AppColors.dangerRed),
          ),
        ),
        data: (profile) {
          if (profile == null) {
            return const LeetCodeLoadingSkeleton(itemCount: 2);
          }

          final effectiveStreak = profile.effectiveStreak();
          final weeklyCount = profile.effectiveWeeklyCount();

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
            children: [
              NothingSlideIn(
                child: NothingCard(
                  showDotGrid: true,
                  child: Row(
                    children: [
                      PresenceAvatar(
                        initials: profile.initials,
                        status: profile.presenceStatus(),
                        radius: 28,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    profile.username.toUpperCase(),
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTheme.pixelDisplay(
                                      color: n.textPrimary,
                                      fontSize: 19,
                                    ),
                                  ),
                                ),
                                if (profile.hasConsoleAccess) ...[
                                  const SizedBox(width: 8),
                                  LeetRoleBadge(role: profile.role),
                                ],
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              profile.leetcodeHandle != null
                                  ? '@${profile.leetcodeHandle}'
                                  : profile.email,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.mono(
                                color: n.accent,
                                fontSize: 11.5,
                              ),
                            ),
                            if (cohort != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                cohort.cohortName.toUpperCase(),
                                style: AppTheme.mono(
                                  color: n.textMuted,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Edit Profile',
                        icon: Icon(Icons.edit_outlined, color: n.accent),
                        onPressed: () =>
                            _editProfileDialog(context, ref, profile),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              NothingSlideIn(
                delayMs: 60,
                child: LeetCodeCard(
                  child: LeetCodeProgressRing(
                    easyCount: profile.easyCount,
                    mediumCount: profile.mediumCount,
                    hardCount: profile.hardCount,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              NothingSlideIn(
                delayMs: 110,
                child: NothingCard(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      DotMetric(
                        label: 'TOTAL',
                        value: '${profile.totalCount}',
                        valueSize: 24,
                        crossAxisAlignment: CrossAxisAlignment.center,
                      ),
                      DotMetric(
                        label: 'THIS WK',
                        value: '$weeklyCount',
                        valueSize: 24,
                        valueColor: n.accent,
                        crossAxisAlignment: CrossAxisAlignment.center,
                      ),
                      DotMetric(
                        label: 'STREAK',
                        value: '${effectiveStreak}D',
                        valueSize: 24,
                        valueColor: AppColors.solvedGreen,
                        crossAxisAlignment: CrossAxisAlignment.center,
                      ),
                      DotMetric(
                        label: 'MAX',
                        value: '${profile.longestStreak}D',
                        valueSize: 24,
                        crossAxisAlignment: CrossAxisAlignment.center,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const LeetCodeSectionHeader(title: 'Display'),
              const SizedBox(height: 4),
              NothingCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(
                  children: [
                    Icon(
                      isDark
                          ? Icons.dark_mode_rounded
                          : Icons.light_mode_rounded,
                      color: n.accent,
                      size: 20,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Nothing Dark Mode',
                            style: TextStyle(
                              color: n.textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isDark
                                ? 'AMOLED Black // Nothing Red'
                                : 'Matte Light // Nothing Red',
                            style: AppTheme.mono(
                              color: n.textMuted,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                    NothingSwitch(
                      value: isDark,
                      onChanged: (_) =>
                          ref.read(themeModeProvider.notifier).toggle(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              NothingPillButton(
                label: 'SIGN OUT',
                icon: Icons.logout_rounded,
                variant: NothingPillVariant.accent,
                onPressed: () async {
                  await ref.read(firebaseServiceProvider).signOut();
                },
              ),
            ],
          );
        },
      ),
    );
  }
}
