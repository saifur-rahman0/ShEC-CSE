import 'package:flutter/foundation.dart';

class PollOption {
  final String id;
  final String pollId;
  final String textValue;
  final int voteCount;

  PollOption({
    required this.id,
    required this.pollId,
    required this.textValue,
    required this.voteCount,
  });

  factory PollOption.fromJson(Map<String, dynamic> json) {
    return PollOption(
      id: json['id'] as String,
      pollId: json['poll_id'] as String,
      textValue: json['text_value'] as String,
      voteCount: json['vote_count'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'poll_id': pollId,
      'text_value': textValue,
      'vote_count': voteCount,
    };
  }
}

class Poll {
  final String id;
  final String title;
  final String? description;
  final bool isPublic;
  final DateTime? startTime;
  final DateTime? deadline;
  final String? createdBy;
  final DateTime createdAt;
  final List<PollOption> options;

  Poll({
    required this.id,
    required this.title,
    this.description,
    this.isPublic = false,
    this.startTime,
    this.deadline,
    this.createdBy,
    required this.createdAt,
    this.options = const [],
  });

  factory Poll.fromJson(Map<String, dynamic> json) {
    return Poll(
      id: json['id'] as String,
      title: json['title'] as String,
      description: json['description'] as String?,
      isPublic: json['is_public'] as bool? ?? false,
      startTime: json['start_time'] != null ? DateTime.parse(json['start_time'] as String).toLocal() : null,
      deadline: json['deadline'] != null ? DateTime.parse(json['deadline'] as String).toLocal() : null,
      createdBy: json['created_by'] as String?,
      createdAt: json['created_at'] != null 
          ? DateTime.parse(json['created_at'] as String).toLocal() 
          : DateTime.now(),
      options: json['options'] != null 
          ? (json['options'] as List).map((o) => PollOption.fromJson(o as Map<String, dynamic>)).toList()
          : [],
    );
  }
  
  bool get isActive {
    final now = DateTime.now();
    if (startTime != null && startTime!.isAfter(now)) return false;
    if (deadline != null && deadline!.isBefore(now)) return false;
    return true;
  }
  
  bool get isUpcoming {
    if (startTime == null) return false;
    return startTime!.isAfter(DateTime.now());
  }
}

class PollVote {
  final String id;
  final String pollId;
  final String optionId;
  final String userId;
  final DateTime createdAt;
  
  PollVote({
    required this.id,
    required this.pollId,
    required this.optionId,
    required this.userId,
    required this.createdAt,
  });
  
  factory PollVote.fromJson(Map<String, dynamic> json) {
    return PollVote(
      id: json['id'] as String,
      pollId: json['poll_id'] as String,
      optionId: json['option_id'] as String,
      userId: json['user_id'] as String,
      createdAt: json['created_at'] != null 
          ? DateTime.parse(json['created_at'] as String) 
          : DateTime.now(),
    );
  }
}
