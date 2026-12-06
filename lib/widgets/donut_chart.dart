import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// Gráfica de dona con leyenda (sin dependencias externas).
class DonutChart extends StatelessWidget {
  final List<MapEntry<String, double>> entries;
  final String Function(num) format;
  final String emptyText;
  const DonutChart({super.key, required this.entries, required this.format, this.emptyText = 'Sin datos'});

  static const colors = [
    AppColors.blue, AppColors.gold, AppColors.green, AppColors.purple,
    AppColors.red, AppColors.amber, Color(0xFF3F9FD6), Color(0xFFBD6C99),
  ];

  @override
  Widget build(BuildContext context) {
    final total = entries.fold(0.0, (s, e) => s + e.value);
    if (total <= 0) {
      return SizedBox(
          height: 80, child: Center(child: Text(emptyText, style: AppTextStyles.caption, textAlign: TextAlign.center)));
    }
    final donut = SizedBox(
      width: 150,
      height: 150,
      child: Stack(alignment: Alignment.center, children: [
        CustomPaint(
          size: const Size(150, 150),
          painter: _DonutPainter([for (final e in entries) e.value / total], colors),
        ),
        Column(mainAxisSize: MainAxisSize.min, children: [
          Text(format(total), style: AppTextStyles.title),
          const Text('total', style: AppTextStyles.caption),
        ]),
      ]),
    );
    final legend = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (var i = 0; i < entries.length; i++)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: colors[i % colors.length], shape: BoxShape.circle)),
            const SizedBox(width: 8),
            Expanded(child: Text(entries[i].key, style: AppTextStyles.bodyDim, overflow: TextOverflow.ellipsis)),
            Text('${(entries[i].value / total * 100).round()}%  ', style: AppTextStyles.caption),
            Text(format(entries[i].value), style: AppTextStyles.subtitle),
          ]),
        ),
    ]);
    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth < 480) {
        return Column(children: [donut, const SizedBox(height: 16), legend]);
      }
      return Row(children: [donut, const SizedBox(width: 24), Expanded(child: legend)]);
    });
  }
}

class _DonutPainter extends CustomPainter {
  final List<double> fractions;
  final List<Color> colors;
  _DonutPainter(this.fractions, this.colors);

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 22.0;
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    var start = -math.pi / 2;
    for (var i = 0; i < fractions.length; i++) {
      final sweep = fractions[i] * 2 * math.pi;
      paint.color = colors[i % colors.length];
      // Pequeño espacio entre segmentos cuando hay más de uno.
      final gap = fractions.length > 1 ? 0.03 : 0.0;
      canvas.drawArc(rect, start + gap / 2, math.max(0, sweep - gap), false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) => old.fractions != fractions;
}
