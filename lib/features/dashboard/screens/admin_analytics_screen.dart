import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:ShEC_CSE/backend/services/analytics_service.dart';
import 'package:ShEC_CSE/core/utils/csv_export_utils.dart';
import 'package:ShEC_CSE/features/dashboard/presentation/widgets/ambient_background.dart';
import 'package:ShEC_CSE/features/profile/models/profile_state.dart';
import 'package:ShEC_CSE/backend/services/activity_service.dart';

class AdminAnalyticsScreen extends StatefulWidget {
  const AdminAnalyticsScreen({super.key});

  @override
  State<AdminAnalyticsScreen> createState() => _AdminAnalyticsScreenState();
}

class _AdminAnalyticsScreenState extends State<AdminAnalyticsScreen> {
  AnalyticsData? _data;
  List<Map<String, dynamic>> _leaderboard = [];
  bool _isLoading = true;
  bool _isExporting = false;

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  Future<void> _fetchData() async {
    setState(() => _isLoading = true);
    try {
      final data = await AnalyticsService.fetchDashboardAnalytics();
      final leaderboard = await ActivityService.fetchLeaderboard();
      if (mounted) {
        setState(() {
          _data = data;
          _leaderboard = leaderboard;
        });
      }
    } catch (e) {
      debugPrint('Error fetching analytics: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _exportAsPdf() async {
    if (_data == null) return;
    setState(() => _isExporting = true);
    try {
      final data = _data!;
      final df = DateFormat('dd MMM yyyy, hh:mm a');
      final pdf = pw.Document();

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          build: (_) => [
            pw.Text('ShEC CPC — Admin Analytics Report',
                style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 4),
            pw.Text('Generated: ${df.format(DateTime.now())}',
                style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
            pw.SizedBox(height: 16),
            pw.TableHelper.fromTextArray(
              headers: ['Metric', 'Count'],
              data: [
                ['Total Active Members', '${data.totalUsers}'],
                ['Total Alumni', '${data.totalAlumni}'],
                ['Certificates Issued', '${data.totalCertificates}'],
                ['Open Feedback / Bugs', '${data.openFeedback} / ${data.totalFeedback}'],
                ['Active Notices', '${data.activeNotices}'],
              ],
            ),
            if (_leaderboard.isNotEmpty) ...[
              pw.SizedBox(height: 20),
              pw.Text('Committee Contribution Leaderboard',
                  style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 8),
              pw.TableHelper.fromTextArray(
                headers: ['#', 'Name', 'Designation', 'Score'],
                data: _leaderboard.asMap().entries.map((e) {
                  final row = e.value;
                  return [
                    '${e.key + 1}',
                    (row['name'] ?? '').toString(),
                    (row['designation'] ?? '').toString(),
                    '${row['score'] ?? 0}',
                  ];
                }).toList(),
              ),
            ],
          ],
        ),
      );

      final bytes = await pdf.save();
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'ShEC_CPC_Analytics_${DateFormat('yyyyMMdd').format(DateTime.now())}.pdf',
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _exportAsCsv() async {
    if (_data == null) return;
    final csv = CsvExportUtils.buildAnalyticsCsv(_data!, _leaderboard);
    await CsvExportUtils.saveAndCopyCsv(
      context,
      filename: 'ShEC_CPC_Analytics_${DateFormat('yyyyMMdd').format(DateTime.now())}.csv',
      csvContent: csv,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return AmbientTimeBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          elevation: 0,
          title: const Text('Admin Analytics'),
          actions: [
            if (_data != null)
              _isExporting
                  ? const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 20),
                      child: Center(
                        child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2)),
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.table_chart_outlined),
                          tooltip: 'Export as CSV',
                          onPressed: _exportAsCsv,
                        ),
                        IconButton(
                          icon: const Icon(Icons.picture_as_pdf_rounded),
                          tooltip: 'Export as PDF',
                          onPressed: _exportAsPdf,
                        ),
                      ],
                    ),
          ],
        ),
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: _isLoading
              ? const Center(key: ValueKey('loading'), child: CircularProgressIndicator())
              : _data == null
                  ? const Center(key: ValueKey('error'), child: Text('Failed to load analytics'))
                  : RefreshIndicator(
                      key: const ValueKey('content'),
                      onRefresh: _fetchData,
                      child: ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          _buildStatCard(
                            colors,
                            title: 'Total Active Members',
                            value: _data!.totalUsers.toString(),
                            icon: Icons.people_alt_rounded,
                            color: Colors.blue,
                          ),
                          const SizedBox(height: 16),
                          _buildStatCard(
                            colors,
                            title: 'Total Alumni',
                            value: _data!.totalAlumni.toString(),
                            icon: Icons.school_rounded,
                            color: Colors.teal,
                          ),
                          const SizedBox(height: 16),
                          _buildStatCard(
                            colors,
                            title: 'Certificates Issued',
                            value: _data!.totalCertificates.toString(),
                            icon: Icons.workspace_premium_rounded,
                            color: Colors.amber.shade700,
                          ),
                          const SizedBox(height: 16),
                          _buildStatCard(
                            colors,
                            title: 'Open Feedback / Bugs',
                            value: '${_data!.openFeedback} / ${_data!.totalFeedback}',
                            icon: Icons.bug_report_rounded,
                            color: Colors.redAccent,
                          ),
                          const SizedBox(height: 16),
                          _buildStatCard(
                            colors,
                            title: 'Active Notices',
                            value: _data!.activeNotices.toString(),
                            icon: Icons.campaign_rounded,
                            color: Colors.purple,
                          ),
                          if (currentProfile.value.designation == 'President' ||
                              currentProfile.value.designation == 'Vice President' ||
                              currentProfile.value.role == UserRole.superUser) ...[
                            const SizedBox(height: 24),
                            _buildLeaderboardSection(colors),
                          ],
                        ],
                      ),
                    ),
        ),
      ),
    );
  }

  Widget _buildLeaderboardSection(ColorScheme colors) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.outline.withValues(alpha: 0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.leaderboard_rounded, color: Colors.amber.shade700, size: 24),
              const SizedBox(width: 8),
              Text(
                'Committee Leaderboard',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: colors.onSurface,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_leaderboard.isEmpty)
            const Text(
              'No contribution data recorded yet.',
              style: TextStyle(fontStyle: FontStyle.italic, color: Colors.grey),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _leaderboard.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final user = _leaderboard[index];
                final name = user['name'] as String;
                final designation = user['designation'] as String;
                final score = user['score'] as int;
                
                // Show medals for top 3
                Widget rankIcon;
                if (index == 0) {
                  rankIcon = const Icon(Icons.emoji_events, color: Colors.amber);
                } else if (index == 1) {
                  rankIcon = const Icon(Icons.emoji_events, color: Colors.grey);
                } else if (index == 2) {
                  rankIcon = const Icon(Icons.emoji_events, color: Colors.brown);
                } else {
                  rankIcon = CircleAvatar(
                    radius: 12,
                    backgroundColor: colors.primaryContainer,
                    child: Text('${index + 1}', style: TextStyle(fontSize: 10, color: colors.onPrimaryContainer, fontWeight: FontWeight.bold)),
                  );
                }

                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: rankIcon,
                  title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(designation, style: TextStyle(fontSize: 12, color: colors.onSurface.withValues(alpha: 0.6))),
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: colors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '$score pts',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: colors.primary,
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildStatCard(
    ColorScheme colors, {
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.outline.withValues(alpha: 0.1)),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.1),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 32),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurface.withValues(alpha: 0.6),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: colors.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
