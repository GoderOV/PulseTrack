import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Soft ambient mesh backdrop so frosted GlassCards have real light & depth to refract.
class LiquidGlassBackdrop extends StatelessWidget {
  final Widget child;
  const LiquidGlassBackdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final c = PlannerColors.of(context);
    final isDark = c.isDark;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeInOutCubic,
      color: c.bg,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Top-left ambient orb
          Positioned(
            top: -120,
            left: -80,
            child: _GlowOrb(
              size: 460,
              color: isDark ? const Color(0x383B82F6) : const Color(0x285B9BD5),
            ),
          ),
          // Top-right emerald orb
          Positioned(
            top: -90,
            right: -100,
            child: _GlowOrb(
              size: 420,
              color: isDark ? const Color(0x2822C55E) : const Color(0x2234A874),
            ),
          ),
          // Bottom-center slate-indigo orb
          Positioned(
            bottom: -160,
            left: 220,
            child: _GlowOrb(
              size: 520,
              color: isDark ? const Color(0x246366F1) : const Color(0x1E6C8EAD),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _GlowOrb extends StatelessWidget {
  final double size;
  final Color color;
  const _GlowOrb({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color, color.withValues(alpha: 0.0)],
          ),
        ),
      ),
    );
  }
}

/// Real frosted / liquid glass card with BackdropFilter blur & specular border sheen.
class GlassCard extends StatelessWidget {
  final Widget child;
  final bool inverted;
  final bool contrast;
  final double radius;
  final EdgeInsetsGeometry padding;
  final double blurSigma;

  const GlassCard({
    super.key,
    required this.child,
    this.inverted = false,
    this.contrast = false,
    this.radius = 24,
    this.padding = const EdgeInsets.all(20),
    this.blurSigma = 20,
  });

  @override
  Widget build(BuildContext context) {
    final c = PlannerColors.of(context);
    final isDark = c.isDark;

    final fillColors = contrast
        ? (isDark
            ? [const Color(0xF2EEF2F6), const Color(0xE8E2E8F0)]
            : [const Color(0xEE0F172A), const Color(0xE409111E)])
        : inverted
            ? [const Color(0xE60B1526), const Color(0xDC060D1A)]
            : isDark
                ? [const Color(0x9C152540), const Color(0x880E1A2E)]
                : [const Color(0xD4FFFFFF), const Color(0xBDF2F5F9)];

    final borderColor = contrast
        ? const Color(0x66FFFFFF)
        : inverted
            ? const Color(0x36FFFFFF)
            : (isDark ? const Color(0x2EFFFFFF) : const Color(0xAAFFFFFF));

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: c.shadow,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 360),
            curve: Curves.easeInOutCubic,
            padding: padding,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: fillColors,
              ),
              border: Border.all(color: borderColor, width: 1.15),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Real sliding pill navigation indicator using Stack + AnimatedPositioned!
class SlidingGlassNavBar extends StatelessWidget {
  final List<({IconData icon, String label})> items;
  final int activeIndex;
  final bool compact;
  final ValueChanged<int> onTap;

