import 'package:flutter/material.dart';
import 'package:ShEC_CSE/backend/services/activity_service.dart';
import 'package:ShEC_CSE/backend/services/alumni_service.dart';
import 'package:ShEC_CSE/backend/services/auth_service.dart';
import 'package:ShEC_CSE/backend/services/contest_service.dart';
import 'package:ShEC_CSE/backend/services/gallery_service.dart';
import 'package:ShEC_CSE/backend/services/job_service.dart';
import 'package:ShEC_CSE/backend/services/notice_service.dart';
import 'package:ShEC_CSE/core/utils/snackbar_utils.dart';
import 'package:ShEC_CSE/core/widgets/empty_state_widget.dart';
import 'package:ShEC_CSE/features/dashboard/presentation/widgets/ambient_background.dart';
import 'package:ShEC_CSE/features/permissions/services/permissions_service.dart';
import 'package:ShEC_CSE/features/profile/models/profile_state.dart';

class _PendingModerationItem {
  final String category; // Members, Notices, Jobs, Contests, Gallery, Alumni
  final String module;
  final String id;
  final String title;
  final String subtitle;
  final String submittedBy;
  final IconData icon;
  final Color color;
  final Future<void> Function() onApprove;
  final Future<void> Function() onReject;

  _PendingModerationItem({
    required this.category,
    required this.module,
    required this.id,
    required this.title,
    required this.subtitle,
    required this.submittedBy,
    required this.icon,
    required this.color,
    required this.onApprove,
    required this.onReject,
  });
}

class ModerationHubScreen extends StatefulWidget {
  const ModerationHubScreen({super.key});

  @override
  State<ModerationHubScreen> createState() => _ModerationHubScreenState();
}

class _ModerationHubScreenState extends State<ModerationHubScreen> {
  static const List<String> _categories = [
    'All',
    'Members',
    'Notices',
    'Jobs',
    'Contests',
    'Gallery',
    'Alumni',
  ];

  bool _isLoading = true;
  bool _isProcessingBatch = false;
  String _selectedCategory = 'All';
  List<_PendingModerationItem> _pendingItems = [];

  @override
  void initState() {
    super.initState();
    _loadPendingItems();
  }

