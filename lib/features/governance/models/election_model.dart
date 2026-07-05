import 'package:flutter/foundation.dart';
import 'package:ShEC_CSE/features/profile/models/profile_state.dart';

class ElectionCandidate {
  final String id;
  final String electionId;
  final String candidateId;
  final String manifesto;
  final String? photoUrl;
  final int voteCount;
  final bool isApproved;
  final DateTime declaredAt;
  
  // Joined fields from profiles
  final String? name;
  final String? batch;

  ElectionCandidate({
    required this.id,
    required this.electionId,
    required this.candidateId,
    this.manifesto = '',
    this.photoUrl,
    this.voteCount = 0,
    this.isApproved = false,
    required this.declaredAt,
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

    return ElectionCandidate(
      id: json['id'] as String,
      electionId: json['election_id'] as String,
      candidateId: json['candidate_id'] as String,
      manifesto: json['manifesto'] as String? ?? '',
      photoUrl: json['photo_url'] as String?,
      voteCount: json['vote_count'] as int? ?? 0,
      isApproved: json['is_approved'] as bool? ?? false,
      declaredAt: json['declared_at'] != null 
          ? DateTime.parse(json['declared_at'] as String) 
          : DateTime.now(),
      name: cName,
      batch: cBatch,
    );
  }
}

class Election {
  final String id;
  final String title;
  final String position;
  final DateTime? nominationStart;
  final DateTime? nominationEnd;
  final DateTime? votingStart;
  final DateTime? votingEnd;
  final String status; // 'upcoming', 'nominating', 'voting', 'completed'
  final String eligibility; // 'all_members'
  final String? createdBy;
  final DateTime createdAt;
  
  final List<ElectionCandidate> candidates;

  Election({
    required this.id,
    required this.title,
    required this.position,
    this.nominationStart,
    this.nominationEnd,
    this.votingStart,
    this.votingEnd,
    this.status = 'upcoming',
    this.eligibility = 'all_members',
    this.createdBy,
    required this.createdAt,
    this.candidates = const [],
  });

  factory Election.fromJson(Map<String, dynamic> json) {
    return Election(
      id: json['id'] as String,
      title: json['title'] as String,
      position: json['position'] as String,
      nominationStart: json['nomination_start'] != null ? DateTime.parse(json['nomination_start'] as String) : null,
      nominationEnd: json['nomination_end'] != null ? DateTime.parse(json['nomination_end'] as String) : null,
      votingStart: json['voting_start'] != null ? DateTime.parse(json['voting_start'] as String) : null,
      votingEnd: json['voting_end'] != null ? DateTime.parse(json['voting_end'] as String) : null,
      status: json['status'] as String? ?? 'upcoming',
      eligibility: json['eligibility'] as String? ?? 'all_members',
      createdBy: json['created_by'] as String?,
      createdAt: json['created_at'] != null 
          ? DateTime.parse(json['created_at'] as String) 
          : DateTime.now(),
      candidates: json['candidates'] != null 
          ? (json['candidates'] as List).map((c) => ElectionCandidate.fromJson(c as Map<String, dynamic>)).toList()
          : [],
    );
  }
}

class ElectionVote {
  final String id;
  final String electionId;
  final String voterId;
  final String candidateId;
  final DateTime votedAt;

  ElectionVote({
    required this.id,
    required this.electionId,
    required this.voterId,
    required this.candidateId,
    required this.votedAt,
  });

  factory ElectionVote.fromJson(Map<String, dynamic> json) {
    return ElectionVote(
      id: json['id'] as String,
      electionId: json['election_id'] as String,
      voterId: json['voter_id'] as String,
      candidateId: json['candidate_id'] as String,
      votedAt: json['voted_at'] != null 
          ? DateTime.parse(json['voted_at'] as String) 
          : DateTime.now(),
    );
  }
}
