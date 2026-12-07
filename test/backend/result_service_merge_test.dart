import 'package:flutter_test/flutter_test.dart';
import 'package:ShEC_CSE/backend/services/result_service.dart';
import 'package:ShEC_CSE/features/results/models/result_state.dart';

void main() {
  group('ResultService.mergeResultsWithImprovements', () {
    test('merges improved subject grades into matching main semester without duplicating semesters', () {
      final mainSem1 = ExamResult(
        id: 'r1',
        regNo: '12345',
        examId: 'e1',
        examName: '1st Semester Final',
        gpa: '2.80',
        cgpa: '2.80',
        semester: 1,
        subjects: [
          SubjectResult(code: 'CSE-1101', name: 'Intro', grade: 'C', point: '2.25', credits: 3.0),
          SubjectResult(code: 'MATH-1105', name: 'Math', grade: 'A', point: '3.75', credits: 3.0),
        ],
      );

      final impSem1 = ExamResult(
        id: 'r2',
        regNo: '12345',
        examId: 'e1_imp',
        examName: '1st Semester Improvement',
        gpa: '0.0',
        cgpa: '0.0',
        semester: 1,
        isImprovement: true,
        subjects: [
          // Improved CSE-1101 from 2.25 -> 3.50
          SubjectResult(code: 'CSE-1101', name: 'Intro', grade: 'A-', point: '3.50', credits: 3.0),
          // Lower score on MATH-1105 should NOT overwrite existing higher grade
          SubjectResult(code: 'MATH-1105', name: 'Math', grade: 'B', point: '3.00', credits: 3.0),
        ],
      );

      final merged = ResultService.mergeResultsWithImprovements([impSem1, mainSem1]);

      expect(merged.length, 1);
      final sem1 = merged.first;
      expect(sem1.semester, 1);

      final cse = sem1.subjects.firstWhere((s) => s.code == 'CSE-1101');
      final math = sem1.subjects.firstWhere((s) => s.code == 'MATH-1105');

      expect(cse.grade, 'A-');
      expect(cse.point, '3.50');
      expect(cse.isImproved, isTrue);

      expect(math.grade, 'A');
      expect(math.point, '3.75');
      expect(math.isImproved, isFalse);
    });

    test('returns empty list for empty input', () {
      expect(ResultService.mergeResultsWithImprovements([]), isEmpty);
    });
  });
}
