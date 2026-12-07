import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/result_state.dart';

/// A dynamic CGPA/GPA prediction chart supporting both main and improvement results.
///
/// Lines:
///  1. Official CGPA (blue, solid) — from main exam results
///  2. Official Semester GPA (secondary, solid) — from main exam results
///  3. Effective CGPA (amber, solid) — after applying improvement calculated GPAs
///  4. Improvement Semester GPA (orange, dashed) — from improvement results' calculatedGpa
class CgpaPredictionChart extends StatefulWidget {
  final List<ExamResult> results;
  final bool showPredictions;

  const CgpaPredictionChart({
    super.key,
    required this.results,
    this.showPredictions = true,
  });

  /// Maps a local horizontal offset [dx] within a chart of [width] to the
  /// nearest semester index `[0 .. maxVisibleIndex]`.
  static int? hitTestSemester({
    required double dx,
    required double width,
    required int totalSemesters,
    int? maxVisibleIndex,
  }) {
    if (totalSemesters < 2) return null;
    const double paddingLeft = 34.0;
    const double paddingRight = 16.0;
    final double chartWidth = width - paddingLeft - paddingRight;
    if (chartWidth <= 0) return null;
    final double xStep = chartWidth / (totalSemesters - 1);
    final int rawIndex = ((dx - paddingLeft) / xStep).round();
    final int upper = (maxVisibleIndex ?? (totalSemesters - 1)).clamp(0, totalSemesters - 1);
    return rawIndex.clamp(0, upper);
  }

  @override
  State<CgpaPredictionChart> createState() => _CgpaPredictionChartState();
}

class _CgpaPredictionChartState extends State<CgpaPredictionChart> {
  double _targetFutureGpa = 3.50;

  // Line visibility toggles
  bool _showMainCgpa = true;
  bool _showMainGpa = true;
  bool _showEffectiveCgpa = true;
  bool _showImprovementGpa = true;

  // Touch & pointer inspection state
  int? _pinnedIndex;
  int? _hoveredIndex;

