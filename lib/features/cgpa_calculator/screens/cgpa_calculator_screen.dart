import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart'; // Required for making the link clickable
import 'package:ShEC_CSE/features/dashboard/presentation/widgets/ambient_background.dart';
import 'package:ShEC_CSE/core/services/tour_service.dart';
import 'package:ShEC_CSE/features/dashboard/presentation/widgets/guided_tour_overlay.dart';
import 'package:ShEC_CSE/features/results/models/result_state.dart';
import 'package:ShEC_CSE/backend/services/result_service.dart';
import 'package:ShEC_CSE/core/utils/subject_information.dart';
import 'package:ShEC_CSE/features/results/screens/cgpa_prediction_chart.dart';
import 'package:ShEC_CSE/features/cgpa_calculator/screens/cgpa_target_planner_screen.dart';

// --- Data Models ---
class CourseData {
  String name;
  double credit;
  double grade;

  CourseData({this.name = '', this.credit = 3.0, this.grade = 4.0});
}

class SemesterData {
  String name;
  List<CourseData> courses;

  SemesterData({required this.name, required this.courses});

  double get semesterGPA {
    double totalPoints = 0;
    double totalCredits = 0;
    for (var course in courses) {
      totalPoints += (course.credit * course.grade);
      totalCredits += course.credit;
    }
    return totalCredits == 0 ? 0.0 : totalPoints / totalCredits;
  }

  double get semesterCredits {
    return courses.fold(0, (sum, course) => sum + course.credit);
  }
}

class CGPACalculatorScreen extends StatefulWidget {
  final List<ExamResult>? initialResults;
  const CGPACalculatorScreen({super.key, this.initialResults});

  @override
  State<CGPACalculatorScreen> createState() => _CGPACalculatorScreenState();
}

class _CGPACalculatorScreenState extends State<CGPACalculatorScreen> {
  final GlobalKey _cgpaHeaderKey = GlobalKey();
  final GlobalKey _resultButtonKey = GlobalKey();
  final GlobalKey _addSemesterKey = GlobalKey();
  bool _showTour = false;
  bool _isAutoSyncing = false;
  int? _expandedSemesterIndex = 0;

  // Initialize with one semester and one course
  List<SemesterData> semesters = [
    SemesterData(name: 'Semester 1', courses: [CourseData(name: 'Course 1')])
  ];

  bool get _hasOnlyDefaultPlaceholder =>
      semesters.length == 1 &&
      semesters.first.name == 'Semester 1' &&
      semesters.first.courses.length == 1 &&
      semesters.first.courses.first.name == 'Course 1';

