import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/checklist_item.dart';
import '../providers/app_providers.dart';
import '../services/leetcode_lookup_service.dart';
import '../theme/app_theme.dart';
import '../widgets/leetcode_badges.dart';
import '../widgets/leetcode_card.dart';
import '../widgets/log_question_sheet.dart';
import '../widgets/nothing_primitives.dart';

class ChecklistScreen extends ConsumerStatefulWidget {
  const ChecklistScreen({super.key});

  @override
  ConsumerState<ChecklistScreen> createState() => _ChecklistScreenState();
}

class _ChecklistScreenState extends ConsumerState<ChecklistScreen> {
  String _difficultyFilter = 'All';
  String _statusFilter = 'Todo';

  Future<void> _openNumberOnlyEditor({
    required String uid,
    ChecklistItem? existing,
  }) async {
    String initialNum = '';
    if (existing != null) {
      final m = RegExp(r'^(\d+)\.').firstMatch(existing.title.trim());
      if (m != null) initialNum = m.group(1) ?? '';
    }

    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => _StudyPlanNumberSheet(
          uid: uid,
          initialNumber: initialNum,
          existing: existing,
        ),
      );
    } finally {
      FocusManager.instance.primaryFocus?.unfocus();
    }
  }

  Future<void> _onToggleComplete(String uid, ChecklistItem item) async {
    if (item.isCompleted) {
      await ref.read(firebaseServiceProvider).toggleChecklistCompletion(
            uid: uid,
            item: item,
            isCompleted: false,
          );
      return;
    }

    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log Accepted Submission?'),
        content: Text(
          'Log "${item.title}" to Recent AC so your Solved Matrix, Weekly Activity, and Streak update?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop('cancel'),
            child: const Text('CANCEL'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop('mark_only'),
            child: const Text('CHECK ONLY'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop('log'),
            child: const Text('LOG & COMPLETE'),
          ),
        ],
      ),
    );

    if (!mounted || choice == null || choice == 'cancel') return;

    if (choice == 'mark_only') {
      await ref.read(firebaseServiceProvider).toggleChecklistCompletion(
            uid: uid,
            item: item,
            isCompleted: true,
          );
    } else if (choice == 'log') {
      final logged = await LogQuestionSheet.show(
        context,
        uid: uid,
        fromChecklistItem: item,
      );
      if (logged == true && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Problem marked solved and added to Recent AC!'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    final uid = ref.watch(authStateProvider).valueOrNull?.uid;
    final checklistAsync = ref.watch(myChecklistProvider);

    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: LeetCodeTopBar(
        title: 'Saved',
        subtitle: 'Study Plan',
        actions: [
          if (uid != null)
            IconButton(
              tooltip: 'Add Problem',
              icon: const Icon(
                Icons.add_circle_outline_rounded,
                color: AppColors.nothingRed,
              ),
              onPressed: () => _openNumberOnlyEditor(uid: uid),
            ),
        ],
      ),
      floatingActionButton: uid == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(bottom: 64),
              child: FloatingActionButton(
                onPressed: () => _openNumberOnlyEditor(uid: uid),
                backgroundColor: AppColors.nothingRed,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: const CircleBorder(),
                tooltip: 'Add Saved Problem',
                child: const Icon(Icons.add_rounded, size: 26),
              ),
            ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            decoration: BoxDecoration(
              color: n.canvas,
              border: Border(bottom: BorderSide(color: n.border)),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ...['Todo', 'Solved', 'All'].map((status) {
                    final selected = _statusFilter == status;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: _PixelFilterPill(
                        label: status,
                        selected: selected,
                        onTap: () => setState(() => _statusFilter = status),
                      ),
                    );
                  }),
                  Container(
                    width: 1,
                    height: 20,
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    color: n.border,
                  ),
                  ...['All', 'Easy', 'Medium', 'Hard'].map((diff) {
                    final selected = _difficultyFilter == diff;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: _PixelFilterPill(
                        label: diff,
                        selected: selected,
                        accentColor: diff == 'All'
                            ? null
                            : AppColors.difficultyColor(diff),
                        onTap: () => setState(() => _difficultyFilter = diff),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
          Expanded(
            child: checklistAsync.when(
              loading: () => const LeetCodeLoadingSkeleton(itemCount: 4),
              error: (err, _) => Center(
                child: Text(
                  'Error loading study plan: $err',
                  style: const TextStyle(color: AppColors.dangerRed),
                ),
              ),
              data: (items) {
                final filtered = items.where((item) {
                  if (_statusFilter == 'Todo' && item.isCompleted) {
                    return false;
                  }
                  if (_statusFilter == 'Solved' && !item.isCompleted) {
                    return false;
                  }
                  if (_difficultyFilter != 'All' &&
                      item.difficulty != _difficultyFilter) {
                    return false;
                  }
                  return true;
                }).toList();

                if (filtered.isEmpty) {
                  return LeetCodeEmptyState(
                    icon: Icons.checklist_rounded,
                    title: items.isEmpty
                        ? 'Study Plan Empty'
                        : 'No Matching Problems',
                    subtitle: items.isEmpty
                        ? 'Enter any LeetCode problem number to save it to your Study Plan.'
                        : 'Try adjusting your Todo/Solved or difficulty filters above.',
                    action: uid != null && items.isEmpty
                        ? NothingPillButton(
                            label: 'ADD FIRST PROBLEM',
                            icon: Icons.add_rounded,
                            expand: false,
                            onPressed: () => _openNumberOnlyEditor(uid: uid),
                          )
                        : null,
                  );
                }

                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 164),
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
                                      'STS',
                                      style: AppTheme.mono(
                                        color: n.textMuted,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'PROBLEM',
                                      style: AppTheme.mono(
                                        color: n.textMuted,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    'LVL',
                                    style: AppTheme.mono(
                                      color: n.textMuted,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            ...List.generate(filtered.length, (index) {
                              final item = filtered[index];
                              return Dismissible(
                                key: ValueKey(item.id),
                                direction: DismissDirection.endToStart,
                                background: Container(
                                  alignment: Alignment.centerRight,
                                  padding: const EdgeInsets.only(right: 20),
                                  color: AppColors.dangerRed
                                      .withValues(alpha: 0.2),
                                  child: const Icon(
                                    Icons.delete_outline_rounded,
                                    color: AppColors.dangerRed,
                                  ),
                                ),
                                onDismissed: (_) async {
                                  if (uid == null) return;
                                  await ref
                                      .read(firebaseServiceProvider)
                                      .deleteChecklistItem(uid: uid, item: item);
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 11,
                                  ),
                                  decoration: BoxDecoration(
                                    color: index.isOdd ? n.recessed : n.card,
                                    border: index == 0
                                        ? null
                                        : Border(
                                            top: BorderSide(color: n.border),
                                          ),
                                  ),
                                  child: Row(
                                    children: [
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        onPressed: uid == null
                                            ? null
                                            : () =>
                                                _onToggleComplete(uid, item),
                                        icon: Icon(
                                          item.isCompleted
                                              ? Icons.check_circle_rounded
                                              : Icons
                                                  .radio_button_unchecked_rounded,
                                          size: 20,
                                          color: item.isCompleted
                                              ? AppColors.solvedGreen
                                              : n.textMuted,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item.title,
                                              style: TextStyle(
                                                color: item.isCompleted
                                                    ? n.textMuted
                                                    : n.textPrimary,
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w600,
                                                decoration: item.isCompleted
                                                    ? TextDecoration.lineThrough
                                                    : null,
                                              ),
                                            ),
                                            if (item.tag != null) ...[
                                              const SizedBox(height: 4),
                                              LeetTopicTag(label: item.tag!),
                                            ],
                                          ],
                                        ),
                                      ),
                                      LeetDifficultyTag(
                                        difficulty: item.difficulty,
                                        compact: true,
                                      ),
                                      if (item.url != null)
                                        IconButton(
                                          tooltip: 'Open Problem',
                                          visualDensity: VisualDensity.compact,
                                          icon: Icon(
                                            Icons.open_in_new_rounded,
                                            size: 16,
                                            color: n.accent,
                                          ),
                                          onPressed: () async {
                                            final uri = Uri.tryParse(item.url!);
                                            if (uri != null) {
                                              await launchUrl(
                                                uri,
                                                mode: LaunchMode
                                                    .externalApplication,
                                              );
                                            }
                                          },
                                        ),
                                      if (uid != null)
                                        IconButton(
                                          tooltip: 'Change Problem Number',
                                          visualDensity: VisualDensity.compact,
                                          icon: Icon(
                                            Icons.edit_outlined,
                                            size: 16,
                                            color: n.textMuted,
                                          ),
                                          onPressed: () => _openNumberOnlyEditor(
                                            uid: uid,
                                            existing: item,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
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

class _StudyPlanNumberSheet extends ConsumerStatefulWidget {
  const _StudyPlanNumberSheet({
    required this.uid,
    required this.initialNumber,
    this.existing,
  });

  final String uid;
  final String initialNumber;
  final ChecklistItem? existing;

  @override
  ConsumerState<_StudyPlanNumberSheet> createState() =>
      _StudyPlanNumberSheetState();
}

class _StudyPlanNumberSheetState extends ConsumerState<_StudyPlanNumberSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _numberCtrl;
  Timer? _debounce;
  bool _lookingUp = false;
  bool _saving = false;
  LeetCodeProblemInfo? _resolved;
  String? _lookupError;

  @override
  void initState() {
    super.initState();
    _numberCtrl = TextEditingController(text: widget.initialNumber);
    if (widget.initialNumber.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _lookup(widget.initialNumber);
      });
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    FocusManager.instance.primaryFocus?.unfocus();
    _numberCtrl.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    final num = LeetCodeLookupService.normalizeNumber(v);
    if (num.isEmpty) {
      setState(() {
        _lookingUp = false;
        _resolved = null;
        _lookupError = null;
      });
      return;
    }
    setState(() {
      _lookingUp = true;
      _lookupError = null;
    });
    _debounce = Timer(const Duration(milliseconds: 220), () => _lookup(num));
  }

  Future<void> _lookup(String raw) async {
    final num = LeetCodeLookupService.normalizeNumber(raw);
    if (num.isEmpty) return;
    final info =
        await ref.read(leetcodeLookupServiceProvider).lookupByNumber(num);
    if (!mounted) return;
    if (LeetCodeLookupService.normalizeNumber(_numberCtrl.text) != num) return;
    setState(() {
      _lookingUp = false;
      _resolved = info;
      _lookupError =
          info == null ? 'PROBLEM #$num NOT FOUND IN CATALOG' : null;
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final num = LeetCodeLookupService.normalizeNumber(_numberCtrl.text);
    var problem = _resolved;
    if (problem == null || problem.number != num) {
      setState(() => _lookingUp = true);
      problem =
          await ref.read(leetcodeLookupServiceProvider).lookupByNumber(num);
      if (mounted) {
        setState(() {
          _lookingUp = false;
          _resolved = problem;
          _lookupError = problem == null
              ? 'PROBLEM #$num NOT FOUND IN CATALOG'
              : null;
        });
      }
    }
    if (problem == null) return;

    setState(() => _saving = true);
    try {
      final service = ref.read(firebaseServiceProvider);
      final fullTitle = '${problem.number}. ${problem.title}';
      final primaryTopic =
          problem.topics.isNotEmpty ? problem.topics.take(2).join(', ') : null;

      if (widget.existing == null) {
        await service.addChecklistItem(
          uid: widget.uid,
          title: fullTitle,
          difficulty: problem.difficulty,
          url: problem.url,
          tag: primaryTopic,
        );
      } else {
        await service.updateChecklistItem(
          uid: widget.uid,
          item: widget.existing!.copyWith(
            title: fullTitle,
            difficulty: problem.difficulty,
            url: problem.url,
            tag: primaryTopic,
          ),
        );
      }
      if (mounted) {
        FocusManager.instance.primaryFocus?.unfocus();
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Save failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          FocusManager.instance.primaryFocus?.unfocus();
        }
      },
      child: Padding(
        padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 24,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: n.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              widget.existing == null ? 'ADD TO STUDY PLAN' : 'UPDATE PROBLEM',
              style: AppTheme.pixelDisplay(
                color: n.textPrimary,
                fontSize: 17.5,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'ENTER PROBLEM # TO AUTO-FILL DETAILS',
              style: AppTheme.mono(color: n.textMuted, fontSize: 10.5),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _numberCtrl,
              autofocus: !kIsWeb,
              keyboardType: TextInputType.number,
              onChanged: _onChanged,
              decoration: InputDecoration(
                labelText: 'LeetCode Problem Number *',
                hintText: 'e.g. 146',
                prefixIcon: Icon(Icons.tag_rounded, color: n.accent, size: 20),
                suffixIcon: _lookingUp
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : (_resolved != null
                        ? const Icon(
                            Icons.check_box_rounded,
                            color: AppColors.solvedGreen,
                            size: 20,
                          )
                        : null),
              ),
              validator: (v) {
                if (LeetCodeLookupService.normalizeNumber(v ?? '').isEmpty) {
                  return 'Enter a LeetCode problem number';
                }
                return null;
              },
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutQuart,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 140),
                switchInCurve: Curves.easeOutCubic,
                layoutBuilder: (currentChild, _) =>
                    currentChild ?? const SizedBox.shrink(),
                child: _lookupError != null
                    ? Padding(
                        key: ValueKey('err_$_lookupError'),
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                          _lookupError!,
                          style: AppTheme.mono(
                            color: AppColors.dangerRed,
                            fontSize: 11,
                          ),
                        ),
                      )
                    : (_resolved != null
                        ? Padding(
                            key: ValueKey('res_${_resolved!.number}'),
                            padding: const EdgeInsets.only(top: 12),
                            child: NothingSlideIn(
                              offsetY: 8,
                              child: LeetCodeCard(
                                backgroundColor: n.recessed,
                                showDotMatrix: true,
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            '${_resolved!.number}. ${_resolved!.title}',
                                            style: TextStyle(
                                              color: n.textPrimary,
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        LeetDifficultyTag(
                                          difficulty: _resolved!.difficulty,
                                          compact: true,
                                        ),
                                      ],
                                    ),
                                    if (_resolved!.topics.isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: _resolved!.topics
                                            .map((t) => LeetTopicTag(label: t))
                                            .toList(),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          )
                        : const SizedBox.shrink()),
              ),
            ),
            const SizedBox(height: 18),
            ElevatedButton(
              onPressed: (_saving || _lookingUp) ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2.2),
                    )
                  : Text(
                      widget.existing == null
                          ? 'ADD TO STUDY PLAN'
                          : 'SAVE CHANGES',
                    ),
            ),
          ],
        ),
      ),
    ),
    );
  }
}

class _PixelFilterPill extends StatelessWidget {
  const _PixelFilterPill({
    required this.label,
    required this.selected,
    this.accentColor,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color? accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    final activeColor = accentColor ?? n.accent;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? activeColor.withValues(alpha: 0.16)
              : n.recessed,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? activeColor.withValues(alpha: 0.75) : n.border,
          ),
        ),
        child: Text(
          label.toUpperCase(),
          style: AppTheme.mono(
            color: selected ? activeColor : n.textSecondary,
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
