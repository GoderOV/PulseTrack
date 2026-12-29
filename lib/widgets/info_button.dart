import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Circular `!` info button requested across every screen/section.
/// Tapping opens a clear, friendly dialog explaining what the screen does and how to use it.
class InfoIconButton extends StatelessWidget {
  final String title;
  final String summary;
  final List<String> howToUse;
  final String? note;
  final bool inverted;
  final double size;

  const InfoIconButton({
    super.key,
    required this.title,
    required this.summary,
    this.howToUse = const [],
    this.note,
    this.inverted = false,
    this.size = 24,
  });

  @override
  Widget build(BuildContext context) {
    final c = PlannerColors.of(context);
    final fg = inverted ? c.inkCardMuted : c.muted;
    final bg = inverted ? c.inkCardTrack.withOpacity(0.65) : c.raised;
    final bd = inverted ? const Color(0x33FFFFFF) : c.borderStrong;

    return Tooltip(
      message: 'Справка: $title',
      child: InkWell(
        onTap: () => _show(context),
        borderRadius: BorderRadius.circular(99),
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            shape: BoxShape.circle,
            border: Border.all(color: bd, width: 1.1),
          ),
          child: Text(
            '!',
            style: TextStyle(
              fontSize: size * 0.56,
              fontWeight: FontWeight.w800,
              color: fg,
              height: 1.0,
            ),
          ),
        ),
      ),
    );
  }

  void _show(BuildContext context) {
    final c = PlannerColors.of(context);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surface,
        title: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: c.pillBg, shape: BoxShape.circle),
              child: Text('!', style: TextStyle(color: c.pillFg, fontWeight: FontWeight.w800, fontSize: 16)),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(title, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.ink))),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(summary, style: TextStyle(fontSize: 13.5, height: 1.45, color: c.ink)),
                if (howToUse.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text('Как пользоваться:', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: c.muted)),
                  const SizedBox(height: 8),
                  ...howToUse.map((tip) => Padding(
                        padding: const EdgeInsets.only(bottom: 7),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('• ', style: TextStyle(color: c.good, fontWeight: FontWeight.w800)),
                            Expanded(child: Text(tip, style: TextStyle(fontSize: 13, height: 1.38, color: c.ink2))),
                          ],
                        ),
                      )),
                ],
                if (note != null && note!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: c.surfaceAlt,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: c.border),
                    ),
                    child: Text(note!, style: TextStyle(fontSize: 12, color: c.muted, height: 1.4)),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Понятно')),
        ],
      ),
    );
  }
}