  const SlidingGlassNavBar({
    super.key,
    required this.items,
    required this.activeIndex,
    required this.compact,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = PlannerColors.of(context);
    final itemWidth = compact ? 44.0 : 108.0;
    const itemHeight = 38.0;
    const pad = 4.0;
    final clampedIdx = activeIndex.clamp(0, items.length - 1);

    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: const EdgeInsets.all(pad),
          decoration: BoxDecoration(
            color: c.isDark ? const Color(0xB81E2028) : const Color(0xD8FFFFFF),
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: c.isDark ? const Color(0x30FFFFFF) : const Color(0xAAFFFFFF), width: 1.1),
            boxShadow: c.shadow,
          ),
          child: SizedBox(
            width: items.length * itemWidth,
            height: itemHeight,
            child: Stack(
              children: [
                // Smoothly sliding pill thumb
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOutCubic,
                  left: clampedIdx * itemWidth,
                  top: 0,
                  width: itemWidth,
                  height: itemHeight,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 360),
                    decoration: BoxDecoration(
                      color: c.pillBg,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                // Foreground icons & labels
                Row(
                  children: List.generate(items.length, (i) {
                    final active = activeIndex == i;
                    final item = items[i];
                    return Tooltip(
                      message: item.label,
                      child: InkWell(
                        onTap: () => onTap(i),
                        borderRadius: BorderRadius.circular(99),
                        child: SizedBox(
                          width: itemWidth,
                          height: itemHeight,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(item.icon, size: 16.5, color: active ? c.pillFg : c.ink),
                              if (!compact) ...[
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    item.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.8,
                                      fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                                      color: active ? c.pillFg : c.ink,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Interactive circular Sleep Dial with slider (from Instagram prompt).
class InteractiveSleepDial extends StatelessWidget {
  final double hours;
  final ValueChanged<double> onChanged;
  final ValueChanged<double> onChangeEnd;
  final bool inverted;

  const InteractiveSleepDial({
    super.key,
    required this.hours,
    required this.onChanged,
    required this.onChangeEnd,
    this.inverted = true,
  });

  Color _sleepColor(double h) {
    if (h < 6.0) return const Color(0xFFEF4444);
    if (h < 7.0) return const Color(0xFFFACC15);
    if (h < 8.0) return const Color(0xFF84CC16);
    return const Color(0xFF16A34A);
  }

  String _sleepLabel(double h) {
    if (h < 6.0) return 'Мало (< 6 ч)';
    if (h < 7.0) return 'Ниже нормы';
    if (h < 8.0) return 'Хорошо (7–8 ч)';
    return 'Отлично (8+ ч)';
  }

  @override
  Widget build(BuildContext context) {
    final c = PlannerColors.of(context);
    final color = _sleepColor(hours);
    final fg = inverted ? c.inkCardText : c.ink;
    final muted = inverted ? c.inkCardMuted : c.muted;
    final pct = ((hours - 3.0) / 8.0).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            SizedBox(
              width: 82,
              height: 82,
              child: CustomPaint(
                painter: _DialPainter(progress: pct, color: color, trackColor: inverted ? c.inkCardTrack : c.well),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('${hours.toStringAsFixed(1)}', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: fg)),
                      Text('часов', style: TextStyle(fontSize: 9.5, color: muted)),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('СОН ЗА ДЕНЬ', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 0.9, color: muted)),
                  const SizedBox(height: 3),
                  Text(_sleepLabel(hours), style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: color)),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 4,
                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                      overlayShape: const RoundSliderOverlayShape(overlayRadius: 13),
                      activeTrackColor: color,
                      thumbColor: color,
                      inactiveTrackColor: inverted ? c.inkCardTrack : c.well,
                    ),
                    child: Slider(
                      value: hours.clamp(4.0, 11.0),
                      min: 4.0,
                      max: 11.0,
                      divisions: 14,
                      onChanged: onChanged,
                      onChangeEnd: onChangeEnd,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _DialPainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color trackColor;
  _DialPainter({required this.progress, required this.color, required this.trackColor});

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 8.0;
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    const startAngle = math.pi * 0.75;
    const sweepTotal = math.pi * 1.5;

    canvas.drawArc(
      rect,
      startAngle,
      sweepTotal,
      false,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = stroke,
    );
    canvas.drawArc(
      rect,
      startAngle,
      sweepTotal * progress,
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _DialPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

/// Animated Steps Ring widget with quick +1000 / reset / custom input.
class StepsProgressRing extends StatelessWidget {
  final int steps;
  final int goal;
  final ValueChanged<int> onUpdateSteps;

  const StepsProgressRing({
    super.key,
    required this.steps,
    required this.goal,
    required this.onUpdateSteps,
  });

  @override
  Widget build(BuildContext context) {
    final c = PlannerColors.of(context);
    final pct = (steps / math.max(1, goal)).clamp(0.0, 1.0);
    final ringColor = pct >= 1.0 ? c.good : c.accentBlue;

    return Row(
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: pct),
          duration: const Duration(milliseconds: 560),
          curve: Curves.easeOutCubic,
          builder: (_, val, __) => SizedBox(
            width: 74,
            height: 74,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 74,
                  height: 74,
                  child: CircularProgressIndicator(
                    value: val,
                    strokeWidth: 7,
                    backgroundColor: c.well,
                    color: ringColor,
                    strokeCap: StrokeCap.round,
                  ),
                ),
                Text('${(val * 100).round()}%', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: c.ink)),
              ],
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('ШАГИ СЕГОДНЯ', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: c.muted)),
              Text('$steps / $goal', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: c.ink)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                children: [
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), minimumSize: Size.zero),
                    onPressed: () => onUpdateSteps(steps + 1000),
                    child: const Text('+1 000', style: TextStyle(fontSize: 11.5)),
                  ),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), minimumSize: Size.zero),
                    onPressed: () => onUpdateSteps((steps - 1000).clamp(0, 100000)),
                    child: const Text('-1 000', style: TextStyle(fontSize: 11.5)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Subtle live ticking clock pill for Home screen.
class LiveClockBadge extends StatelessWidget {
  const LiveClockBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final c = PlannerColors.of(context);
    return StreamBuilder<DateTime>(
      stream: Stream.periodic(const Duration(seconds: 1), (_) => DateTime.now()),
      initialData: DateTime.now(),
      builder: (_, snap) {
        final now = snap.data ?? DateTime.now();
        final hh = now.hour.toString().padLeft(2, '0');
        final mm = now.minute.toString().padLeft(2, '0');
        final ss = now.second.toString().padLeft(2, '0');
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          decoration: BoxDecoration(
            color: c.isDark ? const Color(0xB820222A) : const Color(0xCCFFFFFF),
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: c.borderStrong),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 7, height: 7, decoration: BoxDecoration(color: c.good, shape: BoxShape.circle)),
              const SizedBox(width: 7),
              Text(
                '$hh:$mm:$ss',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: c.ink,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Subtle sparkle burst overlay played briefly when user finishes all daily items.
class CelebrationBurst extends StatefulWidget {
  final int trigger;
  const CelebrationBurst({super.key, required this.trigger});

  @override
  State<CelebrationBurst> createState() => _CelebrationBurstState();
}

class _CelebrationBurstState extends State<CelebrationBurst> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  final _rng = math.Random(42);
  late final List<({double angle, double speed, Color color, double size})> _particles;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
    const palette = [Color(0xFF22A055), Color(0xFF5FA2E3), Color(0xFFFACC15), Color(0xFFE05A47)];
    _particles = List.generate(
      18,
      (i) => (
        angle: (i / 18.0) * math.pi * 2 + _rng.nextDouble() * 0.2,
        speed: 45 + _rng.nextDouble() * 65,
        color: palette[i % palette.length],
        size: 4 + _rng.nextDouble() * 3.5,
      ),
    );
  }

  @override
  void didUpdateWidget(covariant CelebrationBurst oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.trigger != widget.trigger && widget.trigger > 0) {
      _ctrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (_, __) {
          if (_ctrl.value == 0 || _ctrl.value == 1) return const SizedBox.shrink();
          return CustomPaint(
            size: const Size(200, 120),
            painter: _BurstPainter(t: _ctrl.value, particles: _particles),
          );
        },
      ),
    );
  }
}

class _BurstPainter extends CustomPainter {
  final double t;
  final List<({double angle, double speed, Color color, double size})> particles;
  _BurstPainter({required this.t, required this.particles});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final eased = Curves.easeOutCubic.transform(t);
    final fade = (1 - t).clamp(0.0, 1.0);
    for (final p in particles) {
      final dist = p.speed * eased;
      final pt = Offset(center.dx + math.cos(p.angle) * dist, center.dy + math.sin(p.angle) * dist - eased * 14);
      canvas.drawCircle(pt, p.size * (1 - t * 0.5), Paint()..color = p.color.withValues(alpha: fade));
    }
  }

  @override
  bool shouldRepaint(covariant _BurstPainter oldDelegate) => oldDelegate.t != t;
}

/// Radial tick-mark score gauge (like "86 out of 100" in reference screenshot 132747).
class RadialTickGauge extends StatelessWidget {
  final int score;
  final String label;
  final double size;

  const RadialTickGauge({
    super.key,
    required this.score,
    this.label = 'из 100',
    this.size = 132,
  });

  @override
  Widget build(BuildContext context) {
    final c = PlannerColors.of(context);
    final clamped = score.clamp(0, 100);
    final activeColor = clamped >= 70 ? c.good : (clamped >= 40 ? c.accentBlue : c.warn);

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: clamped.toDouble()),
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeOutCubic,
      builder: (_, val, __) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _RadialTickPainter(
            fraction: (val / 100.0).clamp(0.0, 1.0),
            activeColor: activeColor,
            inactiveColor: c.well,
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${val.round()}',
                  style: TextStyle(
                    fontSize: size * 0.27,
                    fontWeight: FontWeight.w700,
                    color: c.ink,
                    letterSpacing: -1,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Text(label, style: TextStyle(fontSize: 11, color: c.muted, fontWeight: FontWeight.w500)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RadialTickPainter extends CustomPainter {
  final double fraction;
  final Color activeColor;
  final Color inactiveColor;

  _RadialTickPainter({required this.fraction, required this.activeColor, required this.inactiveColor});

  @override
  void paint(Canvas canvas, Size size) {
    const totalTicks = 48;
    final center = Offset(size.width / 2, size.height / 2);
    final outerR = size.width * 0.47;
    final innerR = size.width * 0.37;
    final activeTicks = (totalTicks * fraction).round();

    for (int i = 0; i < totalTicks; i++) {
      final angle = -math.pi / 2 + (2 * math.pi * i / totalTicks);
      final isOn = i < activeTicks;
      final p1 = Offset(center.dx + innerR * math.cos(angle), center.dy + innerR * math.sin(angle));
      final p2 = Offset(center.dx + outerR * math.cos(angle), center.dy + outerR * math.sin(angle));
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = isOn ? activeColor : inactiveColor
          ..strokeWidth = isOn ? 2.4 : 1.7
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RadialTickPainter oldDelegate) =>
      oldDelegate.fraction != fraction || oldDelegate.activeColor != activeColor;
}