  void _updateTouchSelection(double dx, double width, int totalSemesters, int maxVisibleIndex, {bool toggleIfSame = false}) {
    final idx = CgpaPredictionChart.hitTestSemester(
      dx: dx,
      width: width,
      totalSemesters: totalSemesters,
      maxVisibleIndex: maxVisibleIndex,
    );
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

  void _updateHoverSelection(double dx, double width, int totalSemesters, int maxVisibleIndex) {
    final idx = CgpaPredictionChart.hitTestSemester(
      dx: dx,
      width: width,
      totalSemesters: totalSemesters,
      maxVisibleIndex: maxVisibleIndex,
    );
    if (_hoveredIndex != idx) {
      setState(() => _hoveredIndex = idx);
    }
  }

  int _parseSemesterNumber(String examName) {
    final name = examName.toLowerCase();
    if (name.contains('1st year 1st') || name.contains('1st sem') || name.contains('1-1') || (name.contains('1st year') && name.contains('1st'))) return 1;
    if (name.contains('1st year 2nd') || name.contains('2nd sem') || name.contains('1-2') || (name.contains('1st year') && name.contains('2nd'))) return 2;
    if (name.contains('2nd year 1st') || name.contains('3rd sem') || name.contains('2-1') || (name.contains('2nd year') && name.contains('1st'))) return 3;
    if (name.contains('2nd year 2nd') || name.contains('4th sem') || name.contains('2-2') || (name.contains('2nd year') && name.contains('2nd'))) return 4;
    if (name.contains('3rd year 1st') || name.contains('5th sem') || name.contains('3-1') || (name.contains('3rd year') && name.contains('1st'))) return 5;
    if (name.contains('3rd year 2nd') || name.contains('6th sem') || name.contains('3-2') || (name.contains('3rd year') && name.contains('2nd'))) return 6;
    if (name.contains('4th year 1st') || name.contains('7th sem') || name.contains('4-1') || (name.contains('4th year') && name.contains('1st'))) return 7;
    if (name.contains('4th year 2nd') || name.contains('8th sem') || name.contains('4-2') || (name.contains('4th year') && name.contains('2nd'))) return 8;
    if (name.contains('1st')) return 1;
    if (name.contains('2nd')) return 2;
    if (name.contains('3rd')) return 3;
    if (name.contains('4th')) return 4;
    if (name.contains('5th')) return 5;
    if (name.contains('6th')) return 6;
    if (name.contains('7th')) return 7;
    if (name.contains('8th')) return 8;
    return 1;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    // Split main vs improvement results
    final mainResults = widget.results.where((r) => !r.isImprovement).toList();
    final improvementResults = widget.results.where((r) => r.isImprovement).toList();
    final hasImprovements = improvementResults.isNotEmpty;

    // ── 1. Build main GPA/CGPA maps ──────────────────────────────────────────
    // Maps semester number -> ExamResult for O(1) lookup
    final Map<int, ExamResult> mainBySem = {};
    for (var r in mainResults) {
      final sem = r.semester ?? _parseSemesterNumber(r.examName);
      mainBySem[sem] = r;
    }
    final Map<int, double> mainGpas  = mainBySem.map((s, r) => MapEntry(s, double.tryParse(r.gpa)  ?? 0.0));
    final Map<int, double> mainCgpas = mainBySem.map((s, r) => MapEntry(s, double.tryParse(r.cgpa) ?? 0.0));

    // ── 2. Effective CGPA from DB (stored after recalculation) ───────────────
    // effectiveCgpa field on main results is set by ResultService.recalculateEffectiveCgpa
    final Map<int, double> storedEffectiveCgpas = {};
    for (var r in mainResults) {
      final sem = r.semester ?? _parseSemesterNumber(r.examName);
      if (r.effectiveCgpa != null && r.effectiveCgpa! > 0) {
        storedEffectiveCgpas[sem] = r.effectiveCgpa!;
      }
    }

    // ── 3. Build improvement GPA map (per semester) ─────────────────────────
    final Map<int, double> impGpas = {};
    for (var r in improvementResults) {
      final sem = r.semester ?? _parseSemesterNumber(r.examName);
      final calcGpa = r.calculatedGpa;
      if (calcGpa != null && calcGpa > 0.0) {
        if (!impGpas.containsKey(sem) || calcGpa > impGpas[sem]!) {
          impGpas[sem] = calcGpa;
        }
      }
    }

    // ── 4. Find highest completed main semester ───────────────────────────────
    final K = mainGpas.keys.isEmpty
        ? 0
        : mainGpas.keys.reduce((max, key) => key > max ? key : max);

    // ── 5. Determine max semesters (minimum 8, or K if more) ────────────────
    final int maxSemesters = K > 8 ? K : 8;

    // ── 6. Compute arrays dynamically ────────────────────────────────────────
    final List<double?> actualCgpas       = List.filled(maxSemesters, null);
    final List<double>  projectedCgpas    = List.filled(maxSemesters, 0.0);
    final List<double?> actualGpas        = List.filled(maxSemesters, null);
    final List<double>  projectedGpas     = List.filled(maxSemesters, 0.0);
    final List<double?> effectiveCgpas    = List.filled(maxSemesters, null);
    final List<double?> improvementGpas   = List.filled(maxSemesters, null);

    // On-the-fly effective CGPA accumulator (used as fallback when DB value not yet stored)
    double effectiveSum = 0.0;
    int effectiveCount  = 0;

    for (int s = 1; s <= maxSemesters; s++) {
      final impGpa = impGpas[s];
      improvementGpas[s - 1] = impGpa;

      if (mainGpas.containsKey(s)) {
        final gpa  = mainGpas[s]!;
        final cgpa = mainCgpas[s] != 0.0 ? mainCgpas[s]! : null;
        actualCgpas[s - 1]    = cgpa;
        projectedCgpas[s - 1] = cgpa ?? gpa;
        actualGpas[s - 1]     = gpa;
        projectedGpas[s - 1]  = gpa;

        final effectiveSemGpa = mainBySem[s]?.storedEffectiveGpa;
        if (effectiveSemGpa != null && effectiveSemGpa > gpa) {
           improvementGpas[s - 1] = effectiveSemGpa; // Plot Effective Semester GPA
        }

        // Prefer stored DB value; fall back to on-the-fly calculation
        if (storedEffectiveCgpas.containsKey(s)) {
          effectiveCgpas[s - 1] = storedEffectiveCgpas[s];
          // Keep accumulator in sync for subsequent fallback semesters
          final effectiveGpa = effectiveSemGpa ?? ((impGpa != null && impGpa > gpa) ? impGpa : gpa);
          effectiveSum  += effectiveGpa;
          effectiveCount++;
        } else if (hasImprovements) {
          // Fallback: compute on-the-fly
          final effectiveGpa = effectiveSemGpa ?? ((impGpa != null && impGpa > gpa) ? impGpa : gpa);
          effectiveSum  += effectiveGpa;
          effectiveCount++;
          effectiveCgpas[s - 1] = effectiveSum / effectiveCount;
        }
      } else {
        actualGpas[s - 1]    = null;
        projectedGpas[s - 1] = _targetFutureGpa;
        effectiveCgpas[s - 1] = null;

        if (s == 1) {
          projectedCgpas[s - 1] = _targetFutureGpa;
        } else if (s > K && K > 0) {
          projectedCgpas[s - 1] = (projectedCgpas[s - 2] * (s - 1) + _targetFutureGpa) / s;
        } else {
          projectedCgpas[s - 1] = projectedCgpas[s - 2];
        }
      }
    }

    // Current and effective CGPAs for display
    final currentCgpa        = K > 0 && actualCgpas[K - 1] != null ? actualCgpas[K - 1]! : 0.0;
    final predictedFinalCgpa = projectedCgpas[maxSemesters - 1];

    // Effective CGPA header value = last stored or computed value
    double? latestEffectiveCgpa;
    for (int i = maxSemesters - 1; i >= 0; i--) {
      if (effectiveCgpas[i] != null) {
        latestEffectiveCgpa = effectiveCgpas[i];
        break;
      }
    }
    // Show effective CGPA stat only when it differs meaningfully from official
    final bool showEffectiveStat = hasImprovements &&
        latestEffectiveCgpa != null &&
        (latestEffectiveCgpa - currentCgpa).abs() > 0.001;

    final int maxVisibleIndex = widget.showPredictions
        ? maxSemesters - 1
        : (K > 0 ? K - 1 : 0);
    int? activeIndex = _hoveredIndex ?? _pinnedIndex;
    if (activeIndex != null && activeIndex > maxVisibleIndex) {
      activeIndex = maxVisibleIndex;
    }

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.outline.withValues(alpha: 0.15)),
      ),
      color: colors.surface,
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Header stats ───────────────────────────────────────────────
            Row(
              children: [
                Expanded(
                  child: _buildStatBox(
                    label: 'Official CGPA',
                    value: currentCgpa > 0 ? currentCgpa.toStringAsFixed(2) : 'N/A',
                    color: colors.primary,
                  ),
                ),
                if (showEffectiveStat) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildStatBox(
                      label: 'Effective CGPA',
                      value: latestEffectiveCgpa.toStringAsFixed(2),
                      color: const Color(0xFFFF8F00), // amber
                      subtitle: '+${(latestEffectiveCgpa - currentCgpa).toStringAsFixed(2)} improved',
                    ),
                  ),
                ],
                const SizedBox(width: 12),
                Expanded(
                  child: _buildStatBox(
                    label: widget.showPredictions ? 'Predicted Final' : 'Completed',
                    value: widget.showPredictions
                        ? predictedFinalCgpa.toStringAsFixed(2)
                        : '$K / $maxSemesters',
                    color: widget.showPredictions ? colors.secondary : colors.onSurface,
                    alignEnd: true,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // ── Interactive Chart (Touch + Pointer Hover) ──────────────────
            AspectRatio(
              aspectRatio: 1.8,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  return MouseRegion(
                    cursor: SystemMouseCursors.click,
                    onHover: (event) => _updateHoverSelection(
                      event.localPosition.dx,
                      width,
                      maxSemesters,
                      maxVisibleIndex,
                    ),
                    onExit: (_) {
                      if (_hoveredIndex != null) {
                        setState(() => _hoveredIndex = null);
                      }
                    },
                    child: GestureDetector(
                      key: const Key('cgpa_chart_surface'),
                      behavior: HitTestBehavior.opaque,
                      onTapUp: (details) => _updateTouchSelection(
                        details.localPosition.dx,
                        width,
                        maxSemesters,
                        maxVisibleIndex,
                        toggleIfSame: true,
                      ),
                      onHorizontalDragStart: (details) => _updateTouchSelection(
                        details.localPosition.dx,
                        width,
                        maxSemesters,
                        maxVisibleIndex,
                      ),
                      onHorizontalDragUpdate: (details) => _updateTouchSelection(
                        details.localPosition.dx,
                        width,
                        maxSemesters,
                        maxVisibleIndex,
                      ),
                      onLongPressStart: (details) => _updateTouchSelection(
                        details.localPosition.dx,
                        width,
                        maxSemesters,
                        maxVisibleIndex,
                      ),
                      onLongPressMoveUpdate: (details) => _updateTouchSelection(
                        details.localPosition.dx,
                        width,
                        maxSemesters,
                        maxVisibleIndex,
                      ),
                      child: CustomPaint(
                        painter: CgpaLineChartPainter(
                          actualCgpas: actualCgpas,
                          projectedCgpas: projectedCgpas,
                          actualGpas: actualGpas,
                          projectedGpas: projectedGpas,
                          effectiveCgpas: effectiveCgpas,
                          improvementGpas: improvementGpas,
                          lastActualIndex: K - 1,
                          themeColors: colors,
                          showPredictions: widget.showPredictions,
                          showMainCgpa: _showMainCgpa,
                          showMainGpa: _showMainGpa,
                          showEffectiveCgpa: _showEffectiveCgpa && hasImprovements,
                          showImprovementGpa: _showImprovementGpa && hasImprovements,
                          selectedIndex: activeIndex,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),

            // ── Selected Semester Details / Interaction Hint ───────────────
            _buildSelectedSemesterBar(
              colors: colors,
              selectedIndex: activeIndex,
              lastActualIndex: K - 1,
              mainBySem: mainBySem,
              actualCgpas: actualCgpas,
              projectedCgpas: projectedCgpas,
              actualGpas: actualGpas,
              projectedGpas: projectedGpas,
              effectiveCgpas: effectiveCgpas,
              improvementGpas: improvementGpas,
              hasImprovements: hasImprovements,
            ),
            const SizedBox(height: 10),

            // ── Legend with show/hide toggles ───────────────────────────────
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                _buildToggleLegend(
                  color: colors.primary,
                  label: 'Official CGPA',
                  active: _showMainCgpa,
                  onTap: () => setState(() => _showMainCgpa = !_showMainCgpa),
                ),
                _buildToggleLegend(
                  color: colors.secondary,
                  label: 'Semester GPA',
                  active: _showMainGpa,
                  onTap: () => setState(() => _showMainGpa = !_showMainGpa),
                ),
                if (hasImprovements) ...[
                  _buildToggleLegend(
                    color: const Color(0xFFFF8F00),
                    label: 'Effective CGPA',
                    active: _showEffectiveCgpa,
                    onTap: () => setState(() => _showEffectiveCgpa = !_showEffectiveCgpa),
                  ),
                  _buildToggleLegend(
                    color: Colors.deepOrange,
                    label: 'Effective Semester GPA',
                    active: _showImprovementGpa,
                    onTap: () => setState(() => _showImprovementGpa = !_showImprovementGpa),
                    dashed: true,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 16),

            // ── Target Slider ────────────────────────────────────────────────
            if (widget.showPredictions) ...[
              if (K < maxSemesters) ...[
                const Divider(),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Expected Future GPA',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Set expected GPA for remaining ${maxSemesters - K} semesters',
                            style: TextStyle(fontSize: 11, color: colors.onSurface.withValues(alpha: 0.5)),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: colors.primaryContainer.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: colors.primary.withValues(alpha: 0.2)),
                      ),
                      child: Text(
                        _targetFutureGpa.toStringAsFixed(2),
                        style: TextStyle(color: colors.primary, fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    ),
                  ],
                ),
                SliderTheme(
                  data: SliderThemeData(
                    activeTrackColor: colors.primary,
                    inactiveTrackColor: colors.primary.withValues(alpha: 0.15),
                    thumbColor: colors.primary,
                    overlayColor: colors.primary.withValues(alpha: 0.1),
                    trackHeight: 4,
                  ),
                  child: Slider(
                    value: _targetFutureGpa,
                    min: 2.00,
                    max: 4.00,
                    divisions: 40,
                    onChanged: (val) {
                      setState(() => _targetFutureGpa = val);
                    },
                  ),
                ),
              ] else ...[
                const SizedBox(height: 8),
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.green.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.green.withValues(alpha: 0.2)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.check_circle, color: Colors.green, size: 16),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'Congratulations! All $maxSemesters semesters completed.',
                            style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 12),
                            softWrap: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSelectedSemesterBar({
    required ColorScheme colors,
    required int? selectedIndex,
    required int lastActualIndex,
    required Map<int, ExamResult> mainBySem,
    required List<double?> actualCgpas,
    required List<double> projectedCgpas,
    required List<double?> actualGpas,
    required List<double> projectedGpas,
    required List<double?> effectiveCgpas,
    required List<double?> improvementGpas,
    required bool hasImprovements,
  }) {
    if (selectedIndex == null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.touch_app_rounded, size: 14, color: colors.onSurface.withValues(alpha: 0.55)),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                'Tap, drag, or hover on the chart to inspect any semester',
                style: TextStyle(
                  fontSize: 11,
                  color: colors.onSurface.withValues(alpha: 0.6),
                  fontWeight: FontWeight.w500,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      );
    }

    final semNum = selectedIndex + 1;
    final isActual = selectedIndex <= lastActualIndex && actualGpas[selectedIndex] != null;
    final examTitle = mainBySem[semNum]?.examName ?? 'Semester $semNum${isActual ? '' : ' (Projected)'}';
    final cgpaVal = isActual ? (actualCgpas[selectedIndex] ?? projectedCgpas[selectedIndex]) : projectedCgpas[selectedIndex];
    final gpaVal = isActual ? (actualGpas[selectedIndex] ?? projectedGpas[selectedIndex]) : projectedGpas[selectedIndex];
    final effCgpa = effectiveCgpas[selectedIndex];
    final impGpa = improvementGpas[selectedIndex];

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: colors.primaryContainer.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.primary.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: colors.primary,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              'S$semNum',
              style: TextStyle(
                color: colors.onPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 11,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  examTitle,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Wrap(
                  spacing: 10,
                  runSpacing: 2,
                  children: [
                    if (_showMainCgpa)
                      _metricSpan(
                        isActual ? 'CGPA' : 'Proj. CGPA',
                        cgpaVal.toStringAsFixed(2),
                        colors.primary,
                      ),
                    if (_showMainGpa)
                      _metricSpan(
                        isActual ? 'GPA' : 'Target GPA',
                        gpaVal.toStringAsFixed(2),
                        colors.secondary,
                      ),
                    if (hasImprovements && _showEffectiveCgpa && effCgpa != null)
                      _metricSpan('Eff. CGPA', effCgpa.toStringAsFixed(2), CgpaLineChartPainter.ambColor),
                    if (hasImprovements && _showImprovementGpa && impGpa != null)
                      _metricSpan('Eff. GPA', impGpa.toStringAsFixed(2), CgpaLineChartPainter.impColor),
                  ],
                ),
              ],
            ),
          ),
          if (_pinnedIndex != null)
            IconButton(
              icon: Icon(Icons.close_rounded, size: 16, color: colors.onSurface.withValues(alpha: 0.6)),
              tooltip: 'Clear selection',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              onPressed: () => setState(() => _pinnedIndex = null),
            ),
        ],
      ),
    );
  }

  Widget _metricSpan(String label, String value, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          '$label: $value',
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color),
        ),
      ],
    );
  }

  Widget _buildStatBox({
    required String label,
    required String value,
    required Color color,
    String? subtitle,
    bool alignEnd = false,
  }) {
    return Column(
      crossAxisAlignment: alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11,
            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: alignEnd ? Alignment.centerRight : Alignment.centerLeft,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: color,
              letterSpacing: -0.5,
            ),
          ),
        ),
        if (subtitle != null)
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10,
              color: color.withValues(alpha: 0.7),
            ),
          ),
      ],
    );
  }

  Widget _buildToggleLegend({
    required Color color,
    required String label,
    required bool active,
    required VoidCallback onTap,
    bool dashed = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: active ? 1.0 : 0.35,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            dashed
                ? Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(width: 5, height: 3, color: color),
                    const SizedBox(width: 2),
                    Container(width: 5, height: 3, color: color),
                    const SizedBox(width: 2),
                    Container(width: 3, height: 3, color: color),
                  ])
                : Container(
                    width: 14,
                    height: 3,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(1.5),
                    ),
                  ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Chart Painter
