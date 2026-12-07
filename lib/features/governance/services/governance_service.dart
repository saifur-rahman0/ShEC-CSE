import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:ShEC_CSE/features/governance/models/poll_model.dart';
import 'package:ShEC_CSE/features/governance/models/election_model.dart';
import 'package:ShEC_CSE/features/profile/models/profile_state.dart';
import 'package:ShEC_CSE/backend/services/notification_service.dart';
import 'package:ShEC_CSE/backend/services/activity_service.dart';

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
        'start_time': poll.startTime?.toUtc().toIso8601String(),
        'deadline': poll.deadline?.toUtc().toIso8601String(),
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
      
      // Log the activity
      await ActivityService.log(
        action: 'created',
        module: 'polls',
        entityTitle: poll.title,
        entityId: pollId,
      );

      // Simulate Push Notification
      debugPrint('Simulating Push Notification: "New Poll: ${poll.title}" to channel: Polls');
    } catch (e) {
      debugPrint('Error creating poll: $e');
      rethrow;
    }
  }

  static Future<void> updatePoll(Poll poll) async {
    try {
      await _client.from('polls').update({
        'title': poll.title,
        'description': poll.description,
        'is_public': poll.isPublic,
        'start_time': poll.startTime?.toUtc().toIso8601String(),
        'deadline': poll.deadline?.toUtc().toIso8601String(),
      }).eq('id', poll.id);
    } catch (e) {
      debugPrint('Error updating poll: $e');
      rethrow;
    }
  }

  static Future<void> deletePoll(String pollId) async {
    try {
      await _client.from('polls').delete().eq('id', pollId);
    } catch (e) {
      debugPrint('Error deleting poll: $e');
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

      // Increment the vote count atomically via RPC, falling back to direct update if RPC is not deployed yet.
      try {
        await _client.rpc('increment_poll_vote_count', params: {'target_option_id': optionId});
      } catch (_) {
        final optionData = await _client.from('poll_options').select('vote_count').eq('id', optionId).single();
        final int currentCount = optionData['vote_count'] as int? ?? 0;
        await _client.from('poll_options').update({'vote_count': currentCount + 1}).eq('id', optionId);
      }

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
          .select('*, positions:election_positions(*, candidates:election_candidates(*, profiles(first_name, last_name, batch), election_candidate_endorsements(count)))')
          .order('created_at', ascending: false);

      return response.map((e) => Election.fromJson(e)).toList();
    } catch (e) {
      debugPrint('Error fetching elections: $e');
      rethrow;
    }
  }

  static Future<List<Map<String, dynamic>>> fetchEligibleCandidates() async {
    try {
      final response = await _client
          .from('profiles')
          .select('id, first_name, last_name, batch, profile_pic')
          .eq('is_approved', true)
          .order('first_name');
      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      debugPrint('Error fetching eligible candidates: $e');
      return [];
    }
  }

  static Future<void> createElectionWithCandidates(
    Election election, 
    String userId, 
    List<Map<String, dynamic>> positionsWithCandidatesData
  ) async {
    try {
      final data = {
        'title': election.title,
        'nomination_start': election.nominationStart?.toUtc().toIso8601String(),
        'nomination_end': election.nominationEnd?.toUtc().toIso8601String(),
        'voting_start': election.votingStart?.toUtc().toIso8601String(),
        'voting_end': election.votingEnd?.toUtc().toIso8601String(),
        'status': election.status,
        'eligibility': election.eligibility,
        'created_by': userId,
      };

      final response = await _client.from('elections').insert(data).select('id').single();
      final String newElectionId = response['id'] as String;

      for (int i = 0; i < positionsWithCandidatesData.length; i++) {
        final posData = positionsWithCandidatesData[i];
        final String title = posData['title'] as String;
        final List<Map<String, dynamic>> candidates = List<Map<String, dynamic>>.from(posData['candidates'] ?? []);

        // Insert position
        final posResponse = await _client.from('election_positions').insert({
          'election_id': newElectionId,
          'title': title,
          'order_index': i,
        }).select('id').single();

        final String newPositionId = posResponse['id'] as String;

        // Insert candidates if any
        if (candidates.isNotEmpty) {
          final candidatesData = candidates.map((c) {
            final rawPledges = c['pledges'];
            final pledgesList = rawPledges is List ? List<String>.from(rawPledges) : <String>[];
            return {
              'position_id': newPositionId,
              'candidate_id': c['candidate_id'],
              'manifesto': c['manifesto'] ?? '',
              'photo_url': c['photo_url'],
              'is_approved': c['is_approved'] ?? true, // Approved directly by admin
              'pledges': pledgesList,
            };
          }).toList();
          await _client.from('election_candidates').insert(candidatesData);
        }
      }
      
      // Log the activity
      await ActivityService.log(
        action: 'created',
        module: 'elections',
        entityTitle: election.title,
        entityId: newElectionId,
      );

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

  static Future<void> applyForCandidacy({
    required String positionId,
    required String userId,
    required String manifesto,
    required List<String> pledges,
    String? photoUrl,
  }) async {
    try {
      await _client.from('election_candidates').insert({
        'position_id': positionId,
        'candidate_id': userId,
        'manifesto': manifesto,
        'pledges': pledges,
        'photo_url': photoUrl,
        'is_approved': false,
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

  static Future<int> fetchTotalApprovedVoterCount() async {
    try {
      final response = await _client
          .from('profiles')
          .select('id')
          .eq('is_approved', true);
      return (response as List).length;
    } catch (e) {
      debugPrint('Error fetching total approved voter count: $e');
      return 0;
    }
  }

  /// Estimates voter turnout from max votes cast across positions in an election.
  static ({int votersCast, double percentage}) computeElectionTurnout(
    Election election,
    int totalEligibleVoters,
  ) {
    int maxPositionVotes = 0;
    for (final pos in election.positions) {
      final posSum = pos.candidates.fold<int>(0, (sum, c) => sum + c.voteCount);
      if (posSum > maxPositionVotes) {
        maxPositionVotes = posSum;
      }
    }
    if (totalEligibleVoters <= 0) {
      return (votersCast: maxPositionVotes, percentage: 0.0);
    }
    final pct = ((maxPositionVotes / totalEligibleVoters) * 100).clamp(0.0, 100.0);
    return (votersCast: maxPositionVotes, percentage: pct);
  }

  static Future<void> castElectionVotesBatch(List<Map<String, dynamic>> votesData, List<String> candidateIds) async {
    if (votesData.isEmpty) return;
    try {
      final voterId = votesData.first['voter_id'] as String?;
      final positionIds = votesData.map((v) => v['position_id'] as String).toList();
      if (voterId != null && positionIds.isNotEmpty) {
        final existing = await _client
            .from('election_votes')
            .select('id')
            .eq('voter_id', voterId)
            .inFilter('position_id', positionIds);
        if ((existing as List).isNotEmpty) {
          throw Exception('You have already cast your ballot for this election.');
        }
      }

      await _client.from('election_votes').insert(votesData);

      // Increment vote counts atomically via RPC, falling back to direct update if RPC is not deployed yet.
      for (var cId in candidateIds) {
        try {
          await _client.rpc('increment_candidate_vote_count', params: {'target_candidate_id': cId});
        } catch (_) {
          final data = await _client.from('election_candidates').select('vote_count').eq('id', cId).single();
          final currentCount = data['vote_count'] as int? ?? 0;
          await _client.from('election_candidates').update({'vote_count': currentCount + 1}).eq('id', cId);
        }
      }
    } catch (e) {
      debugPrint('Error casting batch election votes: $e');
      rethrow;
    }
  }
  
  static Future<List<ElectionVote>> fetchUserElectionVotes(String electionId, String userId) async {
    try {
      final response = await _client
          .from('election_votes')
          .select('*, election_positions!inner(election_id)')
          .eq('election_positions.election_id', electionId)
          .eq('voter_id', userId);
      return response.map((v) => ElectionVote.fromJson(v)).toList();
    } catch (e) {
      debugPrint('Error fetching user election votes: $e');
      return [];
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

  static Future<void> deleteElection(String electionId) async {
    try {
      await _client.from('elections').delete().eq('id', electionId);
    } catch (e) {
      debugPrint('Error deleting election: $e');
      rethrow;
    }
  }

  static Future<void> updateElectionWithCandidates(
    String electionId,
    Election election, 
    List<Map<String, dynamic>> positionsWithCandidatesData
  ) async {
    try {
      final data = {
        'title': election.title,
        'nomination_start': election.nominationStart?.toUtc().toIso8601String(),
        'nomination_end': election.nominationEnd?.toUtc().toIso8601String(),
        'voting_start': election.votingStart?.toUtc().toIso8601String(),
        'voting_end': election.votingEnd?.toUtc().toIso8601String(),
        'status': election.status,
        'eligibility': election.eligibility,
      };
      await _client.from('elections').update(data).eq('id', electionId);

      final List<String> activePositionIds = [];
      final List<String> activeCandidateIds = [];

      for (int i = 0; i < positionsWithCandidatesData.length; i++) {
        final posData = positionsWithCandidatesData[i];
        final String title = posData['title'] as String;
        final String? existingPosId = posData['id'] as String?;
        final List<Map<String, dynamic>> candidates = List<Map<String, dynamic>>.from(posData['candidates'] ?? []);

        String positionId;
        if (existingPosId != null && existingPosId.isNotEmpty) {
          await _client.from('election_positions').update({
            'title': title,
            'order_index': i,
          }).eq('id', existingPosId);
          positionId = existingPosId;
        } else {
          final posResponse = await _client.from('election_positions').insert({
            'election_id': electionId,
            'title': title,
            'order_index': i,
          }).select('id').single();
          positionId = posResponse['id'] as String;
        }
        activePositionIds.add(positionId);

        for (var c in candidates) {
          final String? existingCandId = c['id'] as String?;
          final rawPledges = c['pledges'];
          final pledgesList = rawPledges is List ? List<String>.from(rawPledges) : <String>[];

          if (existingCandId != null && existingCandId.isNotEmpty) {
            await _client.from('election_candidates').update({
              'manifesto': c['manifesto'] ?? '',
              'pledges': pledgesList,
              'photo_url': c['photo_url'],
              'is_approved': c['is_approved'] ?? true,
            }).eq('id', existingCandId);
            activeCandidateIds.add(existingCandId);
          } else {
            final candResponse = await _client.from('election_candidates').insert({
              'position_id': positionId,
              'candidate_id': c['candidate_id'],
              'manifesto': c['manifesto'] ?? '',
              'pledges': pledgesList,
              'photo_url': c['photo_url'],
              'is_approved': c['is_approved'] ?? true,
            }).select('id').single();
            activeCandidateIds.add(candResponse['id'] as String);
          }
        }
      }

      final allDbPositions = await _client.from('election_positions').select('id').eq('election_id', electionId);
      for (var row in allDbPositions) {
        final posId = row['id'] as String;
        if (!activePositionIds.contains(posId)) {
          await _client.from('election_positions').delete().eq('id', posId);
        } else {
          final allDbCandidates = await _client.from('election_candidates').select('id').eq('position_id', posId);
          for (var crow in allDbCandidates) {
            final candId = crow['id'] as String;
            if (!activeCandidateIds.contains(candId)) {
              await _client.from('election_candidates').delete().eq('id', candId);
            }
          }
        }
      }
    } catch (e) {
      debugPrint('Error updating election: $e');
      rethrow;
    }
  }

  // Endorsements Management
  static Future<void> endorseCandidate(String candidateId, String userId) async {
    try {
      await _client.from('election_candidate_endorsements').insert({
        'candidate_id': candidateId,
        'endorser_id': userId,
      });
    } catch (e) {
      debugPrint('Error endorsing candidate: $e');
      rethrow;
    }
  }

  static Future<void> removeEndorsement(String candidateId, String userId) async {
    try {
      await _client.from('election_candidate_endorsements')
          .delete()
          .eq('candidate_id', candidateId)
          .eq('endorser_id', userId);
    } catch (e) {
      debugPrint('Error removing endorsement: $e');
      rethrow;
    }
  }

  static Future<List<String>> fetchUserEndorsements(String userId) async {
    try {
      final response = await _client
          .from('election_candidate_endorsements')
          .select('candidate_id')
          .eq('endorser_id', userId);
      return List<String>.from(response.map((x) => x['candidate_id'] as String));
    } catch (e) {
      debugPrint('Error fetching user endorsements: $e');
      return [];
    }
  }

  static RealtimeChannel? _governanceChannel;

  static void subscribeToGovernance() {
    if (_governanceChannel != null) {
      debugPrint('Already subscribed to governance channel, skipping.');
      return;
    }

    _governanceChannel = _client
      .channel('public:governance')
      .onPostgresChanges(
        event: PostgresChangeEvent.insert,
        schema: 'public',
        table: 'polls',
        callback: (payload) {
          final data = payload.newRecord;
          if (data['created_by'] != currentProfile.value.id) {
            NotificationService.incrementUnread('polls');
            NotificationService.showNotification(
              id: 101,
              title: 'New Poll: ${data['title']}',
              body: data['description'] ?? 'A new poll has been posted in Governance.',
            );
          }
        },
      )
      .onPostgresChanges(
        event: PostgresChangeEvent.insert,
        schema: 'public',
        table: 'elections',
        callback: (payload) {
          final data = payload.newRecord;
          if (data['created_by'] != currentProfile.value.id) {
            NotificationService.incrementUnread('elections');
            NotificationService.showNotification(
              id: 102,
              title: 'New Election: ${data['title']}',
              body: 'Apply for candidacy or vote for the position of ${data['position']}.',
            );
          }
        },
      );

    _governanceChannel!.subscribe();
  }

  static Future<void> unsubscribeFromGovernance() async {
    if (_governanceChannel != null) {
      try {
        await _client.removeChannel(_governanceChannel!);
        _governanceChannel = null;
      } catch (e) {
        debugPrint('Error removing governance channel: $e');
      }
    }
  }
}
