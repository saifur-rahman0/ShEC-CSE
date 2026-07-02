import 'package:supabase_flutter/supabase_flutter.dart';

class AnalyticsData {
  final int totalUsers;
  final int totalAlumni;
  final int totalCertificates;
  final int totalFeedback;
  final int openFeedback;
  final int activeNotices;
  
  AnalyticsData({
    required this.totalUsers,
    required this.totalAlumni,
    required this.totalCertificates,
    required this.totalFeedback,
    required this.openFeedback,
    required this.activeNotices,
  });
}

class AnalyticsService {
  static final SupabaseClient _client = Supabase.instance.client;

  static Future<AnalyticsData> fetchDashboardAnalytics() async {
    final usersRes = await _client.from('profiles').select('id, is_approved').eq('is_approved', true);
    final alumniRes = await _client.from('alumni').select('id, is_approved').eq('is_approved', true);
    final certsRes = await _client.from('certificates').select('id');
    final feedbackRes = await _client.from('feedbacks').select('id, status');
    final noticeRes = await _client.from('notices').select('id');

    int openFeedbacks = 0;
    for (var f in feedbackRes) {
      if (f['status'] == 'open') openFeedbacks++;
    }

    return AnalyticsData(
      totalUsers: usersRes.length,
      totalAlumni: alumniRes.length,
      totalCertificates: certsRes.length,
      totalFeedback: feedbackRes.length,
      openFeedback: openFeedbacks,
      activeNotices: noticeRes.length,
    );
  }
}
