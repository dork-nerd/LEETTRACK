import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/cohort_config.dart';
import '../models/user_profile.dart';
import '../providers/app_providers.dart';
import '../services/firebase_service.dart';
import '../theme/app_theme.dart';
import '../utils/report_formatter.dart';
import '../widgets/cohort_plan_section.dart';
import '../widgets/leetcode_badges.dart';
import '../widgets/leetcode_card.dart';
import '../widgets/member_profile_sheet.dart';
import '../widgets/nothing_primitives.dart';
import '../widgets/presence_avatar.dart';

enum _AdminFilter {
  all,
  solvedToday,
  inactive3Plus,
  zeroThisWeek,
  topStreaks,
}

enum _AdminSort {
  weekly,
  total,
  streak,
  inactive,
}

class AdminScreen extends ConsumerStatefulWidget {
  const AdminScreen({super.key});

  @override
  ConsumerState<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends ConsumerState<AdminScreen> {
  final _searchCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  String _query = '';
  _AdminFilter _filter = _AdminFilter.all;
  _AdminSort _sort = _AdminSort.weekly;
  bool _updatingCohort = false;
  bool _updatingAllowlist = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _addEmails(String? adminEmail) async {
    final raw = _emailCtrl.text.trim();
    if (raw.isEmpty) return;
    final parts = raw
        .split(RegExp(r'[\s,;]+'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (parts.isEmpty) return;

    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _updatingAllowlist = true);
    try {
      final added = await ref.read(firebaseServiceProvider).addAllowedEmails(
            parts,
            ensureAdminEmail: adminEmail,
            autoEnable: true,
          );
      _emailCtrl.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              added.length == 1
                  ? 'Added ${added.first} to email allowlist.'
                  : 'Added ${added.length} emails to allowlist.',
            ),
          ),
        );
      }
    } on LeetTrackException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update allowlist: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _updatingAllowlist = false);
    }
  }

  Future<void> _removeEmail(String email, String? adminEmail) async {
    setState(() => _updatingAllowlist = true);
    try {
      await ref.read(firebaseServiceProvider).removeAllowedEmail(
            email,
            protectAdminEmail: adminEmail,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Removed $email from allowlist.')),
        );
      }
    } on LeetTrackException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to remove email: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _updatingAllowlist = false);
    }
  }

  Future<void> _importActiveMemberEmails(
    List<String> missingEmails,
    String? adminEmail,
  ) async {
    if (missingEmails.isEmpty) return;
    setState(() => _updatingAllowlist = true);
    try {
      final added = await ref.read(firebaseServiceProvider).addAllowedEmails(
            missingEmails,
            ensureAdminEmail: adminEmail,
            autoEnable: false,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Imported ${added.length} squad emails.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Import failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _updatingAllowlist = false);
    }
  }

  Future<void> _copyText(String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$label copied to clipboard!')),
      );
    }
  }

  Future<void> _regenerateInviteCode() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Regenerate Invite Code?'),
        content: const Text(
          'The previous 6-character invite code will immediately stop working for new sign-ups.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('CANCEL'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('REGENERATE'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _updatingCohort = true);
    try {
      final newCode =
          await ref.read(firebaseServiceProvider).regenerateInviteCode();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('New invite code: $newCode')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to regenerate code: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _updatingCohort = false);
    }
  }

  Future<void> _editCohortDialog(CohortConfig cohort) async {
    final maxCtrl = TextEditingController(text: '${cohort.maxMembers}');
    final nameCtrl = TextEditingController(text: cohort.cohortName);
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cohort Settings'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Cohort Name'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: maxCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Max Members'),
                validator: (v) {
                  final parsed = int.tryParse(v ?? '');
                  if (parsed == null || parsed < 1 || parsed > 500) {
                    return 'Enter 1â€“500';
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
        await ref.read(firebaseServiceProvider).updateCohortSettings(
              isRegistrationOpen: cohort.isRegistrationOpen,
              maxMembers: int.parse(maxCtrl.text.trim()),
              cohortName: nameCtrl.text.trim(),
            );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Cohort settings updated.')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Update failed: $e')),
          );
        }
      }
    }

    maxCtrl.dispose();
    nameCtrl.dispose();
  }

  List<UserProfile> _applyDirectoryFilters(
    List<UserProfile> allMembers, {
    required bool canSearchEmail,
  }) {
    final matchingSearch = allMembers.where((m) {
      if (_query.isEmpty) return true;
      return m.username.toLowerCase().contains(_query) ||
          (canSearchEmail && m.email.toLowerCase().contains(_query)) ||
          (m.leetcodeHandle?.toLowerCase().contains(_query) ?? false);
    });

    final filtered = matchingSearch.where((m) {
      switch (_filter) {
        case _AdminFilter.all:
          return true;
        case _AdminFilter.solvedToday:
          return m.isActive && m.solvedToday();
        case _AdminFilter.inactive3Plus:
          return m.isActive && m.isInactive3PlusDays();
        case _AdminFilter.zeroThisWeek:
          return m.isActive && m.effectiveWeeklyCount() == 0;
        case _AdminFilter.topStreaks:
          return m.isActive && m.effectiveStreak() > 0;
      }
    }).toList();

    filtered.sort((a, b) {
      if (a.isActive != b.isActive) return a.isActive ? -1 : 1;
      switch (_sort) {
        case _AdminSort.weekly:
          final wk =
              b.effectiveWeeklyCount().compareTo(a.effectiveWeeklyCount());
          if (wk != 0) return wk;
          return a.username.toLowerCase().compareTo(b.username.toLowerCase());
        case _AdminSort.total:
          final tot = b.totalCount.compareTo(a.totalCount);
          if (tot != 0) return tot;
          return a.username.toLowerCase().compareTo(b.username.toLowerCase());
        case _AdminSort.streak:
          final st = b.effectiveStreak().compareTo(a.effectiveStreak());
          if (st != 0) return st;
          return a.username.toLowerCase().compareTo(b.username.toLowerCase());
        case _AdminSort.inactive:
          final aDays = a.daysInactive() ?? 9999;
          final bDays = b.daysInactive() ?? 9999;
          final cmp = bDays.compareTo(aDays);
          if (cmp != 0) return cmp;
          return a.username.toLowerCase().compareTo(b.username.toLowerCase());
      }
    });

    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    final membersAsync = ref.watch(allMembersForAdminProvider);
    final cohortAsync = ref.watch(cohortConfigProvider);
    final cohort = cohortAsync.valueOrNull;

    final viewer = ref.watch(currentUserProfileProvider).valueOrNull;
    final isLead = viewer?.isAdmin ?? false;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: LeetCodeTopBar(
        title: isLead ? 'Lead' : 'Co-Lead',
        subtitle: isLead ? 'ADMIN CONSOLE' : 'CO-LEAD CONSOLE',
      ),
      body: membersAsync.when(
        loading: () => const LeetCodeLoadingSkeleton(itemCount: 5),
        error: (err, _) => Center(
          child: Text(
            'Error loading admin console: $err',
            style: const TextStyle(color: AppColors.dangerRed),
          ),
        ),
        data: (members) {
          final activeMembers = members.where((m) => m.isActive).toList();
          final maxMembers = cohort?.maxMembers ?? 50;
          final activeToday =
              activeMembers.where((m) => m.solvedToday()).length;
          final inactive3Plus =
              activeMembers.where((m) => m.isInactive3PlusDays()).length;
          final weeklyGroupTotal = activeMembers.fold<int>(
            0,
            (sum, m) => sum + m.effectiveWeeklyCount(),
          );

          final directory = _applyDirectoryFilters(
            members,
            canSearchEmail: isLead,
          );

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 260),
            children: [
              const LeetCodeSectionHeader(title: 'Cohort Overview'),
              const SizedBox(height: 4),
              NothingSlideIn(
                child: GridView.count(
                  crossAxisCount: 2,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.5,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    _KpiCard(
                      title: 'MEMBERS',
                      value: '${activeMembers.length}/$maxMembers',
                      dotColor: n.textPrimary,
                    ),
                    _KpiCard(
                      title: 'ACTIVE TODAY',
                      value: '$activeToday',
                      dotColor: AppColors.solvedGreen,
                    ),
                    _KpiCard(
                      title: 'INACTIVE 3D+',
                      value: '$inactive3Plus',
                      valueColor: inactive3Plus > 0
                          ? AppColors.nothingRed
                          : n.textPrimary,
                      dotColor: AppColors.nothingRed,
                    ),
                    _KpiCard(
                      title: 'WEEK TOTAL',
                      value: '$weeklyGroupTotal',
                      dotColor: AppColors.atRiskYellow,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const LeetCodeSectionHeader(title: 'Cohort Ops & Export'),
              const SizedBox(height: 4),
              NothingSlideIn(
                delayMs: 60,
                child: LeetCodeCard(
                  showDotMatrix: true,
                  child: cohort == null
                      ? Text(
                          'app_config/cohort document not found.',
                          style: TextStyle(color: n.textMuted),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        cohort.cohortName.toUpperCase(),
                                        style: AppTheme.pixelDisplay(
                                          color: n.textPrimary,
                                          fontSize: 16,
                                        ),
                                      ),
                                      Text(
                                        'CAPACITY: ${cohort.maxMembers} MEMBERS',
                                        style: AppTheme.mono(
                                          color: n.textMuted,
                                          fontSize: 10,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (isLead)
                                  IconButton(
                                    tooltip: 'Edit Cohort Name & Capacity',
                                    icon: Icon(
                                      Icons.tune_rounded,
                                      color: n.accent,
                                    ),
                                    onPressed: () => _editCohortDialog(cohort),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: n.recessed,
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(color: n.border),
                              ),
                              child: Row(
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'INVITE CODE',
                                        style: AppTheme.mono(
                                          color: n.textMuted,
                                          fontSize: 9.5,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        cohort.inviteCode,
                                        style: AppTheme.pixelDisplay(
                                          color: n.accent,
                                          fontSize: 20,
                                          letterSpacing: 3.0,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const Spacer(),
                                  IconButton(
                                    tooltip: 'Copy Invite Code',
                                    onPressed: () => _copyText(
                                      cohort.inviteCode,
                                      'Invite code',
                                    ),
                                    icon: Icon(
                                      Icons.copy_rounded,
                                      size: 18,
                                      color: n.textSecondary,
                                    ),
                                  ),
                                  if (isLead)
                                    IconButton(
                                      tooltip: 'Regenerate Invite Code',
                                      onPressed: _updatingCohort
                                          ? null
                                          : _regenerateInviteCode,
                                      icon: Icon(
                                        Icons.refresh_rounded,
                                        size: 19,
                                        color: n.accent,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            if (isLead) ...[
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'REGISTRATION OPEN',
                                          style: AppTheme.mono(
                                            color: n.textPrimary,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          cohort.isRegistrationOpen
                                              ? 'Invite code sign-ups enabled'
                                              : 'New cohort joins paused',
                                          style: TextStyle(
                                            color: n.textMuted,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  NothingSwitch(
                                    value: cohort.isRegistrationOpen,
                                    onChanged: (val) async {
                                      await ref
                                          .read(firebaseServiceProvider)
                                          .updateCohortSettings(
                                            isRegistrationOpen: val,
                                            maxMembers: cohort.maxMembers,
                                          );
                                    },
                                  ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: NothingPillButton(
                                    label: 'COPY REPORT',
                                    icon: Icons.assignment_outlined,
                                    height: 44,
                                    fontSize: 11,
                                    onPressed: () => _copyText(
                                      ReportFormatter.buildDiscordWeeklyReport(
                                        members,
                                        cohort: cohort,
                                      ),
                                      'Weekly report',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                NothingPillButton(
                                  label: 'CSV',
                                  icon: Icons.table_chart_outlined,
                                  variant: NothingPillVariant.secondary,
                                  expand: false,
                                  height: 44,
                                  fontSize: 11,
                                  onPressed: () => _copyText(
                                    ReportFormatter.buildWeeklyCsv(
                                      members,
                                      includeEmail: isLead,
                                    ),
                                    'CSV report',
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 18),
              NothingSlideIn(
                delayMs: 80,
                child: CohortPlanAdminSection(
                  activeMembers: activeMembers,
                  adminProfile: viewer,
                  canManage: isLead,
                ),
              ),
              const SizedBox(height: 18),
              if (isLead && cohort != null) ...[
                const LeetCodeSectionHeader(title: 'Email Access Control'),
                const SizedBox(height: 4),
                NothingSlideIn(
                  delayMs: 90,
                  child: _EmailAllowlistCard(
                    cohort: cohort,
                    activeMembers: activeMembers,
                    adminEmail: ref.watch(authStateProvider).valueOrNull?.email,
                    emailCtrl: _emailCtrl,
                    busy: _updatingAllowlist,
                    onToggleRestrict: (val) async {
                      setState(() => _updatingAllowlist = true);
                      try {
                        await ref
                            .read(firebaseServiceProvider)
                            .setEmailAllowlistEnabled(
                              enabled: val,
                              ensureAdminEmail:
                                  ref.read(authStateProvider).valueOrNull?.email,
                            );
                      } finally {
                        if (mounted) setState(() => _updatingAllowlist = false);
                      }
                    },
                    onAdd: () => _addEmails(
                      ref.read(authStateProvider).valueOrNull?.email,
                    ),
                    onRemove: (email) => _removeEmail(
                      email,
                      ref.read(authStateProvider).valueOrNull?.email,
                    ),
                    onImportMissing: (missing) => _importActiveMemberEmails(
                      missing,
                      ref.read(authStateProvider).valueOrNull?.email,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
              ],
              LeetCodeSectionHeader(
                title: 'Directory',
                count: directory.length,
              ),
              const SizedBox(height: 4),
              TextField(
                controller: _searchCtrl,
                onChanged: (v) =>
                    setState(() => _query = v.trim().toLowerCase()),
                decoration: InputDecoration(
                  hintText: isLead
                      ? 'Search username, email, or LeetCode handle...'
                      : 'Search username or LeetCode handle...',
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    color: n.textMuted,
                    size: 20,
                  ),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: Icon(
                            Icons.close_rounded,
                            color: n.textMuted,
                            size: 18,
                          ),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _FilterChip(
                      label: 'ALL',
                      selected: _filter == _AdminFilter.all,
                      onTap: () => setState(() => _filter = _AdminFilter.all),
                    ),
                    _FilterChip(
                      label: 'TODAY',
                      selected: _filter == _AdminFilter.solvedToday,
                      onTap: () =>
                          setState(() => _filter = _AdminFilter.solvedToday),
                    ),
                    _FilterChip(
                      label: 'INACTIVE 3D+',
                      selected: _filter == _AdminFilter.inactive3Plus,
                      onTap: () =>
                          setState(() => _filter = _AdminFilter.inactive3Plus),
                    ),
                    _FilterChip(
                      label: 'ZERO WK',
                      selected: _filter == _AdminFilter.zeroThisWeek,
                      onTap: () =>
                          setState(() => _filter = _AdminFilter.zeroThisWeek),
                    ),
                    _FilterChip(
                      label: 'STREAKS',
                      selected: _filter == _AdminFilter.topStreaks,
                      onTap: () =>
                          setState(() => _filter = _AdminFilter.topStreaks),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Text(
                        'SORT:',
                        style: AppTheme.mono(
                          color: n.textMuted,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    _FilterChip(
                      label: 'WEEKLY',
                      selected: _sort == _AdminSort.weekly,
                      onTap: () => setState(() => _sort = _AdminSort.weekly),
                    ),
                    _FilterChip(
                      label: 'TOTAL',
                      selected: _sort == _AdminSort.total,
                      onTap: () => setState(() => _sort = _AdminSort.total),
                    ),
                    _FilterChip(
                      label: 'STREAK',
                      selected: _sort == _AdminSort.streak,
                      onTap: () => setState(() => _sort = _AdminSort.streak),
                    ),
                    _FilterChip(
                      label: 'INACTIVE',
                      selected: _sort == _AdminSort.inactive,
                      onTap: () => setState(() => _sort = _AdminSort.inactive),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (directory.isEmpty)
                const LeetCodeCard(
                  child: LeetCodeEmptyState(
                    icon: Icons.person_search_rounded,
                    title: 'No Matching Members',
                    subtitle: 'Try clearing the search query or filter pills.',
                  ),
                )
              else
                LeetCodeCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: List.generate(directory.length, (i) {
                      return _AdminMemberRow(
                        member: directory[i],
                        isAlternate: i.isOdd,
                        showTopBorder: i > 0,
                      );
                    }),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _EmailAllowlistCard extends StatelessWidget {
  const _EmailAllowlistCard({
    required this.cohort,
    required this.activeMembers,
    required this.adminEmail,
    required this.emailCtrl,
    required this.busy,
    required this.onToggleRestrict,
    required this.onAdd,
    required this.onRemove,
    required this.onImportMissing,
  });

  final CohortConfig cohort;
  final List<UserProfile> activeMembers;
  final String? adminEmail;
  final TextEditingController emailCtrl;
  final bool busy;
  final ValueChanged<bool> onToggleRestrict;
  final VoidCallback onAdd;
  final ValueChanged<String> onRemove;
  final ValueChanged<List<String>> onImportMissing;

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    final normalizedAdmin = CohortConfig.normalizeEmail(adminEmail ?? '');
    final missingMemberEmails = activeMembers
        .map((m) => CohortConfig.normalizeEmail(m.email))
        .where((e) => e.isNotEmpty && !cohort.allowedEmails.contains(e))
        .toSet()
        .toList();

    return NothingCard(
      showDotGrid: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: cohort.restrictByEmail
                                ? AppColors.solvedGreen
                                : n.textMuted,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'RESTRICT BY EMAIL',
                            style: AppTheme.mono(
                              color: n.textPrimary,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: n.recessed,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: n.border),
                          ),
                          child: Text(
                            '${cohort.allowedEmails.length}',
                            style: AppTheme.mono(
                              color: n.textSecondary,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      cohort.restrictByEmail
                          ? 'Only listed emails can sign in'
                          : 'Open to any Google email with invite code',
                      style: TextStyle(color: n.textMuted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              NothingSwitch(
                value: cohort.restrictByEmail,
                enabled: !busy,
                onChanged: onToggleRestrict,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  onSubmitted: (_) => busy ? null : onAdd(),
                  decoration: InputDecoration(
                    hintText: 'Add email(s), comma-separated...',
                    prefixIcon: Icon(
                      Icons.alternate_email_rounded,
                      color: n.textMuted,
                      size: 18,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              NothingPillButton(
                label: 'ADD',
                variant: NothingPillVariant.accent,
                expand: false,
                height: 46,
                fontSize: 11,
                loading: busy,
                onPressed: onAdd,
              ),
            ],
          ),
          if (missingMemberEmails.isNotEmpty) ...[
            const SizedBox(height: 10),
            NothingPillButton(
              label: 'IMPORT SQUAD EMAILS (+${missingMemberEmails.length})',
              icon: Icons.group_add_outlined,
              variant: NothingPillVariant.secondary,
              height: 38,
              fontSize: 10.5,
              onPressed: busy ? null : () => onImportMissing(missingMemberEmails),
            ),
          ],
          const SizedBox(height: 12),
          if (cohort.allowedEmails.isEmpty)
            Text(
              'No emails added yet.',
              style: AppTheme.mono(color: n.textMuted, fontSize: 10.5),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: cohort.allowedEmails.map((email) {
                final isAdminEmail =
                    normalizedAdmin.isNotEmpty && email == normalizedAdmin;
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: n.recessed,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: isAdminEmail
                          ? AppColors.nothingRed.withValues(alpha: 0.45)
                          : n.border,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isAdminEmail) ...[
                        Container(
                          width: 5,
                          height: 5,
                          margin: const EdgeInsets.only(right: 6),
                          decoration: const BoxDecoration(
                            color: AppColors.nothingRed,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                      Flexible(
                        child: Text(
                          email,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.mono(
                            color: n.textPrimary,
                            fontSize: 10.5,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                      if (!isAdminEmail) ...[
                        const SizedBox(width: 6),
                        InkWell(
                          onTap: busy ? null : () => onRemove(email),
                          borderRadius: BorderRadius.circular(999),
                          child: Icon(
                            Icons.close_rounded,
                            size: 15,
                            color: n.textMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.title,
    required this.value,
    required this.dotColor,
    this.valueColor,
  });

  final String title;
  final String value;
  final Color dotColor;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return NothingCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          DotMetric(
            value: value,
            label: title,
            valueSize: 24,
            valueColor: valueColor,
            statusDotColor: dotColor,
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6.5),
          decoration: BoxDecoration(
            color: selected ? n.accentTint : n.recessed,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? n.accent.withValues(alpha: 0.7) : n.border,
            ),
          ),
          child: Text(
            label,
            style: AppTheme.mono(
              color: selected ? n.accent : n.textSecondary,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _AdminMemberRow extends StatelessWidget {
  const _AdminMemberRow({
    required this.member,
    required this.isAlternate,
    required this.showTopBorder,
  });

  final UserProfile member;
  final bool isAlternate;
  final bool showTopBorder;

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    final streak = member.effectiveStreak();
    final weekly = member.effectiveWeeklyCount();

    return InkWell(
      onTap: () => MemberProfileSheet.show(
        context,
        member: member,
        isAdminInspector: true,
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: isAlternate ? n.recessed : n.card,
          border: showTopBorder ? Border(top: BorderSide(color: n.border)) : null,
        ),
        child: Row(
          children: [
            PresenceAvatar(
              initials: member.initials,
              status: member.presenceStatus(),
              radius: 18,
              cutoutColor: isAlternate ? n.recessed : n.card,
              isInactiveMember: !member.isActive,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          member.username,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: member.isActive
                                ? n.textPrimary
                                : n.textMuted,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (member.hasConsoleAccess) ...[
                        const SizedBox(width: 6),
                        LeetRoleBadge(role: member.role),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'LAST AC: ${member.lastSolvedDate ?? "NEVER"}  •  WK: $weekly',
                    style: AppTheme.mono(color: n.textMuted, fontSize: 10),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 5,
                    runSpacing: 4,
                    children: [
                      LeetStreakPill(streak: streak),
                      LeetDifficultyTag(
                        difficulty: 'Easy',
                        count: member.easyCount,
                        compact: true,
                      ),
                      LeetDifficultyTag(
                        difficulty: 'Medium',
                        count: member.mediumCount,
                        compact: true,
                      ),
                      LeetDifficultyTag(
                        difficulty: 'Hard',
                        count: member.hardCount,
                        compact: true,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: n.textMuted),
          ],
        ),
      ),
    );
  }
}
