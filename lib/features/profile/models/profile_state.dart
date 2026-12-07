import 'package:flutter/material.dart';

enum UserRole {
  student,
  committeeMember,
  superUser,
}

class ProfileData {
  final String id;
  final String firstName;
  final String lastName;
  final String name;
  final String email;
  final String universityId;
  final String classRoll;
  final String duRegNo;
  final String session;
  final String batch;
  final String phone;
  final String? imagePath;
  final UserRole role;
  final String designation;
  final bool isApproved;
  final bool isAlumni;
  final int streakCount;
  final DateTime? streakUpdated;
  final String codeforcesHandle;
  final String vjudgeHandle;

  ProfileData({
    this.id = '',
    this.firstName = '',
    this.lastName = '',
    required this.name,
    required this.email,
    this.universityId = '',
    this.classRoll = '',
    required this.duRegNo,
    required this.session,
    this.batch = '',
    this.phone = '',
    this.imagePath,
    this.role = UserRole.student,
    this.designation = 'Student',
    this.isApproved = false,
    this.isAlumni = false,
    this.streakCount = 0,
    this.streakUpdated,
    this.codeforcesHandle = '',
    this.vjudgeHandle = '',
  });

  // Combined Identifier replacing the old class_id
  String get studentFullId => universityId.isNotEmpty && classRoll.isNotEmpty 
    ? '$universityId | $classRoll' 
    : (universityId.isNotEmpty ? universityId : classRoll);

  ProfileData copyWith({
    String? id,
    String? firstName,
    String? lastName,
    String? name,
    String? email,
    String? universityId,
    String? classRoll,
    String? duRegNo,
    String? session,
    String? batch,
    String? phone,
    String? imagePath,
    UserRole? role,
    String? designation,
    bool? isApproved,
    bool? isAlumni,
    int? streakCount,
    DateTime? streakUpdated,
    String? codeforcesHandle,
    String? vjudgeHandle,
  }) {
    return ProfileData(
      id: id ?? this.id,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      name: name ?? this.name,
      email: email ?? this.email,
      universityId: universityId ?? this.universityId,
      classRoll: classRoll ?? this.classRoll,
      duRegNo: duRegNo ?? this.duRegNo,
      session: session ?? this.session,
      batch: batch ?? this.batch,
      phone: phone ?? this.phone,
      imagePath: imagePath ?? this.imagePath,
      role: role ?? this.role,
      designation: designation ?? this.designation,
      isApproved: isApproved ?? this.isApproved,
      isAlumni: isAlumni ?? this.isAlumni,
      streakCount: streakCount ?? this.streakCount,
      streakUpdated: streakUpdated ?? this.streakUpdated,
      codeforcesHandle: codeforcesHandle ?? this.codeforcesHandle,
      vjudgeHandle: vjudgeHandle ?? this.vjudgeHandle,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'first_name': firstName,
      'last_name': lastName,
      'name': name,
      'email': email,
      'university_id': universityId,
      'class_roll': classRoll,
      'du_reg': duRegNo,
      'session': session,
      'batch': batch,
      'phone': phone,
      'profile_pic': imagePath,
      'role': role == UserRole.superUser ? 'superuser' : (role == UserRole.committeeMember ? 'committee' : 'member'),
      'designation': designation,
      'is_approved': isApproved,
      'is_alumni': isAlumni,
      'streak_count': streakCount,
      'streak_updated': streakUpdated?.toIso8601String(),
      'codeforces_handle': codeforcesHandle,
      'vjudge_handle': vjudgeHandle,
    };
  }

  factory ProfileData.fromJson(Map<String, dynamic> json) {
    UserRole parsedRole;
    switch (json['role']) {
      case 'superuser': parsedRole = UserRole.superUser; break;
      case 'committee': parsedRole = UserRole.committeeMember; break;
      default: parsedRole = UserRole.student; break;
    }

    return ProfileData(
      id: json['id'] ?? '',
      firstName: json['first_name'] ?? '',
      lastName: json['last_name'] ?? '',
      name: json['name'] ?? '',
      email: json['email'] ?? '',
      universityId: json['university_id'] ?? '',
      classRoll: json['class_roll'] ?? '',
      duRegNo: json['du_reg'] ?? '',
      session: json['session'] ?? '',
      batch: json['batch'] ?? '',
      phone: json['phone'] ?? '',
      imagePath: json['profile_pic'],
      role: parsedRole,
      designation: json['designation'] ?? 'Student',
      isApproved: json['is_approved'] ?? false,
      isAlumni: json['is_alumni'] ?? false,
      streakCount: json['streak_count'] as int? ?? 0,
      streakUpdated: json['streak_updated'] != null 
          ? DateTime.tryParse(json['streak_updated'] as String) 
          : null,
      codeforcesHandle: json['codeforces_handle'] ?? '',
      vjudgeHandle: json['vjudge_handle'] ?? '',
    );
  }
}

final ValueNotifier<ProfileData> currentProfile = ValueNotifier(
  ProfileData(
    id: '',
    name: 'Guest',
    email: '',
    universityId: '',
    classRoll: '',
    duRegNo: '',
    session: '',
    batch: '',
    phone: '',
    role: UserRole.student,
    designation: 'Student',
    isApproved: false,
    isAlumni: false,
    streakCount: 0,
  ),
);