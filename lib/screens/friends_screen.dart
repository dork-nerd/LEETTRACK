import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/user_profile.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/leetcode_badges.dart';
import '../widgets/leetcode_card.dart';
import '../widgets/member_profile_sheet.dart';
import '../widgets/nothing_primitives.dart';
import '../widgets/presence_avatar.dart';

enum _RankingSort { weekly, streak, total }

class FriendsScreen extends ConsumerStatefulWidget {
  const FriendsScreen({super.key});

  @override
  ConsumerState<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends ConsumerState<FriendsScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  _RankingSort _sort = _RankingSort.weekly;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<UserProfile> _sorted(List<UserProfile> input) {
    final copy = [...input];
    copy.sort((a, b) {
      switch (_sort) {
        case _RankingSort.weekly:
          final wk =
              b.effectiveWeeklyCount().compareTo(a.effectiveWeeklyCount());
          if (wk != 0) return wk;
          final st = b.effectiveStreak().compareTo(a.effectiveStreak());
          if (st != 0) return st;
          return b.totalCount.compareTo(a.totalCount);
        case _RankingSort.streak:
          final st = b.effectiveStreak().compareTo(a.effectiveStreak());
          if (st != 0) return st;
          return b.effectiveWeeklyCount().compareTo(a.effectiveWeeklyCount());
        case _RankingSort.total:
          final tot = b.totalCount.compareTo(a.totalCount);
          if (tot != 0) return tot;
          return b.effectiveWeeklyCount().compareTo(a.effectiveWeeklyCount());
      }
    });
    return copy;
  }

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    final membersAsync = ref.watch(activeMembersProvider);
    final currentUid = ref.watch(authStateProvider).valueOrNull?.uid;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: LeetCodeTopBar(
        title: 'Squad',
        subtitle: membersAsync.whenOrNull(
          data: (list) => '${list.length} ACTIVE',
        ),
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            decoration: BoxDecoration(
              color: n.canvas,
              border: Border(bottom: BorderSide(color: n.border)),
            ),
            child: Column(
              children: [
                TextField(
                  controller: _searchCtrl,
                  onChanged: (v) =>
                      setState(() => _query = v.trim().toLowerCase()),
                  decoration: InputDecoration(
                    hintText: 'Search by username or @handle...',
                    prefixIcon:
                        Icon(Icons.search_rounded, color: n.textMuted, size: 20),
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
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _SortTabPill(
                        label: 'WEEKLY',
                        selected: _sort == _RankingSort.weekly,
                        onTap: () => setState(() => _sort = _RankingSort.weekly),
                      ),
                      const SizedBox(width: 8),
                      _SortTabPill(
                        label: 'STREAK',
                        selected: _sort == _RankingSort.streak,
                        onTap: () => setState(() => _sort = _RankingSort.streak),
                      ),
                      const SizedBox(width: 8),
                      _SortTabPill(
                        label: 'TOTAL',
                        selected: _sort == _RankingSort.total,
                        onTap: () => setState(() => _sort = _RankingSort.total),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: membersAsync.when(
              loading: () => const LeetCodeLoadingSkeleton(itemCount: 6),
              error: (err, _) => Center(
                child: Text(
                  'Error loading ranking: $err',
                  style: const TextStyle(color: AppColors.dangerRed),
                ),
              ),
              data: (members) {
                final ranked = _sorted(members);
                final rankByUid = <String, int>{
                  for (var i = 0; i < ranked.length; i++) ranked[i].uid: i + 1,
                };

                final filtered = ranked.where((m) {
                  if (_query.isEmpty) return true;
                  return m.username.toLowerCase().contains(_query) ||
                      (m.leetcodeHandle?.toLowerCase().contains(_query) ??
                          false);
                }).toList();

                if (filtered.isEmpty) {
                  return const LeetCodeEmptyState(
                    icon: Icons.leaderboard_outlined,
                    title: 'No Matching Coders',
                    subtitle: 'Try clearing or adjusting your search query.',
                  );
                }

                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 120),
                  children: [
                    NothingSlideIn(
                      child: NothingCard(
                        padding: EdgeInsets.zero,
                        child: Column(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(color: n.border),
                                ),
                              ),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 34,
                                    child: Text(
                                      '#',
                                      style: AppTheme.mono(
                                        color: n.textMuted,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Text(
                                      'CODER',
                                      style: AppTheme.mono(
                                        color: n.textMuted,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    'WEEK',
                                    style: AppTheme.mono(
                                      color: n.textMuted,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            ...List.generate(filtered.length, (i) {
                              final m = filtered[i];
                              final rank = rankByUid[m.uid] ?? (i + 1);
                              return _RankingRow(
                                member: m,
                                rank: rank,
                                isMe: m.uid == currentUid,
                                isAlternate: i.isOdd,
                                showTopBorder: i > 0,
                                onTap: () =>
                                    MemberProfileSheet.show(context, member: m),
                              );
                            }),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SortTabPill extends StatelessWidget {
  const _SortTabPill({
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
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6.5),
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
    );
  }
}

class _RankingRow extends StatelessWidget {
  const _RankingRow({
    required this.member,
    required this.rank,
    required this.isMe,
    required this.isAlternate,
    required this.showTopBorder,
    required this.onTap,
  });

  final UserProfile member;
  final int rank;
  final bool isMe;
  final bool isAlternate;
  final bool showTopBorder;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    final weekly = member.effectiveWeeklyCount();
    final streak = member.effectiveStreak();

    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: isMe
              ? n.accent.withValues(alpha: 0.08)
              : (isAlternate ? n.recessed : n.card),
          border: showTopBorder ? Border(top: BorderSide(color: n.border)) : null,
        ),
        child: Row(
          children: [
            SizedBox(
              width: 34,
              child: Row(
                children: [
                  Text(
                    rank.toString().padLeft(2, '0'),
                    style: AppTheme.mono(
                      color: rank == 1
                          ? n.textPrimary
                          : (rank <= 3 ? n.textSecondary : n.textMuted),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (rank == 1) ...[
                    const SizedBox(width: 3),
                    Container(
                      width: 5,
                      height: 5,
                      decoration: const BoxDecoration(
                        color: AppColors.nothingRed,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 4),
            PresenceAvatar(
              initials: member.initials,
              status: member.presenceStatus(),
              radius: 18,
              cutoutColor: isAlternate ? n.recessed : n.card,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          isMe ? '${member.username} (YOU)' : member.username,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: n.textPrimary,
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
                  const SizedBox(height: 5),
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
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: n.recessed,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: n.border),
              ),
              child: Text(
                '$weekly',
                style: AppTheme.pixelDisplay(
                  color: n.accent,
                  fontSize: 16,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
