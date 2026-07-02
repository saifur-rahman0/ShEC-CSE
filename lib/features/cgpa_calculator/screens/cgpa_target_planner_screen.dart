import 'package:flutter/material.dart';
import 'package:ShEC_CSE/features/dashboard/presentation/widgets/ambient_background.dart';
import 'cgpa_calculator_screen.dart';

class CgpaTargetPlannerScreen extends StatefulWidget {
  final double currentCgpa;
  final double totalCreditsEarned;
  final List<SemesterData> completedSemesters;

  const CgpaTargetPlannerScreen({
    super.key,
    required this.currentCgpa,
    required this.totalCreditsEarned,
    required this.completedSemesters,
  });

  @override
  State<CgpaTargetPlannerScreen> createState() => _CgpaTargetPlannerScreenState();
}

class _CgpaTargetPlannerScreenState extends State<CgpaTargetPlannerScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _fadeAnim;

  double _targetCgpa = 3.50;
  int _semestersRemaining = 2;
  double _avgCreditsPerSem = 21.0;
  double _simulatedGpa = 3.50;

  // DU grading scale (standard UGC tiers used by DU-affiliated colleges)
  final List<Map<String, dynamic>> _gradeScale = [
    {'label': 'A+ (80-100%)', 'point': 4.00, 'grade': 'A+'},
    {'label': 'A  (75-79%)',  'point': 3.75, 'grade': 'A'},
    {'label': 'A- (70-74%)', 'point': 3.50, 'grade': 'A-'},
    {'label': 'B+ (65-69%)', 'point': 3.25, 'grade': 'B+'},
    {'label': 'B  (60-64%)',  'point': 3.00, 'grade': 'B'},
    {'label': 'B- (55-59%)', 'point': 2.75, 'grade': 'B-'},
    {'label': 'C+ (50-54%)', 'point': 2.50, 'grade': 'C+'},
    {'label': 'C  (45-49%)',  'point': 2.25, 'grade': 'C'},
    {'label': 'D  (40-44%)',  'point': 2.00, 'grade': 'D'},
    {'label': 'F  (0-39%)',   'point': 0.00, 'grade': 'F'},
  ];

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnim = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _animController.forward();

    // Estimate avg credits per semester from completed semesters
    if (widget.completedSemesters.isNotEmpty) {
      final totalCredits = widget.completedSemesters
          .fold(0.0, (sum, s) => sum + s.semesterCredits);
      _avgCreditsPerSem = (totalCredits / widget.completedSemesters.length)
          .clamp(15.0, 30.0);
    }
    _simulatedGpa = widget.currentCgpa.clamp(0.0, 4.0);
    _targetCgpa = (widget.currentCgpa + 0.25).clamp(widget.currentCgpa, 4.0);
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  /// Required GPA per remaining semester to achieve target CGPA
  double get _requiredGpa {
    if (_semestersRemaining <= 0) return 0.0;
    final futureCredits = _avgCreditsPerSem * _semestersRemaining;
    final totalFutureCredits = widget.totalCreditsEarned + futureCredits;
    if (totalFutureCredits <= 0) return 0.0;
    final neededPoints = _targetCgpa * totalFutureCredits;
    final currentPoints = widget.currentCgpa * widget.totalCreditsEarned;
    final gpaNeeded = (neededPoints - currentPoints) / futureCredits;
    return gpaNeeded;
  }

  /// Projected CGPA if student scores _simulatedGpa every remaining semester
  double get _simulatedCgpa {
    final futureCredits = _avgCreditsPerSem * _semestersRemaining;
    final totalFutureCredits = widget.totalCreditsEarned + futureCredits;
    if (totalFutureCredits <= 0) return widget.currentCgpa;
    final currentPoints = widget.currentCgpa * widget.totalCreditsEarned;
    final futurePoints = _simulatedGpa * futureCredits;
    return ((currentPoints + futurePoints) / totalFutureCredits).clamp(0.0, 4.0);
  }

  /// Grade sensitivity: top 8 course improvements ranked by CGPA impact
  List<Map<String, dynamic>> get _sensitivityAnalysis {
    final List<Map<String, dynamic>> results = [];
    final gradePoints = _gradeScale.map((g) => g['point'] as double).toList();

    for (int si = 0; si < widget.completedSemesters.length; si++) {
      final sem = widget.completedSemesters[si];
      for (int ci = 0; ci < sem.courses.length; ci++) {
        final course = sem.courses[ci];
        final currentIdx =
            gradePoints.indexWhere((p) => (p - course.grade).abs() < 0.01);
        if (currentIdx <= 0) continue; // Already at max grade

        final improvedPoint = gradePoints[currentIdx - 1];

        // Recalculate CGPA with this single course improved
        double totalPoints = 0;
        double totalCredits = 0;
        for (int s2 = 0; s2 < widget.completedSemesters.length; s2++) {
          for (int c2 = 0; c2 < widget.completedSemesters[s2].courses.length; c2++) {
            final c = widget.completedSemesters[s2].courses[c2];
            final grade = (s2 == si && c2 == ci) ? improvedPoint : c.grade;
            totalPoints += grade * c.credit;
            totalCredits += c.credit;
          }
        }

        final newCgpa = totalCredits == 0 ? 0.0 : totalPoints / totalCredits;
        final delta = newCgpa - widget.currentCgpa;

        if (delta > 0.001) {
          results.add({
            'semName': sem.name,
            'courseName': course.name,
            'fromGrade': _gradeScale[currentIdx]['grade'] as String,
            'toGrade': _gradeScale[currentIdx - 1]['grade'] as String,
            'cgpaDelta': delta,
            'credit': course.credit,
          });
        }
      }
    }

    results.sort((a, b) =>
        (b['cgpaDelta'] as double).compareTo(a['cgpaDelta'] as double));
    return results.take(8).toList();
  }

  Color _achievabilityColor(double required) {
    if (required > 4.0) return Colors.red;
    if (required > 3.50) return Colors.orange;
    if (required > 3.00) return Colors.amber.shade700;
    return Colors.green;
  }

  String _achievabilityLabel(double required) {
    if (required > 4.0) return 'Not Achievable';
    if (required > 3.50) return 'Very Challenging';
    if (required > 3.00) return 'Challenging';
    return 'Achievable 🎯';
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final requiredGpa = _requiredGpa;
    final achieveColor = _achievabilityColor(requiredGpa);

    return AmbientTimeBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          elevation: 0,
          title: const Text('CGPA Target Planner'),
        ),
        body: FadeTransition(
          opacity: _fadeAnim,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _buildStatBanner(colors),
              const SizedBox(height: 20),
              _buildSectionHeader(colors, Icons.flag_rounded, 'Set Your Target CGPA'),
              const SizedBox(height: 12),
              _buildTargetCard(colors, requiredGpa, achieveColor),
              const SizedBox(height: 20),
              _buildSectionHeader(
                  colors, Icons.calendar_month_rounded, 'Semesters Remaining'),
              const SizedBox(height: 12),
              _buildSemesterPicker(colors),
              const SizedBox(height: 20),
              _buildSectionHeader(
                  colors, Icons.science_rounded, '"What If" GPA Simulator'),
              const SizedBox(height: 12),
              _buildSimulatorCard(colors),
              if (widget.completedSemesters.isNotEmpty) ...[
                const SizedBox(height: 20),
                _buildSectionHeader(
                    colors, Icons.trending_up_rounded, 'Grade Improvement ROI'),
                const SizedBox(height: 6),
                Text(
                  'Improving which course gives you the biggest CGPA boost?',
                  style: TextStyle(
                      color: colors.onSurface.withOpacity(0.55), fontSize: 13),
                ),
                const SizedBox(height: 12),
                _buildSensitivityPanel(colors),
              ],
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatBanner(ColorScheme colors) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [colors.primary, colors.secondary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: colors.primary.withOpacity(0.3),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _bannerStat('Current CGPA', widget.currentCgpa.toStringAsFixed(2)),
          Container(height: 50, width: 1, color: Colors.white24),
          _bannerStat('Credits Earned', widget.totalCreditsEarned.toStringAsFixed(0)),
          Container(height: 50, width: 1, color: Colors.white24),
          _bannerStat('Sems Done', '${widget.completedSemesters.length}'),
        ],
      ),
    );
  }

  Widget _bannerStat(String label, String value) {
    return Column(
      children: [
        Text(label,
            style:
                TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 11)),
        const SizedBox(height: 4),
        Text(value,
            style: const TextStyle(
                color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
      ],
    );
  }

  Widget _buildSectionHeader(ColorScheme colors, IconData icon, String title) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: colors.primary.withOpacity(0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: colors.primary, size: 20),
        ),
        const SizedBox(width: 10),
        Text(title,
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: colors.onSurface)),
      ],
    );
  }

  Widget _card({required ColorScheme colors, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.surface.withOpacity(0.85),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.outline.withOpacity(0.15)),
        boxShadow: [
          BoxShadow(
              color: colors.shadow.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 4)),
        ],
      ),
      child: child,
    );
  }

  Widget _buildTargetCard(ColorScheme colors, double requiredGpa, Color achieveColor) {
    final isImpossible = requiredGpa > 4.0;
    return _card(
      colors: colors,
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Target CGPA',
                  style: TextStyle(
                      color: colors.onSurface.withOpacity(0.6), fontSize: 13)),
              Text(
                _targetCgpa.toStringAsFixed(2),
                style: TextStyle(
                    color: colors.primary,
                    fontSize: 22,
                    fontWeight: FontWeight.w900),
              ),
            ],
          ),
          Slider(
            value: _targetCgpa,
            min: (widget.currentCgpa).clamp(0.0, 3.98),
            max: 4.0,
            divisions: 100,
            activeColor: colors.primary,
            onChanged: (v) =>
                setState(() => _targetCgpa = double.parse(v.toStringAsFixed(2))),
          ),
          const Divider(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              Column(
                children: [
                  Text('Required GPA/Semester',
                      style: TextStyle(
                          color: colors.onSurface.withOpacity(0.6), fontSize: 11)),
                  const SizedBox(height: 4),
                  Text(
                    isImpossible ? '> 4.00' : requiredGpa.toStringAsFixed(2),
                    style: TextStyle(
                        color: achieveColor,
                        fontSize: 30,
                        fontWeight: FontWeight.w900),
                  ),
                ],
              ),
              Container(
                  height: 50,
                  width: 1,
                  color: colors.outline.withOpacity(0.3)),
              Column(
                children: [
                  Text('Status',
                      style: TextStyle(
                          color: colors.onSurface.withOpacity(0.6), fontSize: 11)),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: achieveColor.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(12),
                      border:
                          Border.all(color: achieveColor.withOpacity(0.4)),
                    ),
                    child: Text(
                      _achievabilityLabel(requiredGpa),
                      style: TextStyle(
                          color: achieveColor,
                          fontSize: 12,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSemesterPicker(ColorScheme colors) {
    return _card(
      colors: colors,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '$_semestersRemaining semester${_semestersRemaining == 1 ? '' : 's'} remaining',
                style: TextStyle(
                    fontWeight: FontWeight.w600, color: colors.onSurface),
              ),
              _creditCounter(colors),
            ],
          ),
          Slider(
            value: _semestersRemaining.toDouble(),
            min: 1,
            max: 8,
            divisions: 7,
            label: '$_semestersRemaining',
            activeColor: colors.primary,
            onChanged: (v) =>
                setState(() => _semestersRemaining = v.toInt()),
          ),
        ],
      ),
    );
  }

  Widget _creditCounter(ColorScheme colors) {
    return Row(
      children: [
        Text('Credits/sem: ',
            style: TextStyle(
                fontSize: 12, color: colors.onSurface.withOpacity(0.6))),
        IconButton(
          onPressed: () => setState(
              () => _avgCreditsPerSem = (_avgCreditsPerSem - 1).clamp(12, 30)),
          icon: const Icon(Icons.remove_circle_outline, size: 20),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            _avgCreditsPerSem.toStringAsFixed(0),
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: colors.primary),
          ),
        ),
        IconButton(
          onPressed: () => setState(
              () => _avgCreditsPerSem = (_avgCreditsPerSem + 1).clamp(12, 30)),
          icon: const Icon(Icons.add_circle_outline, size: 20),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
        ),
      ],
    );
  }

  Widget _buildSimulatorCard(ColorScheme colors) {
    final simulatedCgpa = _simulatedCgpa;
    final delta = simulatedCgpa - widget.currentCgpa;
    final deltaColor = delta >= 0 ? Colors.green : Colors.red;
    final closestGrade = _gradeScale.reduce((a, b) =>
        ((_simulatedGpa - (a['point'] as double)).abs() <
                (_simulatedGpa - (b['point'] as double)).abs())
            ? a
            : b);

    return _card(
      colors: colors,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'If I score ${_simulatedGpa.toStringAsFixed(2)} GPA (${closestGrade['grade']}) each remaining semester...',
            style: TextStyle(
                color: colors.onSurface.withOpacity(0.75), fontSize: 13),
          ),
          Slider(
            value: _simulatedGpa,
            min: 0.0,
            max: 4.0,
            divisions: 16,
            activeColor: Colors.indigo,
            onChanged: (v) => setState(
                () => _simulatedGpa = double.parse(v.toStringAsFixed(2))),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Projected CGPA',
                      style: TextStyle(
                          fontSize: 12,
                          color: colors.onSurface.withOpacity(0.6))),
                  Text(
                    simulatedCgpa.toStringAsFixed(3),
                    style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        color: Colors.indigo),
                  ),
                ],
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: deltaColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: deltaColor.withOpacity(0.4)),
                ),
                child: Text(
                  '${delta >= 0 ? '+' : ''}${delta.toStringAsFixed(3)}',
                  style: TextStyle(
                      color: deltaColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 18),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSensitivityPanel(ColorScheme colors) {
    final analysis = _sensitivityAnalysis;
    if (analysis.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: colors.surface.withOpacity(0.6),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          '🎉 All courses are at maximum grade!',
          style: TextStyle(color: colors.onSurface.withOpacity(0.6)),
          textAlign: TextAlign.center,
        ),
      );
    }

    return Column(
      children: analysis.asMap().entries.map((entry) {
        final i = entry.key;
        final item = entry.value;
        final delta = item['cgpaDelta'] as double;

        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: colors.surface.withOpacity(0.8),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colors.outline.withOpacity(0.12)),
          ),
          child: ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            leading: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: colors.primary.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  '#${i + 1}',
                  style: TextStyle(
                      color: colors.primary,
                      fontWeight: FontWeight.bold,
                      fontSize: 12),
                ),
              ),
            ),
            title: Text(
              item['courseName'] as String,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              '${item['semName']}  •  ${item['fromGrade']} → ${item['toGrade']}',
              style: TextStyle(
                  fontSize: 11, color: colors.onSurface.withOpacity(0.55)),
            ),
            trailing: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.green.withOpacity(0.3)),
              ),
              child: Text(
                '+${delta.toStringAsFixed(3)}',
                style: const TextStyle(
                    color: Colors.green,
                    fontWeight: FontWeight.bold,
                    fontSize: 13),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
