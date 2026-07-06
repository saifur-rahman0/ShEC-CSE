class CommitteePermission {
  final String userId;
  final bool canManageNotices;
  final bool canManageJobs;
  final bool canManageContests;
  final bool canManageResources;
  final bool canManageAccounting;
  final bool canApproveMembers;
  final bool canManageGallery;
  final bool canManageAlumni;
  final bool canManageGovernance;
  final bool canManageDepartment;
  final bool canManageResults;
  final bool canManageAbout;
  final bool canManageClub;

  CommitteePermission({
    required this.userId,
    this.canManageNotices = false,
    this.canManageJobs = false,
    this.canManageContests = false,
    this.canManageResources = false,
    this.canManageAccounting = false,
    this.canApproveMembers = false,
    this.canManageGallery = false,
    this.canManageAlumni = false,
    this.canManageGovernance = false,
    this.canManageDepartment = false,
    this.canManageResults = false,
    this.canManageAbout = false,
    this.canManageClub = false,
  });

  CommitteePermission copyWith({
    String? userId,
    bool? canManageNotices,
    bool? canManageJobs,
    bool? canManageContests,
    bool? canManageResources,
    bool? canManageAccounting,
    bool? canApproveMembers,
    bool? canManageGallery,
    bool? canManageAlumni,
    bool? canManageGovernance,
    bool? canManageDepartment,
    bool? canManageResults,
    bool? canManageAbout,
    bool? canManageClub,
  }) {
    return CommitteePermission(
      userId: userId ?? this.userId,
      canManageNotices: canManageNotices ?? this.canManageNotices,
      canManageJobs: canManageJobs ?? this.canManageJobs,
      canManageContests: canManageContests ?? this.canManageContests,
      canManageResources: canManageResources ?? this.canManageResources,
      canManageAccounting: canManageAccounting ?? this.canManageAccounting,
      canApproveMembers: canApproveMembers ?? this.canApproveMembers,
      canManageGallery: canManageGallery ?? this.canManageGallery,
      canManageAlumni: canManageAlumni ?? this.canManageAlumni,
      canManageGovernance: canManageGovernance ?? this.canManageGovernance,
      canManageDepartment: canManageDepartment ?? this.canManageDepartment,
      canManageResults: canManageResults ?? this.canManageResults,
      canManageAbout: canManageAbout ?? this.canManageAbout,
      canManageClub: canManageClub ?? this.canManageClub,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'user_id': userId,
      'can_manage_notices': canManageNotices,
      'can_manage_jobs': canManageJobs,
      'can_manage_contests': canManageContests,
      'can_manage_resources': canManageResources,
      'can_manage_accounting': canManageAccounting,
      'can_approve_members': canApproveMembers,
      'can_manage_gallery': canManageGallery,
      'can_manage_alumni': canManageAlumni,
      'can_manage_governance': canManageGovernance,
      'can_manage_department': canManageDepartment,
      'can_manage_results': canManageResults,
      'can_manage_about': canManageAbout,
      'can_manage_club': canManageClub,
    };
  }

  factory CommitteePermission.fromMap(Map<String, dynamic> map) {
    return CommitteePermission(
      userId: map['user_id'] ?? '',
      canManageNotices: map['can_manage_notices'] ?? false,
      canManageJobs: map['can_manage_jobs'] ?? false,
      canManageContests: map['can_manage_contests'] ?? false,
      canManageResources: map['can_manage_resources'] ?? false,
      canManageAccounting: map['can_manage_accounting'] ?? false,
      canApproveMembers: map['can_approve_members'] ?? false,
      canManageGallery: map['can_manage_gallery'] ?? false,
      canManageAlumni: map['can_manage_alumni'] ?? false,
      canManageGovernance: map['can_manage_governance'] ?? false,
      canManageDepartment: map['can_manage_department'] ?? false,
      canManageResults: map['can_manage_results'] ?? false,
      canManageAbout: map['can_manage_about'] ?? false,
      canManageClub: map['can_manage_club'] ?? false,
    );
  }

  factory CommitteePermission.treasurer(String userId) {
    return CommitteePermission(
      userId: userId,
      canManageAccounting: true,
    );
  }

  factory CommitteePermission.prOfficer(String userId) {
    return CommitteePermission(
      userId: userId,
      canManageNotices: true,
      canManageJobs: true,
    );
  }

  factory CommitteePermission.academicOfficer(String userId) {
    return CommitteePermission(
      userId: userId,
      canManageResources: true,
      canManageContests: true,
    );
  }

  factory CommitteePermission.hrManager(String userId) {
    return CommitteePermission(
      userId: userId,
      canApproveMembers: true,
    );
  }

  factory CommitteePermission.fullAdmin(String userId) {
    return CommitteePermission(
      userId: userId,
      canManageNotices: true,
      canManageJobs: true,
      canManageContests: true,
      canManageResources: true,
      canManageAccounting: true,
      canApproveMembers: true,
      canManageGallery: true,
      canManageAlumni: true,
      canManageGovernance: true,
      canManageDepartment: true,
      canManageResults: true,
      canManageAbout: true,
      canManageClub: true,
    );
  }

  factory CommitteePermission.viewOnly(String userId) {
    return CommitteePermission(
      userId: userId,
    );
  }
}
