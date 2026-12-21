import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/cohort_config.dart';
import '../providers/app_providers.dart';
import '../services/firebase_service.dart';
import '../theme/app_theme.dart';
import '../utils/invite_code_generator.dart';
import '../widgets/leetcode_card.dart';
import '../widgets/nothing_primitives.dart';

class InviteGateScreen extends ConsumerStatefulWidget {
  const InviteGateScreen({
    super.key,
    required this.firebaseUser,
  });

  final User firebaseUser;

  @override
  ConsumerState<InviteGateScreen> createState() => _InviteGateScreenState();
}

class _InviteGateScreenState extends ConsumerState<InviteGateScreen> {
  final _formKey = GlobalKey<FormState>();
  final _inviteCodeController = TextEditingController();
  late final TextEditingController _usernameController;
  final _leetcodeController = TextEditingController();

  final _cohortNameController = TextEditingController(text: 'DSA 50 Squad');
  final _maxMembersController = TextEditingController(text: '50');
  late final TextEditingController _newInviteCodeController;

  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _usernameController = TextEditingController(
      text: widget.firebaseUser.displayName?.trim() ?? '',
    );
    _newInviteCodeController = TextEditingController(
      text: InviteCodeGenerator.generate(),
    );
  }

  @override
  void dispose() {
    _inviteCodeController.dispose();
    _usernameController.dispose();
    _leetcodeController.dispose();
    _cohortNameController.dispose();
    _maxMembersController.dispose();
    _newInviteCodeController.dispose();
    super.dispose();
  }

  Future<void> _submitJoin() async {
    if (!_formKey.currentState!.validate()) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _submitting = true);
    try {
      await ref.read(firebaseServiceProvider).completeCohortRegistration(
            username: _usernameController.text,
            leetcodeHandle: _leetcodeController.text,
            inviteCode: _inviteCodeController.text,
          );
    } on LeetTrackException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to join squad: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _submitCreateAdmin() async {
    if (!_formKey.currentState!.validate()) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _submitting = true);
    try {
      await ref.read(firebaseServiceProvider).createCohortAsFirstAdmin(
            cohortName: _cohortNameController.text,
            maxMembers: int.parse(_maxMembersController.text.trim()),
            inviteCode: _newInviteCodeController.text,
            username: _usernameController.text,
            leetcodeHandle: _leetcodeController.text,
          );
    } on LeetTrackException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to create squad: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    final email = widget.firebaseUser.email ?? 'Signed in with Google';
    final cohortAsync = ref.watch(cohortConfigProvider);

    return Scaffold(
      backgroundColor: n.canvas,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: NothingSlideIn(
                child: NothingCard(
                  padding: const EdgeInsets.all(24),
                  borderRadius: 24,
                  showDotGrid: true,
                  child: cohortAsync.when(
                    loading: () => const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    error: (err, _) => Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Could not check cohort setup: $err',
                          style: const TextStyle(color: AppColors.dangerRed),
                        ),
                        const SizedBox(height: 14),
                        OutlinedButton(
                          onPressed: () => ref.invalidate(cohortConfigProvider),
                          child: const Text('RETRY'),
                        ),
                      ],
                    ),
                    data: (cohort) => cohort == null
                        ? _buildCreateAdminForm(n, email)
                        : _buildJoinForm(n, email, cohort),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCreateAdminForm(NothingPalette n, String email) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: n.accent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'CREATE COHORT',
                      style: AppTheme.pixelDisplay(
                        color: n.textPrimary,
                        fontSize: 19,
                      ),
                    ),
                    Text(
                      email,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.mono(color: n.textMuted, fontSize: 10.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: n.accentTint,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: n.accent.withValues(alpha: 0.45)),
            ),
            child: Text(
              'NO COHORT FOUND. YOU WILL BE ASSIGNED ADMIN.',
              style: AppTheme.mono(
                color: n.textPrimary,
                fontSize: 10.5,
              ),
            ),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _cohortNameController,
            decoration: const InputDecoration(
              labelText: 'Cohort Name *',
              prefixIcon: Icon(Icons.groups_rounded, size: 19),
            ),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Enter cohort name' : null,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: TextFormField(
                  controller: _newInviteCodeController,
                  textCapitalization: TextCapitalization.characters,
                  maxLength: 6,
                  decoration: InputDecoration(
                    labelText: 'Invite Code *',
                    prefixIcon: const Icon(Icons.vpn_key_rounded, size: 19),
                    counterText: '',
                    suffixIcon: IconButton(
                      tooltip: 'Generate New Code',
                      icon: Icon(Icons.refresh_rounded, size: 19, color: n.accent),
                      onPressed: () => setState(() {
                        _newInviteCodeController.text =
                            InviteCodeGenerator.generate();
                      }),
                    ),
                  ),
                  validator: (v) =>
                      (v ?? '').trim().length != 6 ? 'Must be 6 chars' : null,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: TextFormField(
                  controller: _maxMembersController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Max Size *'),
                  validator: (v) {
                    final n = int.tryParse((v ?? '').trim());
                    if (n == null || n < 1 || n > 500) return '1–500';
                    return null;
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _usernameController,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Display Name *',
              prefixIcon: Icon(Icons.person_outline_rounded, size: 19),
            ),
            validator: (v) =>
                (v == null || v.trim().length < 2) ? 'Min 2 chars' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _leetcodeController,
            decoration: const InputDecoration(
              labelText: 'LeetCode Profile Username *',
              hintText: 'e.g. mohit_codes',
              prefixIcon: Icon(Icons.code_rounded, size: 19),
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
          const SizedBox(height: 20),
          NothingPillButton(
            label: 'INITIALIZE AS ADMIN',
            variant: NothingPillVariant.primary,
            loading: _submitting,
            onPressed: _submitCreateAdmin,
          ),
          const SizedBox(height: 10),
          NothingPillButton(
            label: 'USE DIFFERENT GOOGLE ACCOUNT',
            variant: NothingPillVariant.secondary,
            height: 44,
            fontSize: 11,
            onPressed: _submitting
                ? null
                : () => ref.read(firebaseServiceProvider).signOut(),
          ),
        ],
      ),
    );
  }

  Widget _buildJoinForm(NothingPalette n, String email, CohortConfig cohort) {
    if (!cohort.isEmailAllowed(email)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'ACCESS RESTRICTED',
            style: AppTheme.pixelDisplay(
              color: n.textPrimary,
              fontSize: 18,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '$email is not on the admin allowlist for ${cohort.cohortName}.',
            style: TextStyle(
              color: n.textSecondary,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 20),
          NothingPillButton(
            label: 'USE DIFFERENT GOOGLE ACCOUNT',
            variant: NothingPillVariant.primary,
            onPressed: () => ref.read(firebaseServiceProvider).signOut(),
          ),
        ],
      );
    }

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: n.accent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'JOIN ${cohort.cohortName.toUpperCase()}',
                      style: AppTheme.pixelDisplay(
                        color: n.textPrimary,
                        fontSize: 18,
                      ),
                    ),
                    Text(
                      email,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.mono(color: n.textMuted, fontSize: 10.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (cohort.memberCount == 0) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: n.accentTint,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: n.accent.withValues(alpha: 0.45)),
              ),
              child: Text(
                'FIRST MEMBER AUTOMATICALLY RECEIVES ADMIN.',
                style: AppTheme.mono(color: n.textPrimary, fontSize: 10.5),
              ),
            ),
          ],
          const SizedBox(height: 18),
          TextFormField(
            controller: _inviteCodeController,
            textCapitalization: TextCapitalization.characters,
            maxLength: 6,
            decoration: const InputDecoration(
              labelText: 'Cohort Invite Code *',
              hintText: '6-char code',
              prefixIcon: Icon(Icons.vpn_key_rounded, size: 19),
              counterText: '',
            ),
            validator: (v) =>
                (v ?? '').trim().length != 6 ? 'Enter 6-char invite code' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _usernameController,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Display Name *',
              prefixIcon: Icon(Icons.person_outline_rounded, size: 19),
            ),
            validator: (v) =>
                (v == null || v.trim().length < 2) ? 'Min 2 chars' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _leetcodeController,
            decoration: const InputDecoration(
              labelText: 'LeetCode Profile Username *',
              hintText: 'e.g. mohit_codes',
              prefixIcon: Icon(Icons.code_rounded, size: 19),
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
          const SizedBox(height: 20),
          NothingPillButton(
            label: cohort.memberCount == 0
                ? 'JOIN & CLAIM ADMIN'
                : 'JOIN COHORT',
            variant: NothingPillVariant.primary,
            loading: _submitting,
            onPressed: _submitJoin,
          ),
          const SizedBox(height: 10),
          NothingPillButton(
            label: 'USE DIFFERENT GOOGLE ACCOUNT',
            variant: NothingPillVariant.secondary,
            height: 44,
            fontSize: 11,
            onPressed: _submitting
                ? null
                : () => ref.read(firebaseServiceProvider).signOut(),
          ),
        ],
      ),
    );
  }
}
