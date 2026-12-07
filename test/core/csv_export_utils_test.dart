import 'package:flutter_test/flutter_test.dart';
import 'package:ShEC_CSE/backend/services/analytics_service.dart';
import 'package:ShEC_CSE/core/utils/csv_export_utils.dart';
import 'package:ShEC_CSE/features/activity_log/models/activity_log_model.dart';

void main() {
  group('CsvExportUtils', () {
    test('escapeCell quotes commas, doubles internal quotes, and flattens newlines', () {
      expect(CsvExportUtils.escapeCell('plain'), 'plain');
      expect(CsvExportUtils.escapeCell('Dhaka, BD'), '"Dhaka, BD"');
      expect(CsvExportUtils.escapeCell('Say "Hi"'), '"Say ""Hi"""');
      expect(CsvExportUtils.escapeCell('Line 1\nLine 2'), 'Line 1 Line 2');
    });

    test('parseCsvLine parses quoted fields and escaped quotes accurately', () {
      final cols = CsvExportUtils.parseCsvLine(
        'Alice,"Dhaka, Bangladesh","Senior ""Lead"" Dev",yes',
      );
      expect(cols, [
        'Alice',
        'Dhaka, Bangladesh',
        'Senior "Lead" Dev',
        'yes',
      ]);
    });

    test('parseAlumniCsv skips header, ignores blank lines, and parses flags', () {
      const raw = '''
name,batch,session,passing_year,company,current_position,email,phone,city,open_to_mentor

"Rahim, Md.",10th,2019-20,2024,"Tech Corp, Ltd",Software Engineer,rahim@example.com,01700000000,Dhaka,yes
Karim Uddin,9th,2018-19,2023,Acme,Backend Dev,karim@example.com,,Chattogram,0
''';
      final items = CsvExportUtils.parseAlumniCsv(raw);
      expect(items.length, 2);

      expect(items[0].name, 'Rahim, Md.');
      expect(items[0].batch, '10th');
      expect(items[0].company, 'Tech Corp, Ltd');
      expect(items[0].isOpenToMentor, isTrue);

      expect(items[1].name, 'Karim Uddin');
      expect(items[1].city, 'Chattogram');
      expect(items[1].isOpenToMentor, isFalse);
    });

    test('buildAnalyticsCsv includes summary metrics and leaderboard rows', () {
      final data = AnalyticsData(
        totalUsers: 120,
        totalAlumni: 45,
        totalCertificates: 30,
        totalFeedback: 18,
        openFeedback: 4,
        activeNotices: 7,
      );
      final leaderboard = [
        {'name': 'Tariq, Hasan', 'designation': 'President', 'score': 95},
        {'name': 'Nadia Islam', 'designation': 'Treasurer', 'score': 82},
      ];

      final csv = CsvExportUtils.buildAnalyticsCsv(data, leaderboard);
      expect(csv, contains('Total Active Members,120'));
      expect(csv, contains('Total Alumni,45'));
      expect(csv, contains('1,"Tariq, Hasan",President,95'));
      expect(csv, contains('2,Nadia Islam,Treasurer,82'));
    });

    test('buildActivityLogsCsv formats header and escapes entity titles', () {
      final logs = [
        ActivityLog(
          id: 'log-1',
          userId: 'u1',
          userName: 'Saiful Islam',
          userDesignation: 'President',
          action: 'rejected',
          module: 'notices',
          entityTitle: 'Exam Notice, Spring (Reason: Duplicate)',
          createdAt: DateTime(2026, 12, 7, 10, 30),
        ),
      ];

      final csv = CsvExportUtils.buildActivityLogsCsv(logs);
      expect(
        csv,
        contains('Timestamp,Actor,Designation,Action,Module,Entity Title'),
      );
      expect(
        csv,
        contains(
          'Saiful Islam,President,rejected,notices,"Exam Notice, Spring (Reason: Duplicate)"',
        ),
      );
    });
  });
}