  Future<void> _loadPendingItems() async {
    if (mounted) setState(() => _isLoading = true);

    final profile = currentProfile.value;
    final perms = PermissionsService.currentPermissions.value;
    final isTopAdmin = profile.role == UserRole.superUser ||
        profile.designation == 'President' ||
        profile.designation == 'Vice President';

    final canMembers = isTopAdmin || (perms?.canApproveMembers ?? false);
    final canNotices = isTopAdmin || (perms?.canManageNotices ?? false);
    final canJobs = isTopAdmin || (perms?.canManageJobs ?? false);
    final canContests = isTopAdmin || (perms?.canManageContests ?? false);
    final canGallery = isTopAdmin || (perms?.canManageGallery ?? false);
    final canAlumni = isTopAdmin || (perms?.canManageAlumni ?? false);

    final List<_PendingModerationItem> items = [];

    try {
      await Future.wait([
        if (canNotices) NoticeService.fetchNotices(forceRefresh: true),
        if (canJobs) JobService.fetchJobs(forceRefresh: true),
        if (canContests) ContestService.fetchContestsAndCourses(forceRefresh: true),
        if (canGallery) GalleryService.fetchGalleryItems(forceRefresh: true),
        if (canAlumni) AlumniService.fetchAlumni(forceRefresh: true),
      ]);

      if (canMembers) {
        final members = await AuthService.fetchAllMembers();
        for (final m in members.where((u) => !u.isApproved)) {
          items.add(_PendingModerationItem(
            category: 'Members',
            module: 'members',
            id: m.id,
            title: m.name,
            subtitle: 'Batch ${m.batch} • ${m.universityId.isNotEmpty ? m.universityId : m.email}',
            submittedBy: 'New Registration',
            icon: Icons.person_add_alt_1_rounded,
            color: Colors.teal,
            onApprove: () => AuthService.approveUser(m.id),
            onReject: () => AuthService.deleteUser(m.id),
          ));
        }
      }

      if (canNotices) {
        for (final n in NoticeService.clubNotices.where((x) => !x.isApproved)) {
          items.add(_PendingModerationItem(
            category: 'Notices',
            module: 'notices',
            id: n.id,
            title: n.title,
            subtitle: 'Club Notice • ${n.date}',
            submittedBy: n.createdByName,
            icon: Icons.campaign_rounded,
            color: Colors.blue,
            onApprove: () => NoticeService.approveNotice(n.id),
            onReject: () => NoticeService.deleteNoticeFromDB(n, 'club'),
          ));
        }
        for (final n in NoticeService.deptNotices.where((x) => !x.isApproved)) {
          items.add(_PendingModerationItem(
            category: 'Notices',
            module: 'notices',
            id: n.id,
            title: n.title,
            subtitle: 'Department Notice • ${n.date}',
            submittedBy: n.createdByName,
            icon: Icons.campaign_rounded,
            color: Colors.indigo,
            onApprove: () => NoticeService.approveNotice(n.id),
            onReject: () => NoticeService.deleteNoticeFromDB(n, 'department'),
          ));
        }
      }

      if (canJobs) {
        for (final j in JobService.jobItems.where((x) => !x.isApproved)) {
          items.add(_PendingModerationItem(
            category: 'Jobs',
            module: 'jobs',
            id: j.id,
            title: '${j.role} at ${j.company}',
            subtitle: '${j.isReferral ? 'Alumni Referral • ' : ''}${j.jobType} • Deadline ${j.deadline}',
            submittedBy: j.referredBy.isNotEmpty ? j.referredBy : j.createdByName,
            icon: Icons.work_rounded,
            color: Colors.amber.shade800,
            onApprove: () => JobService.approveJob(j.id),
            onReject: () => JobService.deleteJobFromDB(j.id),
          ));
        }
      }

      if (canContests) {
        for (final c in ContestService.contestItems.where((x) => !x.isApproved)) {
          items.add(_PendingModerationItem(
            category: 'Contests',
            module: 'contests',
            id: c.id,
            title: c.title,
            subtitle: '${c.platform} • ${c.date}',
            submittedBy: c.createdByName,
            icon: Icons.emoji_events_rounded,
            color: Colors.orange,
            onApprove: () => ContestService.approveContest(c.id),
            onReject: () => ContestService.deleteContestFromDB(c),
          ));
        }
      }

      if (canGallery) {
        for (final g in GalleryService.galleryItems.where((x) => !x.isApproved)) {
          items.add(_PendingModerationItem(
            category: 'Gallery',
            module: 'gallery',
            id: g.id,
            title: g.title,
            subtitle: g.description.isNotEmpty ? g.description : 'Gallery event upload',
            submittedBy: g.createdByName,
            icon: Icons.photo_library_rounded,
            color: Colors.purple,
            onApprove: () => GalleryService.approveGalleryItem(g.id),
            onReject: () => GalleryService.deleteGalleryItemFromDB(g),
          ));
        }
      }

      if (canAlumni) {
        for (final a in AlumniService.alumniItems.where((x) => !x.isApproved)) {
          items.add(_PendingModerationItem(
            category: 'Alumni',
            module: 'alumni',
            id: a.id,
            title: a.name,
            subtitle: '${a.currentPosition}${a.company.isNotEmpty ? ' at ${a.company}' : ''}',
            submittedBy: a.createdByName,
            icon: Icons.school_rounded,
            color: Colors.green,
            onApprove: () => AlumniService.approveAlumni(a.id),
            onReject: () => AlumniService.deleteAlumni(a),
          ));
        }
      }
    } catch (e) {
      if (mounted) {
        SnackBarUtils.showError(context, 'Failed to load pending items: $e');
      }
    }

    if (mounted) {
      setState(() {
        _pendingItems = items;
        _isLoading = false;
      });
    }
  }

  Future<void> _handleApprove(_PendingModerationItem item) async {
    try {
      await item.onApprove();
      await ActivityService.log(
        action: 'approved',
        module: item.module,
        entityTitle: item.title,
        entityId: item.id,
      );
      if (mounted) {
        setState(() => _pendingItems.removeWhere((x) => x.id == item.id && x.category == item.category));
        SnackBarUtils.showSuccess(context, 'Approved: ${item.title}');
      }
    } catch (e) {
      if (mounted) SnackBarUtils.showError(context, e.toString());
    }
  }