// ─────────────────────────────────────────────────────────────────────────────

class CgpaLineChartPainter extends CustomPainter {
  final List<double?> actualCgpas;
  final List<double>  projectedCgpas;
  final List<double?> actualGpas;
  final List<double>  projectedGpas;
  final List<double?> effectiveCgpas;
  final List<double?> improvementGpas;
  final int lastActualIndex;
  final ColorScheme themeColors;
  final bool showPredictions;
  final bool showMainCgpa;
  final bool showMainGpa;
  final bool showEffectiveCgpa;
  final bool showImprovementGpa;
  final int? selectedIndex;

  static const Color ambColor = Color(0xFFFF8F00);  // amber for effective CGPA
  static const Color impColor = Colors.deepOrange;    // deep orange for improvement GPA

  CgpaLineChartPainter({
    required this.actualCgpas,
    required this.projectedCgpas,
    required this.actualGpas,
    required this.projectedGpas,
    required this.effectiveCgpas,
    required this.improvementGpas,
    required this.lastActualIndex,
    required this.themeColors,
    required this.showPredictions,
    this.showMainCgpa = true,
    this.showMainGpa = true,
    this.showEffectiveCgpa = true,
    this.showImprovementGpa = true,
    this.selectedIndex,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const double paddingLeft   = 34.0;
    const double paddingRight  = 16.0;
    const double paddingTop    = 20.0;
    const double paddingBottom = 24.0;

    final double chartWidth  = size.width  - paddingLeft - paddingRight;
    final double chartHeight = size.height - paddingTop  - paddingBottom;

    final Paint gridPaint = Paint()
      ..color = themeColors.outline.withValues(alpha: 0.08)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;

    final TextPainter tp = TextPainter(
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.right,
    );

    // ── Y axis labels and grid ───────────────────────────────────────────────
    for (var yVal in [2.00, 2.50, 3.00, 3.50, 4.00]) {
      final double ny = (yVal - 2.0) / 2.0;
      final double yPos = size.height - paddingBottom - (ny * chartHeight);
      canvas.drawLine(Offset(paddingLeft, yPos), Offset(size.width - paddingRight, yPos), gridPaint);
      tp.text = TextSpan(
        text: yVal.toStringAsFixed(2),
        style: TextStyle(color: themeColors.onSurface.withValues(alpha: 0.4), fontSize: 9, fontWeight: FontWeight.bold),
      );
      tp.layout();
      tp.paint(canvas, Offset(paddingLeft - tp.width - 4, yPos - tp.height / 2));
    }

    final int totalSemesters = actualCgpas.length;
    if (totalSemesters < 2) return;

    // ── X axis labels ────────────────────────────────────────────────────────
    final double xStep = chartWidth / (totalSemesters - 1);
    for (int i = 0; i < totalSemesters; i++) {
      final double xPos = paddingLeft + (i * xStep);
      final bool isSel = selectedIndex == i;
      tp.text = TextSpan(
        text: 'S${i + 1}',
        style: TextStyle(
          color: isSel ? themeColors.primary : themeColors.onSurface.withValues(alpha: 0.5),
          fontSize: isSel ? 10 : 9,
          fontWeight: FontWeight.bold,
        ),
      );
      tp.layout();
      if (isSel) {
        final badgeRect = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(xPos, size.height - paddingBottom + 6 + tp.height / 2),
            width: tp.width + 10,
            height: tp.height + 4,
          ),
          const Radius.circular(5),
        );
        canvas.drawRRect(
          badgeRect,
          Paint()..color = themeColors.primary.withValues(alpha: 0.14),
        );
      }
      tp.paint(canvas, Offset(xPos - tp.width / 2, size.height - paddingBottom + 6));
    }

