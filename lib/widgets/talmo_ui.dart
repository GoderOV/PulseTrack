import 'dart:math' as math;
import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'info_button.dart';

/// Talmo-inspired page heading with subtle highlighter swipe, subtitle, info `!` button, and optional trailing pill.
class TalmoPageHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final InfoIconButton? infoButton;
  final Widget? trailing;

  const TalmoPageHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.infoButton,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final c = PlannerColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.end,
        spacing: 16,
        runSpacing: 10,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Stack(
                    children: [
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 3,
                        child: Container(
                          height: 11,
                          decoration: BoxDecoration(
                            color: c.mark,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w600,
                          color: c.ink,
                          letterSpacing: -0.85,
                          height: 1.08,
                        ),
                      ),
                    ],
                  ),
                  if (infoButton != null) ...[
                    const SizedBox(width: 10),
                    infoButton!,
                  ],
                ],
              ),
              const SizedBox(height: 5),
              Text(
                subtitle,
                style: TextStyle(fontSize: 13, color: c.muted, fontWeight: FontWeight.w500),
              ),
            ],
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Compact Talmo KPI card (never balloons into a giant empty square on wide desktop!).
class TalmoKpiCard extends StatelessWidget {
  final bool inverted;
  final IconData icon;
  final String label;
  final String value;
  final double? numericTarget;
  final String numericSuffix;
  final String delta;
  final bool deltaPositive;
  final VoidCallback? onTap;

  const TalmoKpiCard({
    super.key,
    this.inverted = false,
    required this.icon,
    required this.label,
    required this.value,
    this.numericTarget,
    this.numericSuffix = '',
    required this.delta,
    this.deltaPositive = true,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = PlannerColors.of(context);
    final fg = inverted ? c.inkCardText : c.ink;
    final muted = inverted ? c.inkCardMuted : c.muted;
    final dColor = inverted
        ? (deltaPositive ? const Color(0xFF6AD092) : const Color(0xFFF08A80))
        : (deltaPositive ? c.good : c.bad);

    final content = Container(
      constraints: const BoxConstraints(minHeight: 112),
      decoration: c.card(inverted: inverted, radius: 22),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: muted),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.2, fontWeight: FontWeight.w600, color: muted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (numericTarget != null)
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: numericTarget!),
              duration: const Duration(milliseconds: 520),
              curve: Curves.easeOutCubic,
              builder: (_, val, __) => Text(
                '${val.round()}$numericSuffix',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w600, color: fg, letterSpacing: -0.6, fontFeatures: const [FontFeature.tabularFigures()]),
              ),
            )
          else
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w600, color: fg, letterSpacing: -0.6, fontFeatures: const [FontFeature.tabularFigures()]),
            ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(color: dColor.withOpacity(0.14), borderRadius: BorderRadius.circular(99)),
            child: Text(
              delta,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.2, fontWeight: FontWeight.w600, color: dColor),
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return content;
    return InkWell(onTap: onTap, borderRadius: BorderRadius.circular(22), child: content);
  }
}

/// Animated rounded progress meter bar (light & dark cohesive).
class AnimatedProgressBar extends StatelessWidget {
  final String label;
  final double progress; // 0..1
  final String? valueText;
  final Color? color;
  final double height;
  final bool inverted;

  const AnimatedProgressBar({
    super.key,
    required this.label,
    required this.progress,
    this.valueText,
    this.color,
    this.height = 9,
    this.inverted = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = PlannerColors.of(context);
    final clamped = progress.clamp(0.0, 1.0);
    final fillColor = color ?? (clamped >= 0.7 ? c.good : (inverted ? c.inkCardFill : c.ink));
    final trackColor = inverted ? c.inkCardTrack : c.well;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.8, fontWeight: FontWeight.w600, color: inverted ? c.inkCardText : c.ink),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              valueText ?? '${(clamped * 100).round()}%',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: inverted ? c.inkCardMuted : c.muted,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: clamped),
          duration: const Duration(milliseconds: 520),
          curve: Curves.easeOutCubic,
          builder: (_, val, __) => ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: val,
              minHeight: height,
              backgroundColor: trackColor,
              color: fillColor,
            ),
          ),
        ),
      ],
    );
  }
}

/// Circular reveal clip-path for Talmo-style theme toggle animation.
class CircularRevealClipper extends CustomClipper<Path> {
  final double fraction;
  final Offset center;

  CircularRevealClipper({required this.fraction, required this.center});

  @override
  Path getClip(Size size) {
    final maxR = math.sqrt(
      math.pow(math.max(center.dx, size.width - center.dx), 2) +
          math.pow(math.max(center.dy, size.height - center.dy), 2),
    );
    return Path()..addOval(Rect.fromCircle(center: center, radius: maxR * fraction));
  }

  @override
  bool shouldReclip(covariant CircularRevealClipper oldClipper) =>
      oldClipper.fraction != fraction || oldClipper.center != center;
}