  @override
  void initState() {
    super.initState();
    if (widget.initialResults != null) {
      _populateFromResults(widget.initialResults!);
    } else {
      _autoSyncStoredResults();
    }
    TourService.instance.hasCompletedScreenTour('cgpa_calculator').then((completed) {
      if (!completed) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          Future.delayed(const Duration(milliseconds: 1000), () {
            if (mounted) {
              setState(() {
                _showTour = true;
              });
            }
          });
        });
      }
    });
  }

  Future<void> _autoSyncStoredResults() async {
    if (_isAutoSyncing) return;
    _isAutoSyncing = true;
    try {
      final results = await ResultService.loadResultsFromDB();
      if (!mounted) return;
      if (results.isNotEmpty && _hasOnlyDefaultPlaceholder) {
        _populateFromResults(results);
      }
    } catch (e) {
      debugPrint('Auto-sync results in CGPA calculator skipped: $e');
    } finally {
      _isAutoSyncing = false;
    }
  }

  void _populateFromResults(List<ExamResult> results) {
    if (results.isEmpty) return;

    final mergedResults = ResultService.mergeResultsWithImprovements(results);
    final sourceResults = mergedResults.isNotEmpty ? mergedResults : List<ExamResult>.from(results);

    final List<SemesterData> loadedSemesters = [];
    for (var result in sourceResults) {
      final List<CourseData> courses = [];
      for (var subject in result.subjects) {
        final courseName = subject.name.isEmpty 
            ? subject.code 
            : '${subject.code}: ${subject.name}';
        final parsedPoint = double.tryParse(subject.point);
        final gradePoint = subject.grade.isNotEmpty
            ? SubjectInformation.parseGradeToPoint(subject.grade)
            : (parsedPoint ?? 0.0);
        
        courses.add(CourseData(
          name: courseName,
          credit: subject.credits,
          grade: gradePoint,
        ));
      }
      
      if (courses.isEmpty) {
        courses.add(CourseData(name: 'Course 1'));
      }
      
      loadedSemesters.add(SemesterData(
        name: result.examName,
        courses: courses,
      ));
    }

    setState(() {
      semesters = loadedSemesters;
      _expandedSemesterIndex = loadedSemesters.isNotEmpty ? 0 : null;
    });
  }

  Future<void> _importStoredResults() async {
    try {
      final results = await ResultService.loadResultsFromDB();
      if (!mounted) return;

      if (results.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No saved results found. Please sync your results first on the Academic Results page.'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }

      final bool? confirm = await showDialog<bool>(
        context: context,
        builder: (dialogCtx) => AlertDialog(
          title: const Text('Import Results'),
          content: Text(
            'This will overwrite all current entries in the calculator with your official ${results.length} semester results. Do you want to proceed?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogCtx, true),
              child: const Text('Import'),
            ),
          ],
        ),
      );

      if (confirm == true && mounted) {
        _populateFromResults(results);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Successfully imported results!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      debugPrint('Error importing results: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to import results: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // Standard UGC Grading Scale for Dropdowns
  final Map<String, double> gradeScale = {
    'A+ (80-100%)': 4.00,
    'A  (75-79%)': 3.75,
    'A- (70-74%)': 3.50,
    'B+ (65-69%)': 3.25,
    'B  (60-64%)': 3.00,
    'B- (55-59%)': 2.75,
    'C+ (50-54%)': 2.50,
    'C  (45-49%)': 2.25,
    'D  (40-44%)': 2.00,
    'F  (0-39%)': 0.00,
  };

  // --- Calculation Logic ---
  double get overallCGPA {
    double totalPoints = 0;
    double totalCredits = 0;
    for (var sem in semesters) {
      for (var course in sem.courses) {
        totalPoints += (course.credit * course.grade);
        totalCredits += course.credit;
      }
    }
    return totalCredits == 0 ? 0.0 : totalPoints / totalCredits;
  }

  double get overallCredits {
    double total = 0;
    for (var sem in semesters) {
      total += sem.semesterCredits;
    }
    return total;
  }

  void _addSemester() {
    setState(() {
      semesters.add(SemesterData(
          name: 'Semester ${semesters.length + 1}',
          courses: [CourseData(name: 'Course 1')]));
      _expandedSemesterIndex = semesters.length - 1;
    });
  }

  void _addCourse(int semesterIndex) {
    setState(() {
      semesters[semesterIndex].courses.add(CourseData(
          name: 'Course ${semesters[semesterIndex].courses.length + 1}'));
    });
  }

  void _removeCourse(int semIndex, int courseIndex) {
    setState(() {
      semesters[semIndex].courses.removeAt(courseIndex);
    });
  }

  void _removeSemester(int semIndex) {
    setState(() {
      semesters.removeAt(semIndex);
      if (_expandedSemesterIndex == semIndex) {
        _expandedSemesterIndex = semesters.isNotEmpty ? semesters.length - 1 : null;
      } else if (_expandedSemesterIndex != null && _expandedSemesterIndex! > semIndex) {
        _expandedSemesterIndex = _expandedSemesterIndex! - 1;
      }
    });
  }

  // Helper method to open the Result portal in the external browser
  Future<void> _launchURL(String urlString) async {
    final Uri url = Uri.parse(urlString);
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      debugPrint('Could not launch $urlString');
    }
  }

  Widget _buildOverallDashboardCard(BuildContext context, ColorScheme colors) {
    return Card(
      key: _cgpaHeaderKey,
      elevation: 0,
      margin: EdgeInsets.zero,
      color: colors.primary,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            Column(
              children: [
                Text(
                  'Total Credits',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 14),
                ),
                const SizedBox(height: 4),
                Text(
                  overallCredits.toStringAsFixed(2),
                  style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            Container(width: 1, height: 40, color: Colors.white30),
            Column(
              children: [
                Text(
                  'Cumulative GPA',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 14),
                ),
                const SizedBox(height: 4),
                Text(
                  overallCGPA.toStringAsFixed(2),
                  style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImportResultsCard(BuildContext context, ColorScheme colors) {
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: colors.primary.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.primary.withValues(alpha: 0.3), width: 1.5),
      ),
      child: InkWell(
        onTap: _importStoredResults,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 20.0),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.download_rounded, color: colors.primary, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Import Saved Results',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: colors.onSurface),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Load your official synced grades from DB',
                      style: TextStyle(color: colors.onSurface.withValues(alpha: 0.7), fontSize: 13),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: colors.primary,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.sync_alt, size: 16, color: Colors.white),
              ),
            ],
          ),
        ),
      ),
    );
  }

  double getCumulativeCgpaUpTo(int maxSemIndex) {
    double totalPoints = 0;
    double totalCredits = 0;
    for (int i = 0; i <= maxSemIndex; i++) {
      final sem = semesters[i];
      for (var course in sem.courses) {
        totalPoints += (course.credit * course.grade);
        totalCredits += course.credit;
      }
    }
    return totalCredits == 0 ? 0.0 : totalPoints / totalCredits;
  }

  void _showRenameSemesterDialog(int semIndex) {
    final controller = TextEditingController(text: semesters[semIndex].name);
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Rename Semester'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            labelText: 'Semester Name',
            border: OutlineInputBorder(),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final newName = controller.text.trim();
              if (newName.isNotEmpty) {
                setState(() {
                  semesters[semIndex].name = newName;
                });
              }
              Navigator.pop(dialogCtx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Widget _buildTargetPlannerCard(BuildContext context, ColorScheme colors) {
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: Colors.indigo.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.indigo.withValues(alpha: 0.3), width: 1.5),
      ),
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => CgpaTargetPlannerScreen(
              currentCgpa: overallCGPA,
              totalCreditsEarned: overallCredits,
              completedSemesters: List.from(semesters),
            ),
          ),
        ),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 18.0),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.indigo.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.flag_rounded, color: Colors.indigo, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'CGPA Target Planner',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Set a goal • See required GPA • Simulate "what if" scenarios',
                      style: TextStyle(
                          color: colors.onSurface.withOpacity(0.6), fontSize: 12),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: const BoxDecoration(
                    color: Colors.indigo, shape: BoxShape.circle),
                child: const Icon(Icons.arrow_forward_rounded,
                    size: 16, color: Colors.white),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildScoreChip(BuildContext context, String text, MaterialColor color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.shade100.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.shade300),
      ),
      child: Text(
        text,
        style: TextStyle(color: color.shade900, fontSize: 11, fontWeight: FontWeight.bold),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final List<ExamResult> convertedResults = semesters.asMap().entries.map((entry) {
      final idx = entry.key;
      final sem = entry.value;
      final semGpa = sem.semesterGPA;
      final cumulativeCgpa = getCumulativeCgpaUpTo(idx);

      return ExamResult(
        id: 'calc_sem_$idx',
        regNo: '',
        examId: 'calc_exam_$idx',
        examName: sem.name,
        gpa: semGpa.toStringAsFixed(2),
        cgpa: cumulativeCgpa.toStringAsFixed(2),
        subjects: sem.courses.map((c) => SubjectResult(
          code: '',
          name: c.name,
          grade: '',
          point: c.grade.toString(),
          credits: c.credit,
        )).toList(),
        semester: idx + 1,
      );
    }).toList();

    return Stack(
      children: [
        AmbientTimeBackground(
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              elevation: 0,
              title: const Text('CGPA Calculator'),
            ),
            body: Column(
              children: [
                // 1. Overall Result Dashboard Card (Fixed / Non-Scrollable)
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: _buildOverallDashboardCard(context, colors),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 16).copyWith(bottom: 16),
                    children: [
                      // 2. Check Your Result Card
                      _buildResultButton(context),
                      const SizedBox(height: 16),

                      // 3. Import Stored Results Card
                      _buildImportResultsCard(context, colors),
                      const SizedBox(height: 24),

                      // CGPA Calculator Prediction Line Chart
                      CgpaPredictionChart(results: convertedResults),
                      const SizedBox(height: 16),

                      // Target Planner Card
                      _buildTargetPlannerCard(context, colors),
                      const SizedBox(height: 24),

                      // 4. Semesters List Title
                      Text(
                        'Semesters Breakdown',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: colors.onSurface),
                      ),
                      const SizedBox(height: 12),

                      // 5. List of Semesters
                      ...List.generate(semesters.length, (semIndex) {
                        return _buildSemesterCard(context, semIndex, colors);
                      }),
                      
                      // Add padding at the bottom to avoid floating action button overlap
                      const SizedBox(height: 80),
                    ],
                  ),
                ),
              ],
            ),
            floatingActionButton: FloatingActionButton.extended(
              key: _addSemesterKey,
              onPressed: _addSemester,
              backgroundColor: colors.primary,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: const Text('Add Semester'),
            ),
          ),
        ),
        if (_showTour)
          GuidedTourOverlay(
            steps: [
              TourStep(
                targetKey: _cgpaHeaderKey,
                title: 'Cumulative GPA Dashboard',
                description: 'Your real-time total credits and cumulative grade point average (CGPA) will automatically compute and update here.',
              ),
              TourStep(
                targetKey: _resultButtonKey,
                title: 'Official Result Portal',
                description: 'Tap here to instantly open the DU affiliated colleges student portal in your external browser to view your official semester grades.',
              ),
              TourStep(
                targetKey: _addSemesterKey,
                title: 'Add Semester',
                description: 'Tapping this button appends a new semester block below to input more grades and customize course configurations.',
              ),
            ],
            onComplete: () {
              setState(() => _showTour = false);
              TourService.instance.completeScreenTour('cgpa_calculator');
            },
            onSkip: () {
              setState(() => _showTour = false);
              TourService.instance.completeScreenTour('cgpa_calculator');
            },
          ),
      ],
    );
  }

  // --- The Custom Result Button Widget ---
  Widget _buildResultButton(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      key: _resultButtonKey,
      elevation: 0,
      margin: EdgeInsets.zero,
      color: colors.primary.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.primary.withValues(alpha: 0.3), width: 1.5),
      ),
      child: InkWell(
        onTap: () => _launchURL('https://ducmc.du.ac.bd/result.php'),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 20.0),
          child: Row(
            children: [
              // Image/Icon Container
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(color: colors.primary.withValues(alpha: 0.1), blurRadius: 8, offset: const Offset(0, 4)),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.asset(
                    'assets/branding/ducmc.png',
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Check Your Result',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: colors.onSurface),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'DU Affiliated Colleges Portal',
                      style: TextStyle(color: colors.onSurface.withValues(alpha: 0.7), fontSize: 13),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: colors.primary,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.arrow_forward, size: 16, color: Colors.white),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSemesterCard(BuildContext context, int semIndex, ColorScheme colors) {
    final semester = semesters[semIndex];

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 0,
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.outline.withValues(alpha: 0.2), width: 1),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          key: Key('sem_${semIndex}_${semIndex == _expandedSemesterIndex}'),
          initiallyExpanded: semIndex == _expandedSemesterIndex,
          onExpansionChanged: (expanded) {
            setState(() {
              if (expanded) {
                _expandedSemesterIndex = semIndex;
              } else if (_expandedSemesterIndex == semIndex) {
                _expandedSemesterIndex = null;
              }
            });
          },
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          childrenPadding: const EdgeInsets.all(16).copyWith(top: 0),
          title: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        semester.name,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.edit, size: 16, color: colors.primary.withValues(alpha: 0.6)),
                      tooltip: 'Rename Semester',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () => _showRenameSemesterDialog(semIndex),
                    ),
                  ],
                ),
              ),
              if (semesters.length > 1)
                IconButton(
                  icon: Icon(Icons.delete_outline, color: colors.error, size: 20),
                  onPressed: () => _removeSemester(semIndex),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
            ],
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 8.0),
            child: Row(
              children: [
                _buildScoreChip(context, 'GPA: ${semester.semesterGPA.toStringAsFixed(2)}', Colors.blue),
                const SizedBox(width: 8),
                _buildScoreChip(context, 'Cumulative: ${getCumulativeCgpaUpTo(semIndex).toStringAsFixed(2)}', Colors.green),
              ],
            ),
          ),
          children: [
            const Divider(height: 24),

            // Header Row for Courses
            Padding(
              padding: const EdgeInsets.only(bottom: 8.0, left: 4, right: 4),
              child: Row(
                children: [
                  Expanded(flex: 3, child: Text('Course (Opt)', style: TextStyle(fontSize: 12, color: colors.onSurface.withOpacity(0.6)))),
                  Expanded(flex: 2, child: Text('Credits', style: TextStyle(fontSize: 12, color: colors.onSurface.withOpacity(0.6)))),
                  Expanded(flex: 3, child: Text('Grade', style: TextStyle(fontSize: 12, color: colors.onSurface.withOpacity(0.6)))),
                  const SizedBox(width: 32), // Space for delete icon
                ],
              ),
            ),

            // Courses List
            ...List.generate(semester.courses.length, (courseIndex) {
              final course = semester.courses[courseIndex];
              return CourseRowWidget(
                key: ValueKey(course),
                course: course,
                gradeScale: gradeScale,
                onUpdated: () => setState(() {}),
                onDelete: semester.courses.length > 1 ? () => _removeCourse(semIndex, courseIndex) : null,
              );
            }),

            // Add Course Button
            TextButton.icon(
              onPressed: () => _addCourse(semIndex),
              icon: const Icon(Icons.add_circle_outline, size: 18),
              label: const Text('Add Course'),
              style: TextButton.styleFrom(padding: EdgeInsets.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
            ),
          ],
        ),
      ),
    );
  }
}

