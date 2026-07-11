class ActivityLog {
  final String id;
  final String userId;
  final String userName;
  final String userDesignation;
  final String action; // 'created', 'updated', 'deleted', 'approved', 'pinned', 'unpinned', 'hidden', 'published', 'role_changed'
  final String module; // 'notices', 'gallery', 'jobs', 'resources', 'members', 'elections', 'polls'
  final String entityTitle;
  final String? entityId;
  final Map<String, dynamic>? metadata;
  final DateTime createdAt;

  const ActivityLog({
    required this.id,
    required this.userId,
    required this.userName,
    required this.userDesignation,
    required this.action,
    required this.module,
    required this.entityTitle,
    this.entityId,
    this.metadata,
    required this.createdAt,
  });

  factory ActivityLog.fromJson(Map<String, dynamic> json) {
    return ActivityLog(
      id: json['id'] as String? ?? '',
      userId: json['user_id'] as String? ?? '',
      userName: json['user_name'] as String? ?? 'Unknown',
      userDesignation: json['user_designation'] as String? ?? '',
      action: json['action'] as String? ?? '',
      module: json['module'] as String? ?? '',
      entityTitle: json['entity_title'] as String? ?? '',
      entityId: json['entity_id'] as String?,
      metadata: json['metadata'] != null
          ? Map<String, dynamic>.from(json['metadata'] as Map)
          : null,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String).toLocal()
          : DateTime.now(),
    );
  }
}
