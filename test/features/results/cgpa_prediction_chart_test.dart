import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ShEC_CSE/features/results/models/result_state.dart';
import 'package:ShEC_CSE/features/results/screens/cgpa_prediction_chart.dart';

List<ExamResult> _buildCompletedEightSemesters() {
  return List.generate(8, (i) {
    final sem = i + 1;
    final gpa = (3.30 + i * 0.08).toStringAsFixed(2);
    final cgpa = (3.30 + i * 0.05).toStringAsFixed(2);
    return ExamResult(
      id: 'res-$sem',
      regNo: '20201234',
      examId: 'ex-$sem',
      examName: 'Semester $sem Final',
      gpa: gpa,
      cgpa: cgpa,
      subjects: const [],
      semester: sem,
    );
  });
}

void main() {
  group('CgpaPredictionChart', () {
    test('hitTestSemester maps x offsets to nearest semester index and clamps', () {
      // Width 350 => paddingLeft 34, paddingRight 16 => chartWidth 300, step ~42.86 for 8 sems
      expect(
        CgpaPredictionChart.hitTestSemester(dx: 0, width: 350, totalSemesters: 8),
        0,
      );
      expect(
        CgpaPredictionChart.hitTestSemester(dx: 34, width: 350, totalSemesters: 8),
        0,
      );
      expect(
        CgpaPredictionChart.hitTestSemester(dx: 334, width: 350, totalSemesters: 8),
        7,
      );
      expect(
        CgpaPredictionChart.hitTestSemester(
          dx: 334,
          width: 350,
          totalSemesters: 8,
          maxVisibleIndex: 4,
        ),
        4,
      );
    });

    testWidgets(
      'renders 8 completed semesters on narrow width without overflow and supports tap & hover',
      (tester) async {
        final results = _buildCompletedEightSemesters();

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: SizedBox(
                  width: 320,
                  child: CgpaPredictionChart(results: results),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          find.text('Congratulations! All 8 semesters completed.'),
          findsOneWidget,
        );
        expect(
          find.text('Tap, drag, or hover on the chart to inspect any semester'),
          findsOneWidget,
        );

        // Tap near the right edge of the chart to inspect Semester 8
        final chartFinder = find.byKey(const Key('cgpa_chart_surface'));
        final chartRect = tester.getRect(chartFinder);

        await tester.tapAt(Offset(chartRect.right - 20, chartRect.center.dy));
        await tester.pumpAndSettle();

        expect(find.text('Semester 8 Final'), findsOneWidget);
        expect(find.text('S8'), findsOneWidget);

        // Clear pinned selection using close icon
        await tester.tap(find.byIcon(Icons.close_rounded));
        await tester.pumpAndSettle();
        expect(
          find.text('Tap, drag, or hover on the chart to inspect any semester'),
          findsOneWidget,
        );

        // Hover pointer over left edge to inspect Semester 1
        final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await gesture.addPointer(location: Offset.zero);
        addTearDown(gesture.removePointer);
        await tester.pump();

        await gesture.moveTo(Offset(chartRect.left + 34, chartRect.center.dy));
        await tester.pumpAndSettle();

        expect(find.text('Semester 1 Final'), findsOneWidget);
        expect(find.text('S1'), findsOneWidget);
      },
    );
  });
}
