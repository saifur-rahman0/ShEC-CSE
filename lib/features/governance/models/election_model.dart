import 'package:flutter/foundation.dart';
import 'package:ShEC_CSE/features/profile/models/profile_state.dart';

class ElectionPosition {
  final String id;
  final String electionId;
  final String title;
  final int orderIndex;
  
  // A position can contain its candidates after joining
  final List<ElectionCandidate> candidates;

  ElectionPosition({
    required this.id,
    required this.electionId,
    required this.title,
    this.orderIndex = 0,
    this.candidates = const [],
  });

  factory ElectionPosition.fromJson(Map<String, dynamic> json) {
    return ElectionPosition(
      id: json['id'] as String,
      electionId: json['election_id'] as String,
      title: json['title'] as String,
      orderIndex: json['order_index'] as int? ?? 0,
      candidates: json['candidates'] != null 
          ? (json['candidates'] as List).map((c) => ElectionCandidate.fromJson(c as Map<String, dynamic>)).toList()
          : [],
    );
  }
}

class ElectionCandidate {
  final String id;
  final String positionId;
  final String candidateId;
  final String manifesto;
  final String? photoUrl;
  final int voteCount;
  final bool isApproved;
  final DateTime declaredAt;
  final List<String> pledges;
  final int endorsementCount;
  
  // Joined fields from profiles
  final String? name;
  final String? batch;

  ElectionCandidate({
    required this.id,
    required this.positionId,
    required this.candidateId,
    this.manifesto = '',
    this.photoUrl,
    this.voteCount = 0,
    this.isApproved = false,
    required this.declaredAt,
    this.pledges = const [],
    this.endorsementCount = 0,
    this.name,
    this.batch,
  });

  factory ElectionCandidate.fromJson(Map<String, dynamic> json) {
    String? cName;
    String? cBatch;
    if (json['profiles'] != null) {
      final String fName = json['profiles']['first_name'] ?? '';
      final String lName = json['profiles']['last_name'] ?? '';
      cName = '$fName $lName'.trim();
      cBatch = json['profiles']['batch'];
    }

    final rawPledges = json['pledges'];
    List<String> parsedPledges = [];
    if (rawPledges is List) {
      parsedPledges = List<String>.from(rawPledges);
    }

    // Endorsements count can come from join aggregate count or separate map field
    int eCount = 0;
    if (json['endorsements_count'] != null) {
      eCount = json['endorsements_count'] as int;
    } else if (json['election_candidate_endorsements'] is List) {
      eCount = (json['election_candidate_endorsements'] as List).length;
    } else if (json['election_candidate_endorsements'] != null && json['election_candidate_endorsements'] is Map) {
      // In case of count aggregation e.g. election_candidate_endorsements(count)
      final countObj = json['election_candidate_endorsements'];
      if (countObj['count'] != null) {
        eCount = countObj['count'] as int;
      }
    }

    return ElectionCandidate(
      id: json['id'] as String,
      positionId: json['position_id'] as String,
      candidateId: json['candidate_id'] as String,
      manifesto: json['manifesto'] as String? ?? '',
      photoUrl: json['photo_url'] as String?,
      voteCount: json['vote_count'] as int? ?? 0,
      isApproved: json['is_approved'] as bool? ?? false,
      declaredAt: json['declared_at'] != null 
          ? DateTime.parse(json['declared_at'] as String) 
          : DateTime.now(),
      pledges: parsedPledges,
      endorsementCount: eCount,
      name: cName,
      batch: cBatch,
    );
  }
}

class Election {
  final String id;
  final String title;
  final DateTime? nominationStart;
  final DateTime? nominationEnd;
  final DateTime? votingStart;
  final DateTime? votingEnd;
  final String status; // 'upcoming', 'nominating', 'voting', 'completed'
  final String eligibility; // 'all_members'
  final String? createdBy;
  final DateTime createdAt;
  
  final List<ElectionPosition> positions;

  Election({
    required this.id,
    required this.title,
    this.nominationStart,
    this.nominationEnd,
    this.votingStart,
    this.votingEnd,
    this.status = 'upcoming',
    this.eligibility = 'all_members',
    this.createdBy,
    required this.createdAt,
    this.positions = const [],
  });

  factory Election.fromJson(Map<String, dynamic> json) {
    return Election(
      id: json['id'] as String,
      title: json['title'] as String,
      nominationStart: json['nomination_start'] != null ? DateTime.parse(json['nomination_start'] as String).toLocal() : null,
      nominationEnd: json['nomination_end'] != null ? DateTime.parse(json['nomination_end'] as String).toLocal() : null,
      votingStart: json['voting_start'] != null ? DateTime.parse(json['voting_start'] as String).toLocal() : null,
      votingEnd: json['voting_end'] != null ? DateTime.parse(json['voting_end'] as String).toLocal() : null,
      status: json['status'] as String? ?? 'upcoming',
      eligibility: json['eligibility'] as String? ?? 'all_members',
      createdBy: json['created_by'] as String?,
      createdAt: json['created_at'] != null 
          ? DateTime.parse(json['created_at'] as String).toLocal() 
          : DateTime.now(),
      positions: json['positions'] != null 
          ? (json['positions'] as List).map((p) => ElectionPosition.fromJson(p as Map<String, dynamic>)).toList()
          : [],
    );
  }
}

class ElectionVote {
  final String id;
  final String positionId;
  final String voterId;
  final String candidateId;
  final DateTime votedAt;

  ElectionVote({
    required this.id,
    required this.positionId,
    required this.voterId,
    required this.candidateId,
    required this.votedAt,
  });

  factory ElectionVote.fromJson(Map<String, dynamic> json) {
    return ElectionVote(
      id: json['id'] as String,
      positionId: json['position_id'] as String,
      voterId: json['voter_id'] as String,
      candidateId: json['candidate_id'] as String,
      votedAt: json['voted_at'] != null 
          ? DateTime.parse(json['voted_at'] as String) 
          : DateTime.now(),
    );
  }
}
