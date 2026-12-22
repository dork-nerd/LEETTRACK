import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/cohort_assignment.dart';
import '../models/user_profile.dart';
import '../providers/app_providers.dart';
import '../services/firebase_service.dart';
import '../services/leetcode_lookup_service.dart';
import '../theme/app_theme.dart';
import '../utils/week_helper.dart';
import 'leetcode_badges.dart';
import 'nothing_primitives.dart';
import 'presence_avatar.dart';

class CohortAssignmentSheet extends ConsumerStatefulWidget {
  const CohortAssignmentSheet({
    super.key,
    required this.adminProfile,
    required this.activeMembers,
    this.existing,
  });

  final UserProfile adminProfile;
  final List<UserProfile> activeMembers;
  final CohortAssignment? existing;

  static Future<bool?> show(
    BuildContext context, {
    required UserProfile adminProfile,
    required List<UserProfile> activeMembers,
    CohortAssignment? existing,
  }) async {
    try {
      return await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => CohortAssignmentSheet(
          adminProfile: adminProfile,
          activeMembers: activeMembers,
          existing: existing,
        ),
      );
    } finally {
      FocusManager.instance.primaryFocus?.unfocus();
    }
  }

  @override
  ConsumerState<CohortAssignmentSheet> createState() =>
      _CohortAssignmentSheetState();
}

