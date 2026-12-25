import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';
import 'status_labels.dart';

/// Shared building blocks so every screen uses the same hierarchy,
/// spacing and colour roles (ADR-024).

/// Background and foreground colours for a [StatusTone].
(Color, Color) toneColors(BuildContext context, StatusTone tone) {
  final colors = Theme.of(context).colorScheme;
  final isLight = Theme.of(context).brightness == Brightness.light;
  return switch (tone) {
    StatusTone.neutral => (colors.surfaceContainer, colors.onSurfaceVariant),
    StatusTone.info => (colors.secondaryContainer, colors.onSecondaryContainer),
    StatusTone.success => (colors.primaryContainer, colors.onPrimaryContainer),
    StatusTone.warning =>
      isLight
          ? (AppColors.warningLight, AppColors.onWarningLight)
          : (AppColors.warningDark, AppColors.onWarningDark),
    StatusTone.danger => (colors.errorContainer, colors.onErrorContainer),
  };
}

/// Large screen title with an optional one-line explanation. Used at the top
/// of each tab so people always know where they are.
class ScreenTitle extends StatelessWidget {
  const ScreenTitle({required this.title, this.subtitle, super.key});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: theme.textTheme.headlineMedium),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              subtitle!,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Title for a group of content, with an optional count or action.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    required this.title,
    this.subtitle,
    this.trailing,
    this.padding = const EdgeInsets.only(bottom: AppSpacing.md),
    super.key,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(title, style: theme.textTheme.titleLarge),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    subtitle!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: AppSpacing.md),
            trailing!,
          ],
        ],
      ),
    );
  }
}

/// Small count pill, for example next to a section title.
class CountPill extends StatelessWidget {
  const CountPill(this.count, {this.tone = StatusTone.neutral, super.key});

  final int count;
  final StatusTone tone;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = toneColors(context, tone);
    return Container(
      constraints: const BoxConstraints(minWidth: 28),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: AppRadii.pillRadius,
      ),
      child: Text(
        '$count',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: foreground,
          fontWeight: FontWeight.w700,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

/// Rounded-square icon on a tinted background.
class IconTile extends StatelessWidget {
  const IconTile({
    required this.icon,
    this.tone = StatusTone.success,
    this.size = 44,
    super.key,
  });

  final IconData icon;
  final StatusTone tone;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = toneColors(context, tone);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(icon, size: size * 0.5, color: foreground),
    );
  }
}

/// Inline message with an icon: information, success, warning or error.
/// Announced to screen readers when it appears.
class Callout extends StatelessWidget {
  const Callout({
    required this.message,
    this.icon,
    this.tone = StatusTone.info,
    this.title,
    super.key,
  });

  final String message;
  final String? title;
  final IconData? icon;
  final StatusTone tone;

  IconData get _defaultIcon => switch (tone) {
    StatusTone.danger => Icons.error_outline_rounded,
    StatusTone.warning => Icons.schedule_rounded,
    StatusTone.success => Icons.check_circle_outline_rounded,
    _ => Icons.info_outline_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (background, foreground) = toneColors(context, tone);
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: background,
          borderRadius: AppRadii.controlRadius,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon ?? _defaultIcon, size: 20, color: foreground),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (title != null)
                    Text(
                      title!,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: foreground,
                      ),
                    ),
                  Text(
                    message,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: foreground,
                    ),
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

/// A card that groups related rows (settings, menu items) with hairline
/// dividers between them, as in platform settings screens.
class GroupedCard extends StatelessWidget {
  const GroupedCard({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var index = 0; index < children.length; index++) ...[
            if (index > 0)
              const Divider(indent: AppSpacing.lg, endIndent: AppSpacing.lg),
            children[index],
          ],
        ],
      ),
    );
  }
}

/// A row in a [GroupedCard]: icon tile, title, optional subtitle and a
/// chevron when it opens something.
class GroupedTile extends StatelessWidget {
  const GroupedTile({
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.tone = StatusTone.neutral,
    this.destructive = false,
    this.trailing,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final StatusTone tone;
  final bool destructive;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListTile(
      onTap: onTap,
      leading: IconTile(
        icon: icon,
        size: 36,
        tone: destructive ? StatusTone.danger : tone,
      ),
      title: Text(
        title,
        style: destructive ? TextStyle(color: colors.error) : null,
      ),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing:
          trailing ??
          (onTap == null
              ? null
              : Icon(Icons.chevron_right_rounded, color: colors.outline)),
    );
  }
}

/// Branded green surface with faint tennis-court lines, for the one hero
/// element on a screen.
class BrandHero extends StatelessWidget {
  const BrandHero({
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.xl),
    this.borderRadius,
    this.shadow = true,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final BorderRadius? borderRadius;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius ?? AppRadii.heroRadius;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: const LinearGradient(
          colors: [AppColors.brandBright, AppColors.brand, AppColors.brandDeep],
          stops: [0, 0.45, 1],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: shadow ? AppShadows.raised(AppColors.brand) : null,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: CustomPaint(
          painter: const CourtLinesPainter(),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Faint tennis-court markings drawn behind hero content.
class CourtLinesPainter extends CustomPainter {
  const CourtLinesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = Colors.white.withValues(alpha: 0.07)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final w = size.width;
    final h = size.height;
    // Outer court, singles sidelines, service line and centre service line,
    // drawn oversized and offset to the right so they read as texture.
    final court = Rect.fromLTWH(w * 0.42, -h * 0.25, w * 0.9, h * 1.5);
    canvas.drawRect(court, line);
    final inset = court.width * 0.12;
    canvas
      ..drawLine(
        Offset(court.left + inset, court.top),
        Offset(court.left + inset, court.bottom),
        line,
      )
      ..drawLine(
        Offset(court.right - inset, court.top),
        Offset(court.right - inset, court.bottom),
        line,
      );
    final service = court.top + court.height * 0.62;
    canvas
      ..drawLine(
        Offset(court.left + inset, service),
        Offset(court.right - inset, service),
        line,
      )
      ..drawLine(
        Offset(court.center.dx, court.top),
        Offset(court.center.dx, service),
        line,
      );
    // A soft lime glow in the top-right corner.
    final glow = Paint()
      ..shader = RadialGradient(
        colors: [
          AppColors.accent.withValues(alpha: 0.22),
          AppColors.accent.withValues(alpha: 0),
        ],
      ).createShader(Rect.fromCircle(center: Offset(w, 0), radius: w * 0.55));
    canvas.drawCircle(Offset(w, 0), w * 0.55, glow);
  }

  @override
  bool shouldRepaint(CourtLinesPainter oldDelegate) => false;
}

/// White translucent chip used on [BrandHero].
class HeroChip extends StatelessWidget {
  const HeroChip({required this.label, this.icon, super.key});

  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: AppRadii.pillRadius,
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: AppColors.accent),
            const SizedBox(width: AppSpacing.sm),
          ],
          Flexible(
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}

/// Grey placeholder bar for loading skeletons.
class SkeletonBar extends StatelessWidget {
  const SkeletonBar({required this.width, this.height = 12, super.key});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        borderRadius: AppRadii.pillRadius,
      ),
    );
  }
}
