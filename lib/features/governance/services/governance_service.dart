import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:ShEC_CSE/features/governance/models/poll_model.dart';
import 'package:ShEC_CSE/features/governance/models/election_model.dart';
import 'package:ShEC_CSE/features/profile/models/profile_state.dart';

class GovernanceService {
  static final SupabaseClient _client = Supabase.instance.client;

  // ==========================================
  // POLLS
  // ==========================================

  static Future<List<Poll>> fetchActivePolls() async {
    try {
      final response = await _client
          .from('polls')
          .select('*, options:poll_options(*)')
          .order('created_at', ascending: false);
          
      return response.map((p) => Poll.fromJson(p)).toList();
    } catch (e) {
      debugPrint('Error fetching polls: $e');
      rethrow;
    }
  }

  static Future<void> createPoll(Poll poll, List<String> optionTexts, String userId) async {
    try {
      final pollData = {
        'title': poll.title,
        'description': poll.description,
        'is_public': poll.isPublic,
        'start_time': poll.startTime?.toIso8601String(),
        'deadline': poll.deadline?.toIso8601String(),
        'created_by': userId,
      };

      final insertedPoll = await _client.from('polls').insert(pollData).select().single();
      final pollId = insertedPoll['id'] as String;

      final optionsData = optionTexts.map((text) => {
        'poll_id': pollId,
        'text_value': text,
        'vote_count': 0,
      }).toList();

      await _client.from('poll_options').insert(optionsData);
      
      // Simulate Push Notification
      debugPrint('Simulating Push Notification: "New Poll: ${poll.title}" to channel: Polls');
    } catch (e) {
      debugPrint('Error creating poll: $e');
      rethrow;
    }
  }

  static Future<void> castPollVote(String pollId, String optionId, String userId) async {
    try {
      await _client.from('poll_votes').insert({
        'poll_id': pollId,
        'option_id': optionId,
        'user_id': userId,
      });

      // Increment the vote count for the option
      // In a real production app, this should be an RPC or Trigger to prevent race conditions.
      final optionData = await _client.from('poll_options').select('vote_count').eq('id', optionId).single();
      final int currentCount = optionData['vote_count'] as int? ?? 0;
      await _client.from('poll_options').update({'vote_count': currentCount + 1}).eq('id', optionId);

    } catch (e) {
      debugPrint('Error casting poll vote: $e');
      rethrow;
    }
  }

  static Future<List<PollVote>> fetchVotesForPoll(String pollId) async {
    try {
      final response = await _client.from('poll_votes').select().eq('poll_id', pollId);
      return response.map((v) => PollVote.fromJson(v)).toList();
    } catch (e) {
      debugPrint('Error fetching poll votes: $e');
      return [];
    }
  }

  static Future<PollVote?> fetchUserPollVote(String pollId, String userId) async {
    try {
      final response = await _client
          .from('poll_votes')
          .select()
          .eq('poll_id', pollId)
          .eq('user_id', userId)
          .maybeSingle();
      if (response != null) {
        return PollVote.fromJson(response);
      }
      return null;
    } catch (e) {
      debugPrint('Error fetching user poll vote: $e');
      return null;
    }
  }

  // ==========================================
  // ELECTIONS
  // ==========================================

  static Future<List<Election>> fetchElections() async {
    try {
      final response = await _client
          .from('elections')
          .select('*, candidates:election_candidates(*, profiles(first_name, last_name, batch))')
          .order('created_at', ascending: false);

      return response.map((e) => Election.fromJson(e)).toList();
    } catch (e) {
      debugPrint('Error fetching elections: $e');
      rethrow;
    }
  }

  static Future<void> createElection(Election election, String userId) async {
    try {
      final data = {
        'title': election.title,
        'position': election.position,
        'nomination_start': election.nominationStart?.toIso8601String(),
        'nomination_end': election.nominationEnd?.toIso8601String(),
        'voting_start': election.votingStart?.toIso8601String(),
        'voting_end': election.votingEnd?.toIso8601String(),
        'status': election.status,
        'eligibility': election.eligibility,
        'created_by': userId,
      };

      await _client.from('elections').insert(data);
      
      // Simulate Push Notification
      debugPrint('Simulating Push Notification: "New Election: ${election.title}" to channel: Elections');
    } catch (e) {
      debugPrint('Error creating election: $e');
      rethrow;
    }
  }

  static Future<void> updateElectionStatus(String electionId, String status) async {
    try {
      await _client.from('elections').update({'status': status}).eq('id', electionId);
    } catch (e) {
      debugPrint('Error updating election status: $e');
      rethrow;
    }
  }

  static Future<void> applyForCandidacy(String electionId, String userId, String manifesto, String? photoUrl) async {
    try {
      await _client.from('election_candidates').insert({
        'election_id': electionId,
        'candidate_id': userId,
        'manifesto': manifesto,
        'photo_url': photoUrl,
      });
    } catch (e) {
      debugPrint('Error applying for candidacy: $e');
      rethrow;
    }
  }

  static Future<void> approveCandidate(String candidateRowId, bool isApproved) async {
    try {
      await _client.from('election_candidates').update({'is_approved': isApproved}).eq('id', candidateRowId);
    } catch (e) {
      debugPrint('Error approving candidate: $e');
      rethrow;
    }
  }

  static Future<void> castElectionVote(String electionId, String candidateRowId, String userId) async {
    try {
      await _client.from('election_votes').insert({
        'election_id': electionId,
        'candidate_id': candidateRowId,
        'voter_id': userId,
      });

      // Increment vote count
      final data = await _client.from('election_candidates').select('vote_count').eq('id', candidateRowId).single();
      final currentCount = data['vote_count'] as int? ?? 0;
      await _client.from('election_candidates').update({'vote_count': currentCount + 1}).eq('id', candidateRowId);
      
    } catch (e) {
      debugPrint('Error casting election vote: $e');
      rethrow;
    }
  }
  
  static Future<ElectionVote?> fetchUserElectionVote(String electionId, String userId) async {
    try {
      final response = await _client
          .from('election_votes')
          .select()
          .eq('election_id', electionId)
          .eq('voter_id', userId)
          .maybeSingle();
      if (response != null) {
        return ElectionVote.fromJson(response);
      }
      return null;
    } catch (e) {
      debugPrint('Error fetching user election vote: $e');
      return null;
    }
  }

  static Future<List<Map<String, dynamic>>> fetchDetailedPollVotes(String pollId) async {
    try {
      final response = await _client
          .from('poll_votes')
          .select('*, profiles(first_name, last_name, batch), poll_options(text_value)')
          .eq('poll_id', pollId);
      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      debugPrint('Error fetching detailed poll votes: $e');
      return [];
    }
  }
}
