import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_providers.dart';
import '../services/firebase_service.dart';
import '../theme/app_theme.dart';
import '../widgets/leetcode_card.dart';
import '../widgets/nothing_primitives.dart';
import 'admin_screen.dart';
import 'checklist_screen.dart';
import 'dashboard_screen.dart';
import 'friends_screen.dart';
import 'profile_screen.dart';

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  late final PageController _pageController;
  bool _animatingToSection = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      FocusManager.instance.primaryFocus?.unfocus();
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  List<AppSection> _sectionsForRole(bool isAdmin) {
    return <AppSection>[
      AppSection.progress,
      AppSection.problems,
      AppSection.ranking,
      if (isAdmin) AppSection.admin,
      AppSection.profile,
    ];
  }

  Future<void> _slideToSection(
    AppSection target,
    List<AppSection> sections,
  ) async {
    final idx = sections.indexOf(target);
    if (idx < 0 || !_pageController.hasClients) return;
    final currentPage = _pageController.page?.round() ?? 0;
    if (currentPage == idx) return;

    _animatingToSection = true;
    try {
      await _pageController.animateToPage(
        idx,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutQuart,
      );
    } finally {
      _animatingToSection = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(currentUserProfileProvider);
    final profile = profileAsync.valueOrNull;

    if (profileAsync.isLoading && profile == null) {
      return const Scaffold(
        body: SafeArea(child: LeetCodeLoadingSkeleton(itemCount: 5)),
      );
    }

    if (profile != null && !profile.isActive) {
      return Scaffold(
        body: SafeArea(
          child: LeetCodeEmptyState(
            icon: Icons.block_rounded,
            title: 'Account Deactivated',
            subtitle:
                'Your cohort membership has been deactivated by an admin. Contact your squad admin to regain access.',
            action: NothingPillButton(
              label: 'SIGN OUT',
              icon: Icons.logout_rounded,
              variant: NothingPillVariant.secondary,
              expand: false,
              onPressed: () => ref.read(firebaseServiceProvider).signOut(),
            ),
          ),
        ),
      );
    }

    if (profile != null &&
        (profile.leetcodeHandle == null ||
            profile.leetcodeHandle!.trim().isEmpty)) {
      return _MandatoryHandleGate(uid: profile.uid);
    }

    final hasConsole = profile?.hasConsoleAccess ?? false;
    final sections = _sectionsForRole(hasConsole);
    final rawSection = ref.watch(activeSectionProvider);
    final activeSection =
        (!hasConsole && rawSection == AppSection.admin)
            ? AppSection.progress
            : rawSection;

    ref.listen<AppSection>(activeSectionProvider, (prev, next) {
      final safeTarget =
          (!hasConsole && next == AppSection.admin) ? AppSection.progress : next;
      _slideToSection(safeTarget, sections);
    });

    final pages = sections.map((s) {
      switch (s) {
        case AppSection.progress:
          return const DashboardScreen();
        case AppSection.problems:
          return const ChecklistScreen();
        case AppSection.ranking:
          return const FriendsScreen();
        case AppSection.admin:
          return const AdminScreen();
        case AppSection.profile:
          return const ProfileScreen();
      }
    }).toList();

    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          PageView.builder(
            controller: _pageController,
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            itemCount: pages.length,
            onPageChanged: (index) {
              if (_animatingToSection) return;
              if (index >= 0 && index < sections.length) {
                ref.read(activeSectionProvider.notifier).state = sections[index];
              }
            },
            itemBuilder: (context, index) {
              return AnimatedBuilder(
                animation: _pageController,
                child: pages[index],
                builder: (context, child) {
                  double pageOffset = 0.0;
                  if (_pageController.position.haveDimensions) {
                    final current = _pageController.page ??
                        _pageController.initialPage.toDouble();
                    pageOffset = (current - index).abs().clamp(0.0, 1.0);
                  }
                  final opacity = (1.0 - pageOffset * 0.35).clamp(0.65, 1.0);
                  final scale = (1.0 - pageOffset * 0.03).clamp(0.97, 1.0);
                  return Opacity(
                    opacity: opacity,
                    child: Transform.scale(
                      scale: scale,
                      child: child,
                    ),
                  );
                },
              );
            },
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _FloatingNothingNavBar(
              sections: sections,
              activeSection: activeSection,
              onSelect: (section) {
                HapticFeedback.selectionClick();
                ref.read(activeSectionProvider.notifier).state = section;
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _FloatingNothingNavBar extends StatelessWidget {
  const _FloatingNothingNavBar({
    required this.sections,
    required this.activeSection,
    required this.onSelect,
  });

  final List<AppSection> sections;
  final AppSection activeSection;
  final ValueChanged<AppSection> onSelect;

  IconData _iconFor(AppSection s) {
    switch (s) {
      case AppSection.progress:
        return Icons.grid_view_outlined;
      case AppSection.problems:
        return Icons.checklist_rounded;
      case AppSection.ranking:
        return Icons.people_outline_rounded;
      case AppSection.admin:
        return Icons.shield_outlined;
      case AppSection.profile:
        return Icons.person_outline_rounded;
    }
  }

  String _tooltipFor(AppSection s) {
    switch (s) {
      case AppSection.progress:
        return 'Dashboard';
      case AppSection.problems:
        return 'Saved';
      case AppSection.ranking:
        return 'Squad';
      case AppSection.admin:
        return 'Admin';
      case AppSection.profile:
        return 'Profile';
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    return SafeArea(
      top: false,
      child: Center(
        child: Container(
          margin: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          constraints: const BoxConstraints(maxWidth: 420),
          decoration: BoxDecoration(
            color: n.card.withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: n.border, width: 1),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: sections.map((s) {
              final selected = s == activeSection;
              return Expanded(
                child: Tooltip(
                  message: _tooltipFor(s),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () => onSelect(s),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _iconFor(s),
                            size: 21,
                            color: selected ? n.textPrimary : n.textSecondary,
                          ),
                          const SizedBox(height: 4),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutCubic,
                            width: selected ? 5 : 0,
                            height: selected ? 5 : 0,
                            decoration: const BoxDecoration(
                              color: AppColors.nothingRed,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}

class _MandatoryHandleGate extends ConsumerStatefulWidget {
  const _MandatoryHandleGate({required this.uid});

  final String uid;

  @override
  ConsumerState<_MandatoryHandleGate> createState() =>
      _MandatoryHandleGateState();
}

class _MandatoryHandleGateState extends ConsumerState<_MandatoryHandleGate> {
  final _formKey = GlobalKey<FormState>();
  final _handleCtrl = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _handleCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _saving = true);
    try {
      await ref.read(firebaseServiceProvider).updateLeetCodeHandle(
            uid: widget.uid,
            leetcodeHandle: _handleCtrl.text,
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
          SnackBar(content: Text('Failed to save LeetCode username: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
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
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: NothingSlideIn(
                child: NothingCard(
                  padding: const EdgeInsets.all(24),
                  showDotGrid: true,
                  child: Form(
                    key: _formKey,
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
                            Expanded(
                              child: Text(
                                'LEETCODE HANDLE REQUIRED',
                                style: AppTheme.pixelDisplay(
                                  color: n.textPrimary,
                                  fontSize: 17,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Every cohort member must link their LeetCode profile username before continuing.',
                          style: TextStyle(
                            color: n.textSecondary,
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _handleCtrl,
                          autofocus: !kIsWeb,
                          decoration: const InputDecoration(
                            labelText: 'LeetCode Profile Username *',
                            hintText: 'e.g. mohit_codes',
                            prefixIcon:
                                Icon(Icons.alternate_email_rounded, size: 19),
                          ),
                          validator: (v) {
                            final cleaned = (v ?? '')
                                .trim()
                                .replaceFirst(RegExp(r'^@+'), '');
                            if (cleaned.length < 2 || cleaned.contains(' ')) {
                              return 'Enter a valid LeetCode username (no spaces)';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 18),
                        NothingPillButton(
                          label: 'SAVE & CONTINUE',
                          loading: _saving,
                          onPressed: _save,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
