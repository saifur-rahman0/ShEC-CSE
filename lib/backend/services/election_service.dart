import 'package:supabase_flutter/supabase_flutter.dart';

class ElectionService {
  static final _db = Supabase.instance.client;

  // ─── Elections ───────────────────────────────────────
  static Future<List<Map<String, dynamic>>> fetchElections() async {
    final response = await _db
        .from('elections')
        .select('*, election_candidates(count)')
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(response);
  }

  static Future<Map<String, dynamic>> fetchElectionById(String id) async {
    final response = await _db
        .from('elections')
        .select('*')
        .eq('id', id)
        .single();
    return Map<String, dynamic>.from(response);
  }

  // ─── Candidates ──────────────────────────────────────
  static Future<List<Map<String, dynamic>>> fetchCandidates(String electionId) async {
    final response = await _db
        .from('election_candidates')
        .select('*, profiles(full_name, avatar_url, session, batch)')
        .eq('election_id', electionId)
        .eq('is_approved', true)
        .order('vote_count', ascending: false);
    return List<Map<String, dynamic>>.from(response);
  }

  static Future<void> declareCandidacy({
    required String electionId,
    required String candidateId,
    String? manifesto,
    String? photoUrl,
  }) async {
    await _db.from('election_candidates').insert({
      'election_id': electionId,
      'candidate_id': candidateId,
      'manifesto': manifesto,
      'photo_url': photoUrl,
      'is_approved': false,
    });
  }

  // ─── Voting ──────────────────────────────────────────
  static Future<bool> hasUserVoted(String electionId, String userId) async {
    final response = await _db
        .from('election_votes')
        .select('id')
        .eq('election_id', electionId)
        .eq('voter_id', userId);
    return (response as List).isNotEmpty;
  }

  static Future<void> castVote({
    required String electionId,
    required String voterId,
    required String candidateId,
  }) async {
    await _db.from('election_votes').insert({
      'election_id': electionId,
      'voter_id': voterId,
      'candidate_id': candidateId,
    });
    // Increment vote count
    await _db.rpc('increment_vote_count', params: {'candidate_id': candidateId});
  }

  /// Returns the candidate_id the user voted for (null if not voted)
  static Future<String?> getUserVote(String electionId, String userId) async {
    final response = await _db
        .from('election_votes')
        .select('candidate_id')
        .eq('election_id', electionId)
        .eq('voter_id', userId);
    if ((response as List).isEmpty) return null;
    return response.first['candidate_id'] as String?;
  }

  // ─── Admin ───────────────────────────────────────────
  static Future<void> createElection({
    required String title,
    required String position,
    required DateTime votingStart,
    required DateTime votingEnd,
    required String createdBy,
  }) async {
    await _db.from('elections').insert({
      'title': title,
      'position': position,
      'voting_start': votingStart.toIso8601String(),
      'voting_end': votingEnd.toIso8601String(),
      'status': 'upcoming',
      'created_by': createdBy,
    });
  }

  static Future<void> approveCandidate(String candidateId) async {
    await _db
        .from('election_candidates')
        .update({'is_approved': true}).eq('id', candidateId);
  }
}