class CourseRowWidget extends StatefulWidget {
  final CourseData course;
  final VoidCallback onUpdated;
  final VoidCallback? onDelete;
  final Map<String, double> gradeScale;

  const CourseRowWidget({
    super.key,
    required this.course,
    required this.onUpdated,
    required this.onDelete,
    required this.gradeScale,
  });

  @override
  State<CourseRowWidget> createState() => _CourseRowWidgetState();
}

class _CourseRowWidgetState extends State<CourseRowWidget> {
  late TextEditingController _nameController;
  late TextEditingController _creditController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.course.name);
    _creditController = TextEditingController(text: widget.course.credit.toString());
  }

  @override
  void didUpdateWidget(covariant CourseRowWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.course.name != _nameController.text) {
      _nameController.text = widget.course.name;
    }
    final parsed = double.tryParse(_creditController.text) ?? 0.0;
    if (widget.course.credit != parsed && widget.course.credit.toString() != _creditController.text) {
      _creditController.text = widget.course.credit.toString();
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _creditController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Row(
        children: [
          // Course Name
          Expanded(
            flex: 3,
            child: TextFormField(
              controller: _nameController,
              decoration: InputDecoration(
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onChanged: (val) {
                widget.course.name = val;
                final cleanCode = val.toUpperCase().replaceAll(' ', '-').trim();
                final regExp = RegExp(r'^[A-Z]{2,4}[- ]?\d{4}$', caseSensitive: false);
                if (regExp.hasMatch(cleanCode)) {
                  final matchedCredits = SubjectInformation.getCredits(cleanCode);
                  widget.course.credit = matchedCredits;
                  _creditController.text = matchedCredits.toString();
                  widget.onUpdated();
                }
              },
            ),
          ),
          const SizedBox(width: 8),

          // Typable Credits Field
          Expanded(
            flex: 2,
            child: TextFormField(
              controller: _creditController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onChanged: (val) {
                widget.course.credit = double.tryParse(val) ?? 0.0;
                widget.onUpdated();
              },
            ),
          ),

          const SizedBox(width: 8),
          // Grade Dropdown
          Expanded(
            flex: 3,
            child: DropdownButtonFormField<double>(
              value: widget.course.grade,
              isExpanded: true,
              decoration: InputDecoration(
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
              items: widget.gradeScale.entries.map((entry) {
                return DropdownMenuItem(
                  value: entry.value,
                  child: Text(
                    entry.key.split(' ')[0],
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                );
              }).toList(),
              onChanged: (val) {
                if (val != null) {
                  widget.course.grade = val;
                  widget.onUpdated();
                }
              },
            ),
          ),
          // Delete Course Button
          SizedBox(
            width: 32,
            child: IconButton(
              icon: Icon(Icons.close, size: 20, color: colors.onSurface.withValues(alpha: 0.4)),
              onPressed: widget.onDelete,
              padding: EdgeInsets.zero,
            ),
          ),
        ],
      ),
    );
  }
}