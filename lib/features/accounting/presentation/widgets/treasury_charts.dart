import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../utils/financial_analytics.dart';

const Color _emerald = Color(0xFF10B981);

/// Interactive 6-Month Cash Flow (Inflow vs Outflow bars + Net Flow trend line)
/// supporting touch tap/drag/long-press and mouse pointer hover.
class InteractiveCashFlowChart extends StatefulWidget {
  final List<MonthlyCashFlow> flows;

  const InteractiveCashFlowChart({super.key, required this.flows});

  @override
  State<InteractiveCashFlowChart> createState() =>
      _InteractiveCashFlowChartState();
}

class _InteractiveCashFlowChartState extends State<InteractiveCashFlowChart> {
  int? _pinnedIndex;
  int? _hoveredIndex;

  int? _hitTestMonth(double dx, double width) {
    if (widget.flows.isEmpty || width <= 0) return null;
    const double pL = 40.0;
    const double pR = 12.0;
    final double chartW = width - pL - pR;
    if (chartW <= 0) return null;
    final double slotW = chartW / widget.flows.length;
    final int idx = ((dx - pL) / slotW).floor().clamp(0, widget.flows.length - 1);
    return idx;
  }

  void _onTouch(double dx, double width, {bool toggleIfSame = false}) {
    final idx = _hitTestMonth(dx, width);
    if (idx == null) return;
    if (toggleIfSame && _pinnedIndex == idx) {
      HapticFeedback.selectionClick();
      setState(() => _pinnedIndex = null);
      return;
    }
    if (_pinnedIndex != idx) {
      HapticFeedback.selectionClick();
      setState(() => _pinnedIndex = idx);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final activeIdx = _hoveredIndex ?? _pinnedIndex;
    final MonthlyCashFlow? activeFlow = (activeIdx != null &&
            activeIdx >= 0 &&
            activeIdx < widget.flows.length)
        ? widget.flows[activeIdx]
        : null;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.onSurface.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.candlestick_chart_outlined, size: 16, color: colors.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Cash Flow & Net Trend (${widget.flows.length}M)',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                    color: colors.onSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (activeFlow != null && _pinnedIndex != null)
                GestureDetector(
                  onTap: () => setState(() => _pinnedIndex = null),
                  child: Text(
                    'Clear',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: colors.primary,
                    ),
                  ),
                )
              else
                Text(
                  'Tap / hover',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: colors.onSurface.withValues(alpha: 0.45),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          // Legend
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              _legendDot('Inflow', _emerald, colors),
              _legendDot('Outflow', colors.error, colors),
              _legendDot('Net Flow', colors.primary, colors, isLine: true),
            ],
          ),
          const SizedBox(height: 10),
          if (activeFlow != null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: colors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: colors.primary.withValues(alpha: 0.2)),
              ),
              child: Wrap(
                spacing: 12,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    '${activeFlow.label} ${activeFlow.month.year}:',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: colors.primary,
                    ),
                  ),
                  Text(
                    'In ৳${activeFlow.inflow.toStringAsFixed(0)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 11.5,
                      color: _emerald,
                    ),
                  ),
                  Text(
                    'Out ৳${activeFlow.outflow.toStringAsFixed(0)}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 11.5,
                      color: colors.error,
                    ),
                  ),
                  Text(
                    'Net ${activeFlow.net >= 0 ? '+' : ''}৳${activeFlow.net.toStringAsFixed(0)}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 11.5,
                      color: activeFlow.net >= 0 ? colors.primary : colors.error,
                    ),
                  ),
                  if (activeFlow.inflow > 0)
                    Text(
                      'Retained ${activeFlow.savingsRatePct.toStringAsFixed(0)}%',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: colors.onSurface.withValues(alpha: 0.65),
                      ),
                    ),
                ],
              ),
            ),
          SizedBox(
            height: 176,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                return MouseRegion(
                  cursor: SystemMouseCursors.click,
                  onHover: (e) {
                    final idx = _hitTestMonth(e.localPosition.dx, width);
                    if (_hoveredIndex != idx) setState(() => _hoveredIndex = idx);
                  },
                  onExit: (_) {
                    if (_hoveredIndex != null) setState(() => _hoveredIndex = null);
                  },
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (d) => _onTouch(d.localPosition.dx, width, toggleIfSame: true),
                    onHorizontalDragStart: (d) => _onTouch(d.localPosition.dx, width),
                    onHorizontalDragUpdate: (d) => _onTouch(d.localPosition.dx, width),
                    onLongPressStart: (d) => _onTouch(d.localPosition.dx, width),
                    onLongPressMoveUpdate: (d) => _onTouch(d.localPosition.dx, width),
                    child: CustomPaint(
                      painter: _CashFlowPainter(
                        flows: widget.flows,
                        colors: colors,
                        selectedIndex: activeIdx,
                      ),
                      size: Size.infinite,
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _legendDot(String label, Color color, ColorScheme colors, {bool isLine = false}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        isLine
            ? Container(
                width: 12,
                height: 3,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(2),
                ),
              )
            : Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            color: colors.onSurface.withValues(alpha: 0.7),
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _CashFlowPainter extends CustomPainter {
  final List<MonthlyCashFlow> flows;
  final ColorScheme colors;
  final int? selectedIndex;

  _CashFlowPainter({
    required this.flows,
    required this.colors,
    this.selectedIndex,
  });

  String _compactAmt(double v) {
    final absV = v.abs();
    if (absV >= 100000) return '${(v / 1000).toStringAsFixed(0)}k';
    if (absV >= 1000) return '${(v / 1000).toStringAsFixed(1)}k';
    return v.toStringAsFixed(0);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (flows.isEmpty) return;
    const double pL = 40.0;
    const double pR = 12.0;
    const double pT = 14.0;
    const double pB = 22.0;

    final double chartW = size.width - pL - pR;
    final double chartH = size.height - pT - pB;
    if (chartW <= 0 || chartH <= 0) return;

    double maxVal = 500.0;
    double minVal = 0.0;
    for (final f in flows) {
      if (f.inflow > maxVal) maxVal = f.inflow;
      if (f.outflow > maxVal) maxVal = f.outflow;
      if (f.net > maxVal) maxVal = f.net;
      if (f.net < minVal) minVal = f.net;
    }
    maxVal *= 1.15;
    if (minVal < 0) minVal *= 1.15;
    final double range = (maxVal - minVal).clamp(1.0, double.infinity);

    double yFor(double v) => pT + chartH * (1.0 - (v - minVal) / range);

    final double zeroY = yFor(0.0);

    // Grid lines (top, mid, zero, min if negative)
    final gridPaint = Paint()
      ..color = colors.outline.withValues(alpha: 0.12)
      ..strokeWidth = 0.8;
    final tp = TextPainter(textDirection: TextDirection.ltr);

    final ticks = <double>[0.0, maxVal * 0.5, maxVal];
    if (minVal < -10) ticks.insert(0, minVal);

    for (final t in ticks) {
      final y = yFor(t);
      canvas.drawLine(
        Offset(pL, y),
        Offset(size.width - pR, y),
        t == 0.0
            ? (Paint()
              ..color = colors.outline.withValues(alpha: 0.25)
              ..strokeWidth = 1.0)
            : gridPaint,
      );
      tp.text = TextSpan(
        text: _compactAmt(t),
        style: TextStyle(
          fontSize: 8.5,
          color: colors.onSurface.withValues(alpha: 0.45),
          fontWeight: FontWeight.w600,
        ),
      );
      tp.layout();
      tp.paint(canvas, Offset(pL - tp.width - 5, y - tp.height / 2));
    }

    final double slotW = chartW / flows.length;
    final double barW = (slotW * 0.26).clamp(6.0, 14.0);
    final double gap = 3.0;
    final List<Offset> netPoints = [];

    for (int i = 0; i < flows.length; i++) {
      final f = flows[i];
      final double cx = pL + (i + 0.5) * slotW;
      final bool isSel = selectedIndex == i;

      if (isSel) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(pL + i * slotW + 2, pT - 4, slotW - 4, chartH + 4),
            const Radius.circular(8),
          ),
          Paint()..color = colors.primary.withValues(alpha: 0.08),
        );
      }

      // Inflow bar (up from zeroY)
      final double inTop = yFor(f.inflow);
      final double inHeight = math.max(2.0, (zeroY - inTop).abs());
      final inRect = RRect.fromRectAndCorners(
        Rect.fromLTWH(cx - barW - gap / 2, zeroY - inHeight, barW, inHeight),
        topLeft: const Radius.circular(4),
        topRight: const Radius.circular(4),
      );
      canvas.drawRRect(
        inRect,
        Paint()..color = isSel ? _emerald : _emerald.withValues(alpha: 0.8),
      );

      // Outflow bar (up from zeroY for direct comparison)
      final double outTop = yFor(f.outflow);
      final double outHeight = math.max(2.0, (zeroY - outTop).abs());
      final outRect = RRect.fromRectAndCorners(
        Rect.fromLTWH(cx + gap / 2, zeroY - outHeight, barW, outHeight),
        topLeft: const Radius.circular(4),
        topRight: const Radius.circular(4),
      );
      canvas.drawRRect(
        outRect,
        Paint()..color = isSel ? colors.error : colors.error.withValues(alpha: 0.78),
      );

      // Net flow point
      netPoints.add(Offset(cx, yFor(f.net)));

      // X-axis label
      tp.text = TextSpan(
        text: f.label,
        style: TextStyle(
          fontSize: isSel ? 10 : 9,
          fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
          color: isSel ? colors.primary : colors.onSurface.withValues(alpha: 0.55),
        ),
      );
      tp.layout();
      tp.paint(canvas, Offset(cx - tp.width / 2, size.height - pB + 5));
    }

    // Draw Net Flow smooth line overlay
    if (netPoints.length >= 2) {
      final path = Path()..moveTo(netPoints.first.dx, netPoints.first.dy);
      for (int i = 1; i < netPoints.length; i++) {
        final cpX = (netPoints[i - 1].dx + netPoints[i].dx) / 2;
        path.cubicTo(
          cpX,
          netPoints[i - 1].dy,
          cpX,
          netPoints[i].dy,
          netPoints[i].dx,
          netPoints[i].dy,
        );
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = colors.primary
          ..strokeWidth = 2.0
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round,
      );
    }

    // Draw Net dots + highlight ring
    for (int i = 0; i < netPoints.length; i++) {
      final pt = netPoints[i];
      final isSel = selectedIndex == i;
      if (isSel) {
        canvas.drawCircle(
          pt,
          7.0,
          Paint()..color = colors.primary.withValues(alpha: 0.22),
        );
      }
      canvas.drawCircle(pt, isSel ? 4.2 : 3.0, Paint()..color = colors.primary);
      canvas.drawCircle(
        pt,
        isSel ? 4.2 : 3.0,
        Paint()
          ..color = colors.surface
          ..strokeWidth = 1.4
          ..style = PaintingStyle.stroke,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CashFlowPainter oldDelegate) =>
      oldDelegate.flows != flows ||
      oldDelegate.colors != colors ||
      oldDelegate.selectedIndex != selectedIndex;
}

/// Interactive Donut Chart with touch/hover slice selection and ranked legend.
class CategoryDonutChart extends StatefulWidget {
  final String title;
  final IconData icon;
  final List<CategorySlice> slices;
  final String emptyLabel;
  final List<Color> palette;

  const CategoryDonutChart({
    super.key,
    required this.title,
    required this.icon,
    required this.slices,
    required this.emptyLabel,
    this.palette = const [
      Color(0xFF6366F1),
      Color(0xFF10B981),
      Color(0xFFF59E0B),
      Color(0xFFEF4444),
      Color(0xFF06B6D4),
      Color(0xFF8B5CF6),
    ],
  });

  @override
  State<CategoryDonutChart> createState() => _CategoryDonutChartState();
}

class _CategoryDonutChartState extends State<CategoryDonutChart> {
  int? _selectedSlice;

  int? _hitTestAngle(Offset local, Size size) {
    if (widget.slices.isEmpty) return null;
    final center = Offset(size.width / 2, size.height / 2);
    final dx = local.dx - center.dx;
    final dy = local.dy - center.dy;
    final dist = math.sqrt(dx * dx + dy * dy);
    final outerR = math.min(size.width, size.height) / 2 - 4;
    final innerR = outerR * 0.52;
    if (dist < innerR * 0.7 || dist > outerR + 6) return null;

    double angle = math.atan2(dy, dx) + math.pi / 2;
    if (angle < 0) angle += 2 * math.pi;

    final total = widget.slices.fold<double>(0.0, (s, e) => s + e.amount);
    if (total <= 0) return null;

    double cursor = 0.0;
    for (int i = 0; i < widget.slices.length; i++) {
      final sweep = (widget.slices[i].amount / total) * 2 * math.pi;
      if (angle >= cursor && angle <= cursor + sweep) {
        return i;
      }
      cursor += sweep;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final total = widget.slices.fold<double>(0.0, (s, e) => s + e.amount);
    final sel = (_selectedSlice != null &&
            _selectedSlice! >= 0 &&
            _selectedSlice! < widget.slices.length)
        ? widget.slices[_selectedSlice!]
        : null;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.onSurface.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(widget.icon, size: 16, color: colors.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  widget.title,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                    color: colors.onSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                '৳ ${total.toStringAsFixed(0)}',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: colors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (widget.slices.isEmpty || total <= 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text(
                  widget.emptyLabel,
                  style: TextStyle(
                    fontSize: 12,
                    color: colors.onSurface.withValues(alpha: 0.5),
                  ),
                ),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 310;
                final donutWidget = SizedBox(
                  width: 124,
                  height: 124,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    onHover: (e) {
                      final idx = _hitTestAngle(e.localPosition, const Size(124, 124));
                      if (idx != null && _selectedSlice != idx) {
                        setState(() => _selectedSlice = idx);
                      }
                    },
                    child: GestureDetector(
                      onTapUp: (d) {
                        final idx = _hitTestAngle(d.localPosition, const Size(124, 124));
                        setState(() {
                          _selectedSlice = (_selectedSlice == idx) ? null : idx;
                        });
                      },
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          CustomPaint(
                            size: const Size(124, 124),
                            painter: _DonutPainter(
                              slices: widget.slices,
                              palette: widget.palette,
                              selectedIndex: _selectedSlice,
                              surfaceColor: colors.surfaceContainer,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(26),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  sel != null ? sel.label : 'Total',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    color: colors.onSurface.withValues(alpha: 0.6),
                                    fontWeight: FontWeight.w600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 1),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    sel != null
                                        ? '${sel.percentage.toStringAsFixed(0)}%'
                                        : '৳${total.toStringAsFixed(0)}',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                if (sel != null)
                                  Text(
                                    '৳${sel.amount.toStringAsFixed(0)}',
                                    style: TextStyle(
                                      fontSize: 9,
                                      color: colors.primary,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );

                final legendList = Column(
                  children: List.generate(widget.slices.length, (i) {
                    final s = widget.slices[i];
                    final col = widget.palette[i % widget.palette.length];
                    final isSel = _selectedSlice == i;
                    return InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => setState(() {
                        _selectedSlice = isSel ? null : i;
                      }),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                        margin: const EdgeInsets.only(bottom: 4),
                        decoration: BoxDecoration(
                          color: isSel ? col.withValues(alpha: 0.12) : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 9,
                              height: 9,
                              decoration: BoxDecoration(
                                color: col,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${s.label} (${s.count})',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${s.percentage.toStringAsFixed(0)}% • ৳${s.amount.toStringAsFixed(0)}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: isSel ? col : colors.onSurface.withValues(alpha: 0.75),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                );

                if (compact) {
                  return Column(
                    children: [
                      Center(child: donutWidget),
                      const SizedBox(height: 12),
                      legendList,
                    ],
                  );
                }

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    donutWidget,
                    const SizedBox(width: 14),
                    Expanded(child: legendList),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  final List<CategorySlice> slices;
  final List<Color> palette;
  final int? selectedIndex;
  final Color surfaceColor;

  _DonutPainter({
    required this.slices,
    required this.palette,
    required this.selectedIndex,
    required this.surfaceColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final total = slices.fold<double>(0.0, (s, e) => s + e.amount);
    if (total <= 0) return;

    final center = Offset(size.width / 2, size.height / 2);
    final baseR = math.min(size.width, size.height) / 2 - 8;
    double startAngle = -math.pi / 2;

    for (int i = 0; i < slices.length; i++) {
      final sweep = (slices[i].amount / total) * 2 * math.pi;
      final isSel = selectedIndex == i;
      final r = isSel ? baseR + 4 : baseR;
      final strokeW = isSel ? 22.0 : 18.0;

      final paint = Paint()
        ..color = palette[i % palette.length]
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW
        ..strokeCap = StrokeCap.butt;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: r - strokeW / 2),
        startAngle,
        sweep,
        false,
        paint,
      );

      // Clean separator gap between slices
      if (slices.length > 1) {
        final sepEnd = Offset(
          center.dx + (r + 2) * math.cos(startAngle),
          center.dy + (r + 2) * math.sin(startAngle),
        );
        canvas.drawLine(
          center,
          sepEnd,
          Paint()
            ..color = surfaceColor
            ..strokeWidth = 2.0,
        );
      }

      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) =>
      oldDelegate.slices != slices ||
      oldDelegate.selectedIndex != selectedIndex ||
      oldDelegate.surfaceColor != surfaceColor;
}
