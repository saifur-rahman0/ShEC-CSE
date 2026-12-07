import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:ShEC_CSE/backend/services/alumni_service.dart';
import 'package:ShEC_CSE/backend/services/contest_service.dart';
import 'package:ShEC_CSE/backend/services/job_service.dart';
import 'package:ShEC_CSE/backend/services/notice_service.dart';
import 'package:ShEC_CSE/backend/services/resource_service.dart';
import 'package:ShEC_CSE/core/widgets/empty_state_widget.dart';
import 'package:ShEC_CSE/features/alumni/models/alumni_state.dart';
import 'package:ShEC_CSE/features/alumni/screens/alumni_detail_screen.dart';
import 'package:ShEC_CSE/features/cgpa_calculator/screens/cgpa_calculator_screen.dart';
import 'package:ShEC_CSE/features/club/screens/club_screen.dart';
import 'package:ShEC_CSE/features/contests/models/contest_state.dart';
import 'package:ShEC_CSE/features/contests/screens/contests_screen.dart';
import 'package:ShEC_CSE/features/department/presentation/screens/department_screen.dart';
import 'package:ShEC_CSE/features/gallery/presentation/bloc/gallery_bloc.dart';
import 'package:ShEC_CSE/features/gallery/presentation/bloc/gallery_state.dart';
import 'package:ShEC_CSE/features/gallery/screens/gallery_detail_screen.dart';
import 'package:ShEC_CSE/features/gallery/screens/gallery_screen.dart';
import 'package:ShEC_CSE/features/governance/screens/governance_screen.dart';
import 'package:ShEC_CSE/features/jobs/screens/job_detail_screen.dart';
import 'package:ShEC_CSE/features/jobs/screens/jobs_screen.dart';
import 'package:ShEC_CSE/features/notices/models/notice_state.dart';
import 'package:ShEC_CSE/features/notices/screens/notice_detail_screen.dart';
import 'package:ShEC_CSE/features/profile/models/profile_state.dart';
import 'package:ShEC_CSE/features/profile/presentation/screens/profile_screen.dart';
import 'package:ShEC_CSE/features/resources/models/resource_state.dart';
import 'package:ShEC_CSE/features/resources/screens/resources_screen.dart';
import '../../gallery/models/gallery_state.dart';
import '../../jobs/models/job_state.dart';

class AppFeature {
  final String title;
  final String description;
  final IconData icon;
  final Widget screen;
  final List<UserRole>? allowedRoles;

  AppFeature({
    required this.title,
    required this.description,
    required this.icon,
    required this.screen,
    this.allowedRoles,
  });
}

class GlobalSearchScreen extends StatefulWidget {
  const GlobalSearchScreen({super.key});

