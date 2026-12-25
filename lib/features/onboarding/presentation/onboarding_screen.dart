import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_brand.dart';
import '../../../app/presentation/ui_kit.dart';
import '../../../app/theme/app_tokens.dart';
import '../application/onboarding_providers.dart';
import '../domain/onboarding_pages.dart';

/// Shows the intro on first launch, then the app.
class OnboardingGate extends ConsumerWidget {
  const OnboardingGate({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seen = ref.watch(onboardingSeenProvider);
    if (seen == false) {
      return OnboardingScreen(
        onDone: () => ref.read(onboardingSeenProvider.notifier).complete(),
      );
    }
    return child;
  }
}

/// Short swipeable intro to how the ladder works.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({required this.onDone, super.key});

  final VoidCallback onDone;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  var _page = 0;

  bool get _isLast => _page == onboardingPages.length - 1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _next() {
    if (_isLast) {
      widget.onDone();
      return;
    }
    _controller.nextPage(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final count = onboardingPages.length;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.page,
                AppSpacing.sm,
                AppSpacing.sm,
                0,
              ),
              child: Row(
                children: [
                  const AppBrandLockup(compact: true),
                  const Spacer(),
                  if (!_isLast)
                    TextButton(
                      onPressed: widget.onDone,
                      child: const Text('Skip'),
                    ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: count,
                onPageChanged: (page) => setState(() => _page = page),
                itemBuilder: (context, index) => _PageBody(
                  page: onboardingPages[index],
                  step: index + 1,
                  count: count,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.page,
                AppSpacing.md,
                AppSpacing.page,
                AppSpacing.page,
              ),
              child: Row(
                children: [
                  Semantics(
                    label: 'Page ${_page + 1} of $count',
                    excludeSemantics: true,
                    child: Row(
                      children: [
                        for (var i = 0; i < count; i++)
                          AnimatedContainer(
                            duration: AppMotion.medium,
                            curve: AppMotion.standard,
                            margin: const EdgeInsets.only(right: AppSpacing.xs),
                            width: i == _page ? 24 : 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: i == _page
                                  ? colors.primary
                                  : colors.outlineVariant,
                              borderRadius: AppRadii.pillRadius,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  FilledButton.icon(
                    onPressed: _next,
                    iconAlignment: IconAlignment.end,
                    icon: Icon(
                      _isLast
                          ? Icons.check_rounded
                          : Icons.arrow_forward_rounded,
                    ),
                    label: Text(_isLast ? 'Get started' : 'Next'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PageBody extends StatelessWidget {
  const _PageBody({
    required this.page,
    required this.step,
    required this.count,
  });

  final OnboardingPage page;
  final int step;
  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.page,
        vertical: AppSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BrandHero(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxl),
            child: Center(
              child: Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.25),
                    width: 1.5,
                  ),
                ),
                child: Icon(page.icon, size: 44, color: AppColors.accent),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xxl),
          Text(
            'STEP $step OF $count',
            style: theme.textTheme.labelMedium?.copyWith(
              color: colors.primary,
              letterSpacing: 1.4,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Semantics(
            header: true,
            child: Text(page.title, style: theme.textTheme.headlineLarge),
          ),
          const SizedBox(height: AppSpacing.xl),
          for (final point in page.points)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.lg),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    margin: const EdgeInsets.only(top: 1),
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.check_rounded,
                      size: 16,
                      color: colors.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(point, style: theme.textTheme.bodyLarge),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Opens the intro again from the profile.
Future<void> showHowTheLadderWorks(BuildContext context) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (routeContext) =>
          OnboardingScreen(onDone: () => Navigator.of(routeContext).pop()),
    ),
  );
}
