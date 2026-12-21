import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/checklist_item.dart';
import '../models/cohort_assignment.dart';
import '../providers/app_providers.dart';
import '../services/leetcode_lookup_service.dart';
import '../theme/app_theme.dart';
import '../utils/week_helper.dart';
import 'leetcode_badges.dart';
import 'leetcode_card.dart';
import 'nothing_primitives.dart';

class LogQuestionSheet extends ConsumerStatefulWidget {
  const LogQuestionSheet({
    super.key,
    required this.uid,
    this.fromChecklistItem,
    this.fromCohortAssignment,
  });

  final String uid;
  final ChecklistItem? fromChecklistItem;
  final CohortAssignment? fromCohortAssignment;

  static Future<bool?> show(
    BuildContext context, {
    required String uid,
    ChecklistItem? fromChecklistItem,
    CohortAssignment? fromCohortAssignment,
  }) async {
    try {
      return await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => LogQuestionSheet(
          uid: uid,
          fromChecklistItem: fromChecklistItem,
          fromCohortAssignment: fromCohortAssignment,
        ),
      );
    } finally {
      FocusManager.instance.primaryFocus?.unfocus();
    }
  }

  @override
  ConsumerState<LogQuestionSheet> createState() => _LogQuestionSheetState();
}

class _LogQuestionSheetState extends ConsumerState<LogQuestionSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _numberController;
  late final TextEditingController _notesController;

  Timer? _debounce;
  bool _lookingUp = false;
  LeetCodeProblemInfo? _resolved;
  String? _lookupError;

  DateTime _selectedDate = DateTime.now();
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final item = widget.fromChecklistItem;
    final assignment = widget.fromCohortAssignment;
    String initialNumber = '';
    if (assignment != null && assignment.questionNumber.isNotEmpty) {
      initialNumber = assignment.questionNumber;
    } else if (item != null) {
      final match = RegExp(r'^(\d+)\.\s*(.+)$').firstMatch(item.title.trim());
      if (match != null) {
        initialNumber = match.group(1) ?? '';
      }
    }

    _numberController = TextEditingController(text: initialNumber);
    _notesController = TextEditingController();

    if (initialNumber.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _lookupProblem(initialNumber);
      });
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    FocusManager.instance.primaryFocus?.unfocus();
    _numberController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _onNumberChanged(String value) {
    _debounce?.cancel();
    final normalized = LeetCodeLookupService.normalizeNumber(value);
    if (normalized.isEmpty) {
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

    _debounce = Timer(const Duration(milliseconds: 220), () {
      _lookupProblem(normalized);
    });
  }

  Future<void> _lookupProblem(String rawNumber) async {
    final normalized = LeetCodeLookupService.normalizeNumber(rawNumber);
    if (normalized.isEmpty) return;

    final info =
        await ref.read(leetcodeLookupServiceProvider).lookupByNumber(normalized);

    if (!mounted) return;
    if (LeetCodeLookupService.normalizeNumber(_numberController.text) !=
        normalized) {
      return;
    }

    setState(() {
      _lookingUp = false;
      _resolved = info;
      _lookupError = info == null
          ? 'PROBLEM #$normalized NOT FOUND IN CATALOG'
          : null;
    });
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(now.year - 1, now.month, now.day),
      lastDate: now,
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final normalized =
        LeetCodeLookupService.normalizeNumber(_numberController.text);
    var problem = _resolved;
    if (problem == null || problem.number != normalized) {
      setState(() => _lookingUp = true);
      problem = await ref
          .read(leetcodeLookupServiceProvider)
          .lookupByNumber(normalized);
      if (mounted) {
        setState(() {
          _lookingUp = false;
          _resolved = problem;
          _lookupError = problem == null
              ? 'PROBLEM #$normalized NOT FOUND IN CATALOG'
              : null;
        });
      }
    }

    if (problem == null) return;

    setState(() => _submitting = true);
    try {
      await ref.read(firebaseServiceProvider).logSolvedQuestion(
            uid: widget.uid,
            title: problem.title,
            questionNumber: problem.number,
            difficulty: problem.difficulty,
            tags: problem.topics,
            url: problem.url,
            notes: _notesController.text,
            solvedDate: _selectedDate,
            checklistItemIdToComplete: widget.fromChecklistItem?.id,
            cohortAssignmentIdToComplete: widget.fromCohortAssignment?.id,
          );
      if (mounted) {
        FocusManager.instance.primaryFocus?.unfocus();
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to submit solve: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final isToday = WeekHelper.toDateKey(_selectedDate) == WeekHelper.todayKey();

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          FocusManager.instance.primaryFocus?.unfocus();
        }
      },
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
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
              const SizedBox(height: 16),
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
                          widget.fromChecklistItem != null ||
                                  widget.fromCohortAssignment != null
                              ? 'COMPLETE PROBLEM'
                              : 'LOG SUBMISSION',
                          style: AppTheme.pixelDisplay(
                            color: n.textPrimary,
                            fontSize: 18,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'ENTER PROBLEM # TO AUTO-ANALYZE',
                          style: AppTheme.mono(
                            color: n.textMuted,
                            fontSize: 10.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _numberController,
                autofocus: !kIsWeb && _numberController.text.isEmpty,
                keyboardType: TextInputType.number,
                onChanged: _onNumberChanged,
                decoration: InputDecoration(
                  labelText: 'Problem Number *',
                  hintText: 'e.g. 1, 42, 146, 200',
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
                  final normalized =
                      LeetCodeLookupService.normalizeNumber(v ?? '');
                  if (normalized.isEmpty) {
                    return 'Enter the LeetCode problem number';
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
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.dangerRed.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color:
                                    AppColors.dangerRed.withValues(alpha: 0.5),
                              ),
                            ),
                            child: Text(
                              _lookupError!,
                              style: AppTheme.mono(
                                color: AppColors.dangerRed,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        )
                      : (_resolved != null
                          ? Padding(
                              key: ValueKey('res_${_resolved!.number}'),
                              padding: const EdgeInsets.only(top: 12),
                              child: NothingSlideIn(
                                offsetY: 10,
                                child: LeetCodeCard(
                                  backgroundColor: n.recessed,
                                  borderColor: n.accent.withValues(alpha: 0.55),
                                  showDotMatrix: true,
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              '${_resolved!.number}. ${_resolved!.title}',
                                              style: TextStyle(
                                                color: n.textPrimary,
                                                fontSize: 15,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          LeetDifficultyTag(
                                            difficulty: _resolved!.difficulty,
                                          ),
                                        ],
                                      ),
                                      if (_resolved!.topics.isNotEmpty) ...[
                                        const SizedBox(height: 10),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 6,
                                          children: _resolved!.topics
                                              .map((t) => LeetTopicTag(label: t))
                                              .toList(),
                                        ),
                                      ],
                                      const SizedBox(height: 8),
                                      Text(
                                        _resolved!.url,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTheme.mono(
                                          color: n.textMuted,
                                          fontSize: 10.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            )
                          : const SizedBox.shrink()),
                ),
              ),

              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'SUBMISSION DATE',
                    style: AppTheme.mono(
                      color: n.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _pickDate,
                    icon: Icon(
                      Icons.calendar_today_rounded,
                      size: 14,
                      color: n.accent,
                    ),
                    label: Text(
                      isToday
                          ? 'TODAY (${WeekHelper.toDateKey(_selectedDate)})'
                          : WeekHelper.toDateKey(_selectedDate),
                      style: AppTheme.mono(
                        color: n.accent,
                        fontWeight: FontWeight.w700,
                        fontSize: 11.5,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _notesController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Notes / Complexity (optional)',
                  hintText: 'O(n) time, O(n) space hash map...',
                ),
              ),
              const SizedBox(height: 18),
              NothingPillButton(
                label: 'SUBMIT ACCEPTED',
                variant: NothingPillVariant.accent,
                loading: _submitting,
                onPressed: _lookingUp ? null : _submit,
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }
}