    // ── Vertical crosshair for selected / hovered semester ───────────────────
    if (selectedIndex != null &&
        selectedIndex! >= 0 &&
        selectedIndex! < totalSemesters) {
      final double selX = paddingLeft + (selectedIndex! * xStep);
      final crosshairPath = Path()
        ..moveTo(selX, paddingTop)
        ..lineTo(selX, size.height - paddingBottom);
      _drawDashedPath(
        canvas,
        crosshairPath,
        Paint()
          ..color = themeColors.primary.withValues(alpha: 0.45)
          ..strokeWidth = 1.4
          ..style = PaintingStyle.stroke,
        [4, 3],
      );
    }

    // ── Build point lists ─────────────────────────────────────────────────────
    double yCoord(double val) =>
        size.height - paddingBottom - ((val - 2.0) / 2.0).clamp(0.0, 1.0) * chartHeight;

    final List<Offset> actualCgpaPoints  = [];
    final List<Offset> projCgpaPoints    = [];
    final List<Offset> actualGpaPoints   = [];
    final List<Offset> projGpaPoints     = [];
    final List<Offset> effCgpaPoints     = [];
    final List<Offset> impGpaPoints      = [];

    for (int i = 0; i < totalSemesters; i++) {
      final double x = paddingLeft + (i * xStep);

      if (i <= lastActualIndex && actualCgpas[i] != null) {
        actualCgpaPoints.add(Offset(x, yCoord(actualCgpas[i]!)));
      }
      projCgpaPoints.add(Offset(x, yCoord(projectedCgpas[i])));

      if (i <= lastActualIndex && actualGpas[i] != null) {
        actualGpaPoints.add(Offset(x, yCoord(actualGpas[i]!)));
      }
      projGpaPoints.add(Offset(x, yCoord(projectedGpas[i])));

      if (effectiveCgpas[i] != null) {
        effCgpaPoints.add(Offset(x, yCoord(effectiveCgpas[i]!)));
      }
      if (improvementGpas[i] != null) {
        impGpaPoints.add(Offset(x, yCoord(improvementGpas[i]!)));
      }
    }

