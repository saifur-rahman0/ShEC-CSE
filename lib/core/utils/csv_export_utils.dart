import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:ShEC_CSE/backend/services/accounting_service.dart';
import 'package:ShEC_CSE/backend/services/analytics_service.dart';
import 'package:ShEC_CSE/core/utils/snackbar_utils.dart';
import 'package:ShEC_CSE/features/activity_log/models/activity_log_model.dart';
import 'package:ShEC_CSE/features/alumni/models/alumni_state.dart';

class CsvExportUtils {
  /// Escapes a CSV cell per RFC 4180.
  static String escapeCell(String value) {
    final normalized = value.replaceAll('\r\n', ' ').replaceAll('\n', ' ');
    if (normalized.contains(',') || normalized.contains('"')) {
      return '"${normalized.replaceAll('"', '""')}"';
    }
    return normalized;
  }

  /// Splits a single CSV line respecting quoted fields.
  static List<String> parseCsvLine(String line) {
    final List<String> cells = [];
    final StringBuffer current = StringBuffer();
    bool inQuotes = false;

    for (int i = 0; i < line.length; i++) {
      final ch = line[i];
      if (ch == '"') {
        if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
          current.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
        }
      } else if (ch == ',' && !inQuotes) {
        cells.add(current.toString().trim());
        current.clear();
      } else {
        current.write(ch);
      }
    }
    cells.add(current.toString().trim());
    return cells;
  }

  static String buildAccountingCsv(AccountingSummary summary) {
    final df = DateFormat('yyyy-MM-dd');
    final sb = StringBuffer();
    sb.writeln('Section,Date,Title/Member,Category/Type,Amount,Remarks');
    sb.writeln('SUMMARY,${df.format(DateTime.now())},Total Collection,income,${summary.totalCollection.toStringAsFixed(2)},');
    sb.writeln('SUMMARY,${df.format(DateTime.now())},Total Expenses,expense,${summary.totalExpenses.toStringAsFixed(2)},');
    sb.writeln('SUMMARY,${df.format(DateTime.now())},Current Balance,balance,${summary.currentBalance.toStringAsFixed(2)},');

    for (final p in summary.recentPayments) {
      sb.writeln([
        'PAYMENT',
        df.format(p.paymentDate),
        escapeCell(p.memberName),
        escapeCell('${p.paymentType}${p.month.isNotEmpty ? ' (${p.month})' : ''}'),
        p.amount.toStringAsFixed(2),
        escapeCell(p.remarks ?? ''),
      ].join(','));
    }

    for (final e in summary.recentExpenses) {
      sb.writeln([
        'EXPENSE',
        df.format(e.expenseDate),
        escapeCell(e.description),
        escapeCell(e.category),
        e.amount.toStringAsFixed(2),
        escapeCell(e.remarks ?? ''),
      ].join(','));
    }

    return sb.toString();
  }

  static String buildAnalyticsCsv(
    AnalyticsData data,
    List<Map<String, dynamic>> leaderboard,
  ) {
    final sb = StringBuffer();
    sb.writeln('Metric,Value');
    sb.writeln('Total Active Members,${data.totalUsers}');
    sb.writeln('Total Alumni,${data.totalAlumni}');
    sb.writeln('Certificates Issued,${data.totalCertificates}');
    sb.writeln('Open Feedback,${data.openFeedback}');
    sb.writeln('Total Feedback,${data.totalFeedback}');
    sb.writeln('Active Notices,${data.activeNotices}');

    if (leaderboard.isNotEmpty) {
      sb.writeln('');
      sb.writeln('Rank,Committee Member,Designation,Contribution Score');
      for (int i = 0; i < leaderboard.length; i++) {
        final row = leaderboard[i];
        sb.writeln([
          '${i + 1}',
          escapeCell((row['name'] ?? '').toString()),
          escapeCell((row['designation'] ?? '').toString()),
          '${row['score'] ?? 0}',
        ].join(','));
      }
    }
    return sb.toString();
  }

  static String buildActivityLogsCsv(List<ActivityLog> logs) {
    final df = DateFormat('yyyy-MM-dd HH:mm');
    final sb = StringBuffer();
    sb.writeln('Timestamp,Actor,Designation,Action,Module,Entity Title');
    for (final log in logs) {
      sb.writeln([
        df.format(log.createdAt.toLocal()),
        escapeCell(log.userName),
        escapeCell(log.userDesignation),
        escapeCell(log.action),
        escapeCell(log.module),
        escapeCell(log.entityTitle),
      ].join(','));
    }
    return sb.toString();
  }

  /// Parses Alumni CSV text into [AlumniItem] objects.
  /// Expected columns: name,batch,session,passing_year,company,current_position,email,phone,city,open_to_mentor
  static List<AlumniItem> parseAlumniCsv(String rawCsv) {
    final lines = rawCsv
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    if (lines.isEmpty) return [];

    final List<AlumniItem> parsed = [];
    for (int i = 0; i < lines.length; i++) {
      final cols = parseCsvLine(lines[i]);
      if (cols.isEmpty || cols.first.isEmpty) continue;

      // Skip header row if detected
      if (i == 0 && cols.first.toLowerCase() == 'name') continue;

      String col(int index) => index < cols.length ? cols[index] : '';
      final mentorRaw = col(9).toLowerCase();
      final openToMentor = mentorRaw == 'true' || mentorRaw == 'yes' || mentorRaw == '1';

      parsed.add(AlumniItem(
        id: '',
        name: col(0),
        batch: col(1),
        session: col(2),
        passingYear: col(3),
        company: col(4),
        currentPosition: col(5),
        email: col(6),
        phone: col(7),
        city: col(8),
        isOpenToMentor: openToMentor,
      ));
    }
    return parsed;
  }

  /// Saves CSV to local storage (Downloads on Android, Documents elsewhere) and copies to clipboard.
  static Future<void> saveAndCopyCsv(
    BuildContext context, {
    required String filename,
    required String csvContent,
  }) async {
    await Clipboard.setData(ClipboardData(text: csvContent));
    String? savedPath;
    try {
      Directory targetDir;
      if (Platform.isAndroid) {
        final dlDir = Directory('/storage/emulated/0/Download/ShEC CPC');
        if (!await dlDir.exists()) {
          await dlDir.create(recursive: true);
        }
        targetDir = dlDir;
      } else {
        targetDir = await getApplicationDocumentsDirectory();
      }
      final file = File('${targetDir.path}/$filename');
      await file.writeAsString(csvContent);
      savedPath = file.path;
    } catch (_) {
      try {
        final fallbackDir = await getApplicationDocumentsDirectory();
        final file = File('${fallbackDir.path}/$filename');
        await file.writeAsString(csvContent);
        savedPath = file.path;
      } catch (_) {}
    }

    if (context.mounted) {
      SnackBarUtils.showSuccess(
        context,
        savedPath != null
            ? 'Exported $filename & copied CSV to clipboard!'
            : 'CSV copied to clipboard!',
      );
    }
  }
}
