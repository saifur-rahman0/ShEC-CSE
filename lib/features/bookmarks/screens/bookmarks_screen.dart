import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:ShEC_CSE/backend/services/bookmark_service.dart';
import 'package:ShEC_CSE/backend/services/notice_service.dart';
import 'package:ShEC_CSE/backend/services/job_service.dart';
import 'package:ShEC_CSE/features/resources/models/resource_state.dart';
import 'package:ShEC_CSE/features/resources/presentation/bloc/resource_bloc.dart';
import 'package:ShEC_CSE/features/resources/presentation/bloc/resource_state.dart' as res_state;
import 'package:ShEC_CSE/features/notices/widgets/notice_card.dart';
import 'package:ShEC_CSE/features/jobs/screens/jobs_screen.dart'; // Just to get _buildJobCard if possible, wait, _buildJobCard is private.
// We might need to extract _buildJobCard or just build a simplified version.
// Actually, let's just make a simple list for jobs and resources, and use NoticeCard for notices.

class BookmarksScreen extends StatefulWidget {
  const BookmarksScreen({super.key});

  @override
  State<BookmarksScreen> createState() => _BookmarksScreenState();
}

class _BookmarksScreenState extends State<BookmarksScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Bookmarks'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: colors.primary,
          unselectedLabelColor: colors.onSurface.withValues(alpha: 0.6),
          indicatorColor: colors.primary,
          tabs: const [
            Tab(icon: Icon(Icons.notifications), text: 'Notices'),
            Tab(icon: Icon(Icons.work), text: 'Jobs'),
            Tab(icon: Icon(Icons.folder), text: 'Resources'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildNoticesTab(colors),
          _buildJobsTab(colors),
          _buildResourcesTab(colors),
        ],
      ),
    );
  }

  Widget _buildNoticesTab(ColorScheme colors) {
    return ValueListenableBuilder<Set<String>>(
      valueListenable: BookmarkService.bookmarkedNoticeIds,
      builder: (context, bookmarkedIds, _) {
        final notices = [...NoticeService.clubNotices, ...NoticeService.deptNotices]
            .where((n) => bookmarkedIds.contains(n.id))
            .toList();
        if (notices.isEmpty) {
          return const Center(child: Text('No bookmarked notices.'));
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: notices.length,
          itemBuilder: (context, index) => NoticeCard(notice: notices[index]),
        );
      },
    );
  }

  Widget _buildJobsTab(ColorScheme colors) {
    return ValueListenableBuilder<Set<String>>(
      valueListenable: BookmarkService.bookmarkedJobIds,
      builder: (context, bookmarkedIds, _) {
        final jobs = JobService.jobItems.where((j) => bookmarkedIds.contains(j.id)).toList();
        if (jobs.isEmpty) {
          return const Center(child: Text('No bookmarked jobs.'));
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: jobs.length,
          itemBuilder: (context, index) {
            final job = jobs[index];
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                leading: const Icon(Icons.work, color: Colors.blue),
                title: Text(job.role, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('${job.company} • ${job.deadline}'),
                trailing: IconButton(
                  icon: const Icon(Icons.bookmark, color: Colors.blue),
                  onPressed: () => BookmarkService.toggleJobBookmark(job.id, true),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildResourcesTab(ColorScheme colors) {
    return BlocBuilder<ResourceBloc, res_state.ResourceState>(
      builder: (context, state) {
        List<ResourceItem> resources = [];
        if (state is res_state.ResourceLoaded) {
          resources = state.items;
        }

        return ValueListenableBuilder<Set<String>>(
          valueListenable: BookmarkService.bookmarkedResourceIds,
          builder: (context, bookmarkedIds, _) {
            final bookmarkedRes = resources.where((r) => bookmarkedIds.contains(r.id)).toList();
            if (bookmarkedRes.isEmpty) {
              return const Center(child: Text('No bookmarked resources.'));
            }
            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: bookmarkedRes.length,
              itemBuilder: (context, index) {
                final res = bookmarkedRes[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    leading: const Icon(Icons.insert_drive_file, color: Colors.redAccent),
                    title: Text(res.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text('${res.semester} • ${res.session}'),
                    trailing: IconButton(
                      icon: const Icon(Icons.favorite, color: Colors.red),
                      onPressed: () => BookmarkService.toggleResourceBookmark(res.id, true),
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}