    // ── Draw lines ────────────────────────────────────────────────────────────
    // Projected GPA (dashed)
    if (showMainGpa && showPredictions && projGpaPoints.length > 1) {
      _drawLineFromPoints(canvas, projGpaPoints, themeColors.secondary.withValues(alpha: 0.35), 2.0, dashed: true);
    }
    // Projected CGPA (dashed)
    if (showMainCgpa && showPredictions && projCgpaPoints.length > 1) {
      _drawLineFromPoints(canvas, projCgpaPoints, themeColors.primary.withValues(alpha: 0.4), 3.0, dashed: true);
    }

    // Improvement GPA (dashed, deep orange)
    if (showImprovementGpa && impGpaPoints.length > 1) {
      _drawLineFromPoints(canvas, impGpaPoints, impColor.withValues(alpha: 0.8), 2.5, dashed: true);
    }

    // Actual GPA (solid)
    if (showMainGpa && actualGpaPoints.length > 1) {
      _drawLineFromPoints(canvas, actualGpaPoints, themeColors.secondary.withValues(alpha: 0.75), 2.5);
    }

    // Effective CGPA (solid amber)
    if (showEffectiveCgpa && effCgpaPoints.length > 1) {
      _drawLineFromPoints(canvas, effCgpaPoints, ambColor.withValues(alpha: 0.85), 3.0);
      // Area fill under effective CGPA
      _drawFillUnder(canvas, effCgpaPoints, ambColor.withValues(alpha: 0.08), size, paddingBottom);
    }