class _CohortAssignmentSheetState extends ConsumerState<CohortAssignmentSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _numberCtrl;
  late final TextEditingController _noteCtrl;
  final _memberSearchCtrl = TextEditingController();

  Timer? _debounce;
  bool _lookingUp = false;
  LeetCodeProblemInfo? _resolved;
  String? _lookupError;

  bool _isForAll = true;
  final Set<String> _selectedUids = <String>{};
  String _memberQuery = '';
  String? _dueDateKey;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _numberCtrl = TextEditingController(text: existing?.questionNumber ?? '');
    _noteCtrl = TextEditingController(text: existing?.note ?? '');
    _isForAll = existing?.isForAll ?? true;
    if (existing != null && !existing.isForAll) {
      _selectedUids.addAll(existing.assignedToUids);
    }
    _dueDateKey = existing?.dueDateKey;

    if (existing != null && existing.questionNumber.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _lookup(existing.questionNumber);
      });
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    FocusManager.instance.primaryFocus?.unfocus();
    _numberCtrl.dispose();
    _noteCtrl.dispose();
    _memberSearchCtrl.dispose();
    super.dispose();
  }

  void _onNumberChanged(String raw) {
    _debounce?.cancel();
    final num = LeetCodeLookupService.normalizeNumber(raw);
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
    _debounce = Timer(const Duration(milliseconds: 200), () => _lookup(num));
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

  Future<void> _pickDueDate() async {
    final now = DateTime.now();
    final initial = _dueDateKey != null
        ? (WeekHelper.parseDateKey(_dueDateKey!) ?? now)
        : now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(now) ? now : initial,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2),
    );
    if (picked != null && mounted) {
      setState(() => _dueDateKey = WeekHelper.toDateKey(picked));
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_isForAll && _selectedUids.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Select at least one member or switch to All Members.'),
        ),
      );
      return;
    }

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
      if (widget.existing == null) {
        await service.createCohortAssignment(
          questionNumber: problem.number,
          title: problem.title,
          difficulty: problem.difficulty,
          url: problem.url,
          topics: problem.topics,
          note: _noteCtrl.text,
          isForAll: _isForAll,
          assignedToUids: _selectedUids.toList(),
          dueDateKey: _dueDateKey,
          createdByUid: widget.adminProfile.uid,
          createdByName: widget.adminProfile.username,
        );
      } else {
        await service.updateCohortAssignment(
          assignmentId: widget.existing!.id,
          questionNumber: problem.number,
          title: problem.title,
          difficulty: problem.difficulty,
          url: problem.url,
          topics: problem.topics,
          note: _noteCtrl.text,
          isForAll: _isForAll,
          assignedToUids: _selectedUids.toList(),
          dueDateKey: _dueDateKey,
        );
      }
      if (mounted) {
        FocusManager.instance.primaryFocus?.unfocus();
        Navigator.of(context).pop(true);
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
          SnackBar(content: Text('Failed to save assignment: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final sortedMembers = [...widget.activeMembers]
      ..sort((a, b) => a.username.toLowerCase().compareTo(b.username.toLowerCase()));
    final filteredMembers = sortedMembers.where((m) {
      if (_memberQuery.isEmpty) return true;
      return m.username.toLowerCase().contains(_memberQuery) ||
          (m.leetcodeHandle?.toLowerCase().contains(_memberQuery) ?? false) ||
          m.email.toLowerCase().contains(_memberQuery);
    }).toList();

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) FocusManager.instance.primaryFocus?.unfocus();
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
                const SizedBox(height: 14),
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
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.existing == null
                                ? 'ASSIGN COHORT PROBLEM'
                                : 'EDIT ASSIGNMENT',
                            style: AppTheme.pixelDisplay(
                              color: n.textPrimary,
                              fontSize: 17.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'TARGET EVERYONE OR SPECIFIC MEMBERS',
                            style: AppTheme.mono(
                              color: n.textMuted,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _numberCtrl,
                  autofocus: !kIsWeb && _numberCtrl.text.isEmpty,
                  keyboardType: TextInputType.number,
                  onChanged: _onNumberChanged,
                  decoration: InputDecoration(
                    labelText: 'LeetCode Problem Number *',
                    hintText: 'e.g. 1, 146, 4148',
                    prefixIcon:
                        Icon(Icons.tag_rounded, color: n.accent, size: 20),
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
                                Icons.check_circle_rounded,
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
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          )
                        : (_resolved != null
                            ? Padding(
                                key: ValueKey('res_${_resolved!.number}'),
                                padding: const EdgeInsets.only(top: 10),
                                child: NothingCard(
                                  backgroundColor: n.recessed,
                                  padding: const EdgeInsets.all(12),
                                  showDotGrid: true,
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
                                              .take(4)
                                              .map((t) => LeetTopicTag(label: t))
                                              .toList(),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              )
                            : const SizedBox.shrink()),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'ASSIGN TO',
                  style: AppTheme.mono(
                    color: n.textSecondary,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _ScopeTogglePill(
                        label: 'ALL (${widget.activeMembers.length})',
                        selected: _isForAll,
                        onTap: () => setState(() => _isForAll = true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _ScopeTogglePill(
                        label: _selectedUids.isEmpty
                            ? 'SPECIFIC'
                            : 'SPECIFIC (${_selectedUids.length})',
                        selected: !_isForAll,
                        onTap: () => setState(() => _isForAll = false),
                      ),
                    ),
                  ],
                ),
                if (!_isForAll) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _memberSearchCtrl,
                          onChanged: (v) => setState(
                            () => _memberQuery = v.trim().toLowerCase(),
                          ),
                          decoration: InputDecoration(
                            hintText: 'Filter members...',
                            prefixIcon: Icon(
                              Icons.search_rounded,
                              color: n.textMuted,
                              size: 18,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: () => setState(() {
                          _selectedUids.addAll(
                            sortedMembers.map((m) => m.uid),
                          );
                        }),
                        child: Text(
                          'ALL',
                          style: AppTheme.mono(
                            color: n.textPrimary,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => setState(_selectedUids.clear),
                        child: Text(
                          'CLEAR',
                          style: AppTheme.mono(
                            color: n.textMuted,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 200),
                    child: NothingCard(
                      backgroundColor: n.recessed,
                      padding: EdgeInsets.zero,
                      child: filteredMembers.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.all(16),
                              child: Center(
                                child: Text(
                                  'NO MATCHING MEMBERS',
                                  style: AppTheme.mono(
                                    color: n.textMuted,
                                    fontSize: 10.5,
                                  ),
                                ),
                              ),
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              itemCount: filteredMembers.length,
                              separatorBuilder: (_, _) => Divider(
                                height: 1,
                                color: n.border,
                              ),
                              itemBuilder: (_, i) {
                                final m = filteredMembers[i];
                                final checked = _selectedUids.contains(m.uid);
                                return InkWell(
                                  onTap: () => setState(() {
                                    if (checked) {
                                      _selectedUids.remove(m.uid);
                                    } else {
                                      _selectedUids.add(m.uid);
                                    }
                                  }),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 9,
                                    ),
                                    child: Row(
                                      children: [
                                        PresenceAvatar(
                                          initials: m.initials,
                                          status: m.presenceStatus(),
                                          radius: 15,
                                          cutoutColor: n.recessed,
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Flexible(
                                                    child: Text(
                                                      m.username,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        color: n.textPrimary,
                                                        fontSize: 13,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                    ),
                                                  ),
                                                  if (m.hasConsoleAccess) ...[
                                                    const SizedBox(width: 6),
                                                    LeetRoleBadge(role: m.role),
                                                  ],
                                                ],
                                              ),
                                              if (m.leetcodeHandle != null)
                                                Text(
                                                  '@${m.leetcodeHandle}',
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: AppTheme.mono(
                                                    color: n.textMuted,
                                                    fontSize: 9.5,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        Icon(
                                          checked
                                              ? Icons.check_circle_rounded
                                              : Icons
                                                  .radio_button_unchecked_rounded,
                                          color: checked
                                              ? AppColors.nothingRed
                                              : n.textMuted,
                                          size: 20,
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'DUE DATE (OPTIONAL)',
                      style: AppTheme.mono(
                        color: n.textSecondary,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton.icon(
                          onPressed: _pickDueDate,
                          icon: const Icon(
                            Icons.calendar_today_rounded,
                            size: 14,
                            color: AppColors.nothingRed,
                          ),
                          label: Text(
                            _dueDateKey ?? 'SET DATE',
                            style: AppTheme.mono(
                              color: AppColors.nothingRed,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (_dueDateKey != null)
                          IconButton(
                            tooltip: 'Clear Due Date',
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              Icons.close_rounded,
                              size: 16,
                              color: n.textMuted,
                            ),
                            onPressed: () => setState(() => _dueDateKey = null),
                          ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _noteCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Admin Note / Focus (optional)',
                    hintText: 'e.g. Solve using monotonic stack, no hints...',
                  ),
                ),
                const SizedBox(height: 18),
                NothingPillButton(
                  label: widget.existing == null
                      ? 'ASSIGN PROBLEM'
                      : 'SAVE CHANGES',
                  variant: NothingPillVariant.accent,
                  loading: _saving,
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

class _ScopeTogglePill extends StatelessWidget {
  const _ScopeTogglePill({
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
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: selected ? AppColors.nothingRedTint : n.recessed,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? AppColors.nothingRed.withValues(alpha: 0.75)
                : n.border,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          overflow: TextOverflow.ellipsis,
          style: AppTheme.mono(
            color: selected ? AppColors.nothingRed : n.textSecondary,
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