  Future<void> _handleReject(_PendingModerationItem item) async {
    final reasonCtrl = TextEditingController();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reject & Remove'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Reject "${item.title}" from ${item.category}?'),
            const SizedBox(height: 12),
            TextField(
              controller: reasonCtrl,
              decoration: const InputDecoration(
                labelText: 'Rejection reason (logged for audit)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reject'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await item.onReject();
      final reason = reasonCtrl.text.trim();
      await ActivityService.log(
        action: 'deleted',
        module: item.module,
        entityTitle: item.title,
        entityId: item.id,
        metadata: {
          'moderation_action': 'rejected',
          if (reason.isNotEmpty) 'reason': reason,
        },
      );
      if (mounted) {
        setState(() => _pendingItems.removeWhere((x) => x.id == item.id && x.category == item.category));
        SnackBarUtils.showInfo(context, 'Rejected: ${item.title}');
      }
    } catch (e) {
      if (mounted) SnackBarUtils.showError(context, e.toString());
    }
  }

  Future<void> _approveAllVisible(List<_PendingModerationItem> visible) async {
    if (visible.isEmpty || _isProcessingBatch) return;
    setState(() => _isProcessingBatch = true);
    int approved = 0;

    for (final item in List<_PendingModerationItem>.from(visible)) {
      try {
        await item.onApprove();
        await ActivityService.log(
          action: 'approved',
          module: item.module,
          entityTitle: item.title,
          entityId: item.id,
          metadata: {'batch_approve': true},
        );
        approved++;
      } catch (e) {
        debugPrint('Batch approve error for ${item.title}: $e');
      }
    }

    await _loadPendingItems();
    if (mounted) {
      setState(() => _isProcessingBatch = false);
      SnackBarUtils.showSuccess(context, 'Approved $approved pending item${approved == 1 ? '' : 's'}!');
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final filtered = _selectedCategory == 'All'
        ? _pendingItems
        : _pendingItems.where((x) => x.category == _selectedCategory).toList();

    return AmbientTimeBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          elevation: 0,
          title: Text('Moderation Hub (${_pendingItems.length})'),
          actions: [
            if (filtered.isNotEmpty)
              TextButton.icon(
                onPressed: _isProcessingBatch ? null : () => _approveAllVisible(filtered),
                icon: _isProcessingBatch
                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.done_all_rounded, size: 18),
                label: const Text('Approve All'),
              ),
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              tooltip: 'Refresh',
              onPressed: _isLoading ? null : _loadPendingItems,
            ),
          ],
        ),
        body: Column(
          children: [
            SizedBox(
              height: 48,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                itemCount: _categories.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, idx) {
                  final cat = _categories[idx];
                  final count = cat == 'All'
                      ? _pendingItems.length
                      : _pendingItems.where((x) => x.category == cat).length;
                  return ChoiceChip(
                    label: Text('$cat ($count)'),
                    selected: _selectedCategory == cat,
                    onSelected: (_) => setState(() => _selectedCategory = cat),
                  );
                },
              ),
            ),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : filtered.isEmpty
                      ? RefreshIndicator(
                          onRefresh: _loadPendingItems,
                          child: ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: const [
                              SizedBox(height: 80),
                              EmptyStateWidget(
                                message: 'All Caught Up!',
                                subMessage: 'No pending approvals waiting in this queue.',
                                icon: Icons.verified_rounded,
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: _loadPendingItems,
                          child: ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: filtered.length,
                            itemBuilder: (context, index) {
                              final item = filtered[index];
                              return Card(
                                elevation: 0,
                                margin: const EdgeInsets.only(bottom: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  side: BorderSide(color: colors.outline.withValues(alpha: 0.14)),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          CircleAvatar(
                                            backgroundColor: item.color.withValues(alpha: 0.12),
                                            child: Icon(item.icon, color: item.color, size: 20),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  item.title,
                                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  item.subtitle,
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: colors.onSurface.withValues(alpha: 0.65),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: item.color.withValues(alpha: 0.1),
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              item.category.toUpperCase(),
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                                color: item.color,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (item.submittedBy.isNotEmpty) ...[
                                        const SizedBox(height: 8),
                                        Text(
                                          'Submitted by: ${item.submittedBy}',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: colors.onSurface.withValues(alpha: 0.55),
                                          ),
                                        ),
                                      ],
                                      const Divider(height: 20),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.end,
                                        children: [
                                          OutlinedButton.icon(
                                            onPressed: () => _handleReject(item),
                                            icon: const Icon(Icons.close_rounded, size: 16, color: Colors.red),
                                            label: const Text('Reject', style: TextStyle(color: Colors.red)),
                                          ),
                                          const SizedBox(width: 10),
                                          ElevatedButton.icon(
                                            onPressed: () => _handleApprove(item),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: Colors.green,
                                              foregroundColor: Colors.white,
                                            ),
                                            icon: const Icon(Icons.check_rounded, size: 16),
                                            label: const Text('Approve'),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