    // Actual CGPA (solid gradient blue)
    if (showMainCgpa && actualCgpaPoints.isNotEmpty) {
      final Paint actualPaint = Paint()
        ..shader = ui.Gradient.linear(
          actualCgpaPoints.first,
          actualCgpaPoints.last,
          [themeColors.primary, themeColors.primary.withRed(150)],
        )
        ..strokeWidth = 4.0
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;
      final path = _pathFromPoints(actualCgpaPoints);
      canvas.drawPath(path, actualPaint);
      // Area fill
      _drawFillUnder(canvas, actualCgpaPoints, themeColors.primary.withValues(alpha: 0.1), size, paddingBottom);
    }

    // ── Draw dots and value labels ────────────────────────────────────────────
    for (int i = 0; i < totalSemesters; i++) {
      if (!showPredictions && i > lastActualIndex) continue;
      final double x = paddingLeft + (i * xStep);
      final bool isActual = i <= lastActualIndex;
      final bool isSelected = selectedIndex == i;

      // --- Official CGPA dot ---
      if (showMainCgpa) {
        final val = isActual ? (actualCgpas[i] ?? 0.0) : projectedCgpas[i];
        final pt = Offset(x, yCoord(projectedCgpas[i]));
        if (isSelected) {
          _drawHalo(canvas, pt, themeColors.primary, 9.5);
        }
        if (isActual && actualCgpas[i] != null) {
          _drawDot(canvas, pt, isSelected ? 6.5 : 5.5, themeColors.primary, themeColors.surface);
        } else {
          _drawDotOutline(canvas, pt, isSelected ? 5.5 : 4.5, themeColors.primary.withValues(alpha: 0.6), themeColors.surface);
        }
        if (val > 0 && !isSelected) {
          _drawLabel(canvas, tp, val, pt, themeColors.primary, isActual);
        }
      }

      // --- Official GPA dot ---
      if (showMainGpa) {
        final val = isActual ? (actualGpas[i] ?? 0.0) : projectedGpas[i];
        final pt = Offset(x, yCoord(projectedGpas[i]));
        if (isSelected) {
          _drawHalo(canvas, pt, themeColors.secondary, 8.0);
        }
        if (isActual && actualGpas[i] != null) {
          _drawDot(canvas, pt, isSelected ? 5.0 : 4.0, themeColors.secondary, themeColors.surface);
        } else {
          _drawDotOutline(canvas, pt, isSelected ? 4.0 : 3.0, themeColors.secondary.withValues(alpha: 0.6), themeColors.surface);
        }
        if (val > 0 && !isSelected) {
          _drawLabel(canvas, tp, val, pt, themeColors.secondary, isActual, below: true);
        }
      }

      // --- Effective CGPA dot ---
      if (showEffectiveCgpa && effectiveCgpas[i] != null) {
        final pt = Offset(x, yCoord(effectiveCgpas[i]!));
        if (isSelected) {
          _drawHalo(canvas, pt, ambColor, 8.5);
        }
        _drawDot(canvas, pt, isSelected ? 5.5 : 4.5, ambColor, themeColors.surface);
        if (!isSelected) {
          _drawLabel(canvas, tp, effectiveCgpas[i]!, pt, ambColor, true, offset: const Offset(0, -16));
        }
      }

      // --- Improvement GPA dot ---
      if (showImprovementGpa && improvementGpas[i] != null) {
        final pt = Offset(x, yCoord(improvementGpas[i]!));
        if (isSelected) {
          _drawHalo(canvas, pt, impColor, 7.5);
        }
        _drawDotOutline(canvas, pt, isSelected ? 4.5 : 3.5, impColor, themeColors.surface);
        if (!isSelected) {
          _drawLabel(canvas, tp, improvementGpas[i]!, pt, impColor, true, below: true);
        }
      }
    }