  @override
  State<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends State<GlobalSearchScreen> {
  static const String _historyKey = 'global_search_history';
  static const List<String> _categories = [
    'All',
    'Features',
    'Notices',
    'Jobs',
    'Resources',
    'Gallery',
    'Alumni',
    'Contests',
  ];

  final TextEditingController _searchController = TextEditingController();

  String _selectedCategory = 'All';
  List<String> _recentQueries = [];
  List<NoticeItem> _noticeResults = [];
  List<JobItem> _jobResults = [];
  List<ResourceItem> _resourceResults = [];
  List<GalleryItem> _galleryResults = [];
  List<AlumniItem> _alumniResults = [];
  List<ContestItem> _contestResults = [];
  List<AppFeature> _featureResults = [];

  late List<AppFeature> _allFeatures;

  @override
  void initState() {
    super.initState();
    _allFeatures = [
      AppFeature(title: 'Governance', description: 'Elections and Polls', icon: Icons.how_to_vote, screen: const GovernanceScreen()),
      AppFeature(title: 'Job Board', description: 'Career opportunities', icon: Icons.work, screen: const JobsScreen()),
      AppFeature(title: 'Resources', description: 'Study materials and past questions', icon: Icons.menu_book, screen: const YearsScreen()),
      AppFeature(title: 'CGPA Calculator', description: 'Calculate your GPA', icon: Icons.calculate, screen: const CGPACalculatorScreen()),
      AppFeature(title: 'Gallery', description: 'Event photos and memories', icon: Icons.photo_library, screen: const GalleryScreen()),
      AppFeature(title: 'Contests', description: 'Competitive programming events', icon: Icons.code_rounded, screen: const ContestsScreen()),
      AppFeature(title: 'Clubs', description: 'Extracurricular clubs', icon: Icons.group, screen: const ClubScreen()),
      AppFeature(title: 'Department', description: 'Department information', icon: Icons.business, screen: const DepartmentScreen()),
      AppFeature(title: 'My Profile', description: 'Edit your profile settings', icon: Icons.person, screen: const ProfileScreen()),
    ];
    _loadRecentQueries();
    _searchController.addListener(_performSearch);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadRecentQueries() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_historyKey) ?? [];
      if (mounted) {
        setState(() => _recentQueries = list);
      }
    } catch (_) {}
  }

  Future<void> _saveQueryToHistory(String rawQuery) async {
    final trimmed = rawQuery.trim();
    if (trimmed.length < 2) return;
    final updated = [
      trimmed,
      ..._recentQueries.where((q) => q.toLowerCase() != trimmed.toLowerCase()),
    ].take(6).toList();
    setState(() => _recentQueries = updated);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_historyKey, updated);
    } catch (_) {}
  }

  Future<void> _clearHistory() async {
    setState(() => _recentQueries = []);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_historyKey);
    } catch (_) {}
  }

  void _performSearch() {
    final query = _searchController.text.toLowerCase().trim();

    if (query.isEmpty) {
      setState(() {
        _noticeResults = [];
        _jobResults = [];
        _resourceResults = [];
        _galleryResults = [];
        _alumniResults = [];
        _contestResults = [];
        _featureResults = [];
      });
      return;
    }

    final allNotices = [...NoticeService.clubNotices, ...NoticeService.deptNotices];
    final allJobs = JobService.jobItems;
    final allResources = ResourceService.resources;
    final allAlumni = AlumniService.alumniItems;
    final allContests = ContestService.contestItems;

    final galleryState = context.read<GalleryBloc>().state;
    List<GalleryItem> allGalleryItems = [];
    if (galleryState is GalleryLoaded) {
      allGalleryItems = galleryState.items;
    }

    setState(() {
      _noticeResults = (_selectedCategory == 'All' || _selectedCategory == 'Notices')
          ? allNotices.where((n) => n.title.toLowerCase().contains(query) || n.description.toLowerCase().contains(query)).toList()
          : [];

      _jobResults = (_selectedCategory == 'All' || _selectedCategory == 'Jobs')
          ? allJobs.where((j) => j.role.toLowerCase().contains(query) || j.company.toLowerCase().contains(query)).toList()
          : [];

      _resourceResults = (_selectedCategory == 'All' || _selectedCategory == 'Resources')
          ? allResources.where((r) => r.name.toLowerCase().contains(query) || r.semester.toLowerCase().contains(query)).toList()
          : [];

      _galleryResults = (_selectedCategory == 'All' || _selectedCategory == 'Gallery')
          ? allGalleryItems.where((g) => g.title.toLowerCase().contains(query) || g.description.toLowerCase().contains(query)).toList()
          : [];

      _alumniResults = (_selectedCategory == 'All' || _selectedCategory == 'Alumni')
          ? allAlumni.where((a) => a.name.toLowerCase().contains(query) || a.company.toLowerCase().contains(query) || a.batch.toLowerCase().contains(query)).toList()
          : [];

      _contestResults = (_selectedCategory == 'All' || _selectedCategory == 'Contests')
          ? allContests.where((c) => c.title.toLowerCase().contains(query) || c.platform.toLowerCase().contains(query)).toList()
          : [];

      _featureResults = (_selectedCategory == 'All' || _selectedCategory == 'Features')
          ? _allFeatures.where((f) {
              final roleMatch = f.allowedRoles == null || f.allowedRoles!.contains(currentProfile.value.role);
              final queryMatch = f.title.toLowerCase().contains(query) || f.description.toLowerCase().contains(query);
              return roleMatch && queryMatch;
            }).toList()
          : [];
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final bool hasQuery = _searchController.text.trim().isNotEmpty;
    final bool hasResults = _noticeResults.isNotEmpty ||
        _jobResults.isNotEmpty ||
        _resourceResults.isNotEmpty ||
        _galleryResults.isNotEmpty ||
        _alumniResults.isNotEmpty ||
        _contestResults.isNotEmpty ||
        _featureResults.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _searchController,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onSubmitted: _saveQueryToHistory,
          decoration: InputDecoration(
            hintText: 'Search notices, jobs, alumni, contests...',
            border: InputBorder.none,
            suffixIcon: hasQuery
                ? IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _searchController.clear();
                    },
                  )
                : null,
          ),
        ),
      ),
      body: Column(
        children: [
          SizedBox(
            height: 48,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              scrollDirection: Axis.horizontal,
              itemCount: _categories.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final cat = _categories[index];
                final isSelected = _selectedCategory == cat;
                return ChoiceChip(
                  label: Text(cat),
                  selected: isSelected,
                  onSelected: (_) {
                    setState(() => _selectedCategory = cat);
                    _performSearch();
                  },
                );
              },
            ),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: !hasQuery
                  ? _buildEmptyOrHistoryState(colors)
                  : (!hasResults
                      ? const EmptyStateWidget(
                          key: ValueKey('no-results'),
                          message: 'No results found',
                          subMessage: 'Try switching categories or adjusting your keywords.',
                          icon: Icons.search_off,
                        )
                      : ListView(
                          key: const ValueKey('results-list'),
                          padding: const EdgeInsets.all(16),
                          children: [
                            if (_featureResults.isNotEmpty) ...[
                              _buildSectionHeader('App Features', Icons.apps, colors),
                              ..._featureResults.map((f) => _buildFeatureResult(f, colors)),
                            ],
                            if (_noticeResults.isNotEmpty) ...[
                              _buildSectionHeader('Notices', Icons.campaign, colors),
                              ..._noticeResults.map((n) => _buildNoticeResult(n, colors)),
                            ],
                            if (_jobResults.isNotEmpty) ...[
                              _buildSectionHeader('Jobs & Opportunities', Icons.work, colors),
                              ..._jobResults.map((j) => _buildJobResult(j, colors)),
                            ],
                            if (_resourceResults.isNotEmpty) ...[
                              _buildSectionHeader('Resources', Icons.folder, colors),
                              ..._resourceResults.map((r) => _buildResourceResult(r, colors)),
                            ],
                            if (_alumniResults.isNotEmpty) ...[
                              _buildSectionHeader('Alumni', Icons.school, colors),
                              ..._alumniResults.map((a) => _buildAlumniResult(a, colors)),
                            ],
                            if (_contestResults.isNotEmpty) ...[
                              _buildSectionHeader('Contests', Icons.code_rounded, colors),
                              ..._contestResults.map((c) => _buildContestResult(c, colors)),
                            ],
                            if (_galleryResults.isNotEmpty) ...[
                              _buildSectionHeader('Gallery', Icons.photo_library, colors),
                              ..._galleryResults.map((g) => _buildGalleryResult(g, colors)),
                            ],
                          ],
                        )),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyOrHistoryState(ColorScheme colors) {
    if (_recentQueries.isEmpty) {
      return const EmptyStateWidget(
        key: ValueKey('empty-hint'),
        message: 'Search Everything',
        subMessage: 'Type keywords to find notices, jobs, resources, alumni, and contests.',
        icon: Icons.search,
      );
    }

    return ListView(
      key: const ValueKey('recent-searches'),
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Recent Searches', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
            TextButton(
              onPressed: _clearHistory,
              child: const Text('Clear'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _recentQueries.map((q) {
            return ActionChip(
              avatar: const Icon(Icons.history, size: 16),
              label: Text(q),
              onPressed: () {
                _searchController.text = q;
                _searchController.selection = TextSelection.fromPosition(
                  TextPosition(offset: q.length),
                );
              },
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildSectionHeader(String title, IconData icon, ColorScheme colors) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 10),
      child: Row(
        children: [
          Icon(icon, size: 20, color: colors.primary),
          const SizedBox(width: 8),
          Text(
            title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _buildFeatureResult(AppFeature feature, ColorScheme colors) {
    return ListTile(
      leading: CircleAvatar(child: Icon(feature.icon, size: 20)),
      title: Text(feature.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(feature.description, style: TextStyle(fontSize: 12, color: colors.onSurface.withValues(alpha: 0.6))),
      onTap: () {
        _saveQueryToHistory(_searchController.text);
        Navigator.push(context, MaterialPageRoute(builder: (_) => feature.screen));
      },
    );
  }

  Widget _buildNoticeResult(NoticeItem notice, ColorScheme colors) {
    return ListTile(
      leading: const CircleAvatar(child: Icon(Icons.campaign_outlined, size: 20)),
      title: Text(notice.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(notice.date, style: TextStyle(fontSize: 12, color: colors.onSurface.withValues(alpha: 0.6))),
      onTap: () {
        _saveQueryToHistory(_searchController.text);
        Navigator.push(context, MaterialPageRoute(builder: (_) => NoticeDetailScreen(notice: notice)));
      },
    );
  }

  Widget _buildJobResult(JobItem job, ColorScheme colors) {
    return ListTile(
      leading: const CircleAvatar(child: Icon(Icons.work_outline, size: 20)),
      title: Text(job.role, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text('${job.company} • ${job.location}', style: TextStyle(fontSize: 12, color: colors.onSurface.withValues(alpha: 0.6))),
      onTap: () {
        _saveQueryToHistory(_searchController.text);
        Navigator.push(context, MaterialPageRoute(builder: (_) => JobDetailScreen(job: job)));
      },
    );
  }

  Widget _buildResourceResult(ResourceItem resource, ColorScheme colors) {
    return ListTile(
      leading: const CircleAvatar(child: Icon(Icons.description_outlined, size: 20)),
      title: Text(resource.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(resource.semester, style: TextStyle(fontSize: 12, color: colors.onSurface.withValues(alpha: 0.6))),
      onTap: () async {
        _saveQueryToHistory(_searchController.text);
        final uri = Uri.parse(resource.fileUrl);
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
      },
    );
  }

  Widget _buildAlumniResult(AlumniItem alumni, ColorScheme colors) {
    return ListTile(
      leading: const CircleAvatar(child: Icon(Icons.school_outlined, size: 20)),
      title: Text(alumni.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${alumni.company.isNotEmpty ? alumni.company : 'Alumni'} • Batch ${alumni.batch}',
        style: TextStyle(fontSize: 12, color: colors.onSurface.withValues(alpha: 0.6)),
      ),
      onTap: () {
        _saveQueryToHistory(_searchController.text);
        Navigator.push(context, MaterialPageRoute(builder: (_) => AlumniDetailScreen(alumni: alumni)));
      },
    );
  }

  Widget _buildContestResult(ContestItem contest, ColorScheme colors) {
    return ListTile(
      leading: const CircleAvatar(child: Icon(Icons.code_rounded, size: 20)),
      title: Text(contest.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${contest.platform} • ${contest.date}',
        style: TextStyle(fontSize: 12, color: colors.onSurface.withValues(alpha: 0.6)),
      ),
      onTap: () async {
        _saveQueryToHistory(_searchController.text);
        final uri = Uri.parse(contest.url);
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
      },
    );
  }

  Widget _buildGalleryResult(GalleryItem item, ColorScheme colors) {
    return ListTile(
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          image: DecorationImage(image: NetworkImage(item.imagePath), fit: BoxFit.cover),
        ),
      ),
      title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text('Gallery', style: TextStyle(fontSize: 12, color: colors.onSurface.withValues(alpha: 0.6))),
      onTap: () {
        _saveQueryToHistory(_searchController.text);
        Navigator.push(context, MaterialPageRoute(builder: (_) => GalleryDetailScreen(item: item)));
      },
    );
  }
}