    // ── Floating canvas tooltip for selected/hovered semester ───────────────
    if (selectedIndex != null &&
        selectedIndex! >= 0 &&
        selectedIndex! < totalSemesters &&
        (showPredictions || selectedIndex! <= lastActualIndex)) {
      _drawTooltipCard(
        canvas,
        size,
        paddingLeft,
        paddingRight,
        paddingTop,
        paddingBottom,
        selectedIndex!,
        xStep,
        yCoord,
      );
    }
  }

  void _drawHalo(Canvas canvas, Offset center, Color color, double radius) {
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = color.withValues(alpha: 0.22)
        ..style = PaintingStyle.fill,
    );
  }

  void _drawTooltipCard(
    Canvas canvas,
    Size size,
    double paddingLeft,
    double paddingRight,
    double paddingTop,
    double paddingBottom,
    int index,
    double xStep,
    double Function(double) yCoord,
  ) {
    final bool isActual = index <= lastActualIndex;
    final List<({String text, Color color})> rows = [];

    if (showMainCgpa) {
      final val = isActual ? (actualCgpas[index] ?? projectedCgpas[index]) : projectedCgpas[index];
      if (val > 0) {
        rows.add((text: '${isActual ? 'CGPA' : 'Proj'}: ${val.toStringAsFixed(2)}', color: themeColors.primary));
      }
    }
    if (showMainGpa) {
      final val = isActual ? (actualGpas[index] ?? projectedGpas[index]) : projectedGpas[index];
      if (val > 0) {
        rows.add((text: '${isActual ? 'GPA' : 'Target'}: ${val.toStringAsFixed(2)}', color: themeColors.secondary));
      }
    }
    if (showEffectiveCgpa && effectiveCgpas[index] != null) {
      rows.add((text: 'Eff CGPA: ${effectiveCgpas[index]!.toStringAsFixed(2)}', color: ambColor));
    }
    if (showImprovementGpa && improvementGpas[index] != null) {
      rows.add((text: 'Eff GPA: ${improvementGpas[index]!.toStringAsFixed(2)}', color: impColor));
    }

    if (rows.isEmpty) return;

    final headerTp = TextPainter(
      text: TextSpan(
        text: 'Semester ${index + 1}${isActual ? '' : ' (Projected)'}',
        style: TextStyle(
          color: themeColors.onSurface,
          fontSize: 9.5,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final linePainters = rows
        .map((r) => TextPainter(
              text: TextSpan(
                text: r.text,
                style: TextStyle(
                  color: r.color,
                  fontSize: 9.0,
                  fontWeight: FontWeight.w700,
                ),
              ),
              textDirection: TextDirection.ltr,
            )..layout())
        .toList();

    double contentW = headerTp.width;
    for (final lp in linePainters) {
      if (lp.width + 10 > contentW) contentW = lp.width + 10;
    }

    const double boxPadX = 8.0;
    const double boxPadY = 6.0;
    const double rowGap = 2.0;
    final double boxW = contentW + boxPadX * 2;
    final double rowsH = linePainters.fold<double>(0.0, (sum, lp) => sum + lp.height + rowGap);
    final double boxH = boxPadY * 2 + headerTp.height + 3 + rowsH;

    final double anchorX = paddingLeft + (index * xStep);
    final double focusVal = showMainCgpa
        ? (isActual ? (actualCgpas[index] ?? projectedCgpas[index]) : projectedCgpas[index])
        : projectedGpas[index];
    final double anchorY = yCoord(focusVal);

    final bool placeLeft = anchorX + 10 + boxW > size.width - paddingRight;
    final double left = (placeLeft ? anchorX - boxW - 10 : anchorX + 10)
        .clamp(paddingLeft, (size.width - paddingRight - boxW).clamp(paddingLeft, size.width));
    final double top = (anchorY - boxH / 2)
        .clamp(paddingTop, (size.height - paddingBottom - boxH).clamp(paddingTop, size.height));

    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(left, top, boxW, boxH),
      const Radius.circular(8),
    );
    canvas.drawRRect(
      rrect.shift(const Offset(0, 2)),
      Paint()..color = Colors.black.withValues(alpha: 0.12),
    );
    canvas.drawRRect(
      rrect,
      Paint()..color = themeColors.surfaceContainerHighest.withValues(alpha: 0.96),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = themeColors.primary.withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    double curY = top + boxPadY;
    headerTp.paint(canvas, Offset(left + boxPadX, curY));
    curY += headerTp.height + 3;

    for (int j = 0; j < rows.length; j++) {
      final lp = linePainters[j];
      canvas.drawCircle(
        Offset(left + boxPadX + 3, curY + lp.height / 2),
        2.5,
        Paint()..color = rows[j].color,
      );
      lp.paint(canvas, Offset(left + boxPadX + 9, curY));
      curY += lp.height + rowGap;
    }
  }

  // ── Helpers ──────────────────────────────────────────────────────────────────

  Path _pathFromPoints(List<Offset> pts) {
    final path = Path();
    path.moveTo(pts[0].dx, pts[0].dy);
    for (int i = 1; i < pts.length; i++) {
      path.lineTo(pts[i].dx, pts[i].dy);
    }
    return path;
  }

  void _drawLineFromPoints(Canvas canvas, List<Offset> pts, Color color, double width, {bool dashed = false}) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = width
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final path = _pathFromPoints(pts);
    if (dashed) {
      _drawDashedPath(canvas, path, paint, [6, 5]);
    } else {
      canvas.drawPath(path, paint);
    }
  }

  void _drawFillUnder(Canvas canvas, List<Offset> pts, Color color, Size size, double paddingBottom) {
    if (pts.length < 2) return;
    final fill = Path()
      ..moveTo(pts[0].dx, size.height - paddingBottom)
      ..lineTo(pts[0].dx, pts[0].dy);
    for (int i = 1; i < pts.length; i++) fill.lineTo(pts[i].dx, pts[i].dy);
    fill.lineTo(pts.last.dx, size.height - paddingBottom);
    fill.close();
    canvas.drawPath(fill, Paint()..color = color..style = PaintingStyle.fill);
  }

  void _drawDot(Canvas canvas, Offset center, double radius, Color fill, Color border) {
    canvas.drawCircle(center, radius, Paint()..color = fill..style = PaintingStyle.fill);
    canvas.drawCircle(center, radius, Paint()..color = border..strokeWidth = 2..style = PaintingStyle.stroke);
  }

  void _drawDotOutline(Canvas canvas, Offset center, double radius, Color color, Color bg) {
    canvas.drawCircle(center, radius, Paint()..color = bg..style = PaintingStyle.fill);
    canvas.drawCircle(center, radius, Paint()..color = color..strokeWidth = 1.5..style = PaintingStyle.stroke);
  }

  void _drawLabel(Canvas canvas, TextPainter tp, double val, Offset pt, Color color, bool isActual,
      {bool below = false, Offset offset = Offset.zero}) {
    if (val <= 0) return;
    tp.text = TextSpan(
      text: val.toStringAsFixed(2),
      style: TextStyle(
        color: isActual ? color : color.withValues(alpha: 0.6),
        fontSize: 8.0,
        fontWeight: FontWeight.bold,
      ),
    );
    tp.layout();
    final dy = below ? pt.dy + 6 : pt.dy - 16;
    tp.paint(canvas, Offset(pt.dx - tp.width / 2 + offset.dx, dy + offset.dy));
  }

  void _drawDashedPath(Canvas canvas, Path path, Paint paint, List<double> dashArray) {
    final Path dest = Path();
    for (final ui.PathMetric metric in path.computeMetrics()) {
      double distance = 0.0;
      bool draw = true;
      while (distance < metric.length) {
        final double len = dashArray[draw ? 0 : 1];
        if (draw) {
          dest.addPath(
            metric.extractPath(distance, (distance + len).clamp(0.0, metric.length)),
            Offset.zero,
          );
        }
        distance += len;
        draw = !draw;
      }
    }
    canvas.drawPath(dest, paint);
  }

  @override
  bool shouldRepaint(covariant CgpaLineChartPainter oldDelegate) => true;
}
