import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:ShEC_CSE/backend/services/notice_service.dart';
import 'package:ShEC_CSE/backend/services/job_service.dart';
import 'package:ShEC_CSE/backend/services/resource_service.dart';
import 'package:ShEC_CSE/features/gallery/presentation/bloc/gallery_bloc.dart';
import 'package:ShEC_CSE/features/gallery/presentation/bloc/gallery_state.dart';
import 'package:ShEC_CSE/features/notices/models/notice_state.dart';
import 'package:ShEC_CSE/features/resources/models/resource_state.dart';
import 'package:ShEC_CSE/features/notices/screens/notice_detail_screen.dart';
import 'package:ShEC_CSE/features/jobs/screens/job_detail_screen.dart';
import 'package:ShEC_CSE/features/gallery/screens/gallery_detail_screen.dart';
import 'package:ShEC_CSE/core/widgets/empty_state_widget.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:ShEC_CSE/features/profile/models/profile_state.dart';
import 'package:ShEC_CSE/features/governance/screens/governance_screen.dart';
import 'package:ShEC_CSE/features/jobs/screens/jobs_screen.dart';
import 'package:ShEC_CSE/features/resources/screens/resources_screen.dart';
import 'package:ShEC_CSE/features/cgpa_calculator/screens/cgpa_calculator_screen.dart';
import 'package:ShEC_CSE/features/gallery/screens/gallery_screen.dart';
import 'package:ShEC_CSE/features/club/screens/club_screen.dart';
import 'package:ShEC_CSE/features/department/presentation/screens/department_screen.dart';
import 'package:ShEC_CSE/features/profile/presentation/screens/profile_screen.dart';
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
  final TextEditingController _searchController = TextEditingController();
  
  List<NoticeItem> _noticeResults = [];
  List<JobItem> _jobResults = [];
  List<ResourceItem> _resourceResults = [];
  List<GalleryItem> _galleryResults = [];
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
      AppFeature(title: 'Clubs', description: 'Extracurricular clubs', icon: Icons.group, screen: const ClubScreen()),
      AppFeature(title: 'Department', description: 'Department information', icon: Icons.business, screen: const DepartmentScreen()),
      AppFeature(title: 'My Profile', description: 'Edit your profile settings', icon: Icons.person, screen: const ProfileScreen()),
    ];
    _searchController.addListener(_performSearch);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _performSearch() {
    final query = _searchController.text.toLowerCase();
    
    if (query.isEmpty) {
      setState(() {
        _noticeResults = [];
        _jobResults = [];
        _resourceResults = [];
        _galleryResults = [];
        _featureResults = [];
      });
      return;
    }

    final allNotices = [...NoticeService.clubNotices, ...NoticeService.deptNotices];
    final allJobs = JobService.jobItems;
    final allResources = ResourceService.resources;
    
    // Get gallery items from Bloc
    final galleryState = context.read<GalleryBloc>().state;
    List<GalleryItem> allGalleryItems = [];
    if (galleryState is GalleryLoaded) {
      allGalleryItems = galleryState.items;
    }

    setState(() {
      _noticeResults = allNotices.where((n) {
        return n.title.toLowerCase().contains(query) || n.description.toLowerCase().contains(query);
      }).toList();

      _jobResults = allJobs.where((j) {
        return j.role.toLowerCase().contains(query) || j.company.toLowerCase().contains(query);
      }).toList();

      _resourceResults = allResources.where((r) {
        return r.name.toLowerCase().contains(query) || r.semester.toLowerCase().contains(query);
      }).toList();

      _galleryResults = allGalleryItems.where((g) {
        return g.title.toLowerCase().contains(query) || g.description.toLowerCase().contains(query);
      }).toList();

      _featureResults = _allFeatures.where((f) {
        final roleMatch = f.allowedRoles == null || f.allowedRoles!.contains(currentProfile.value.role);
        final queryMatch = f.title.toLowerCase().contains(query) || f.description.toLowerCase().contains(query);
        return roleMatch && queryMatch;
      }).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final bool hasQuery = _searchController.text.isNotEmpty;
    final bool hasResults = _noticeResults.isNotEmpty || _jobResults.isNotEmpty || _resourceResults.isNotEmpty || _galleryResults.isNotEmpty || _featureResults.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _searchController,
          autofocus: true,
          decoration: InputDecoration(
            hintText: 'Search notices, jobs, resources...',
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
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) {
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.05),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          );
        },
        child: !hasQuery
            ? const EmptyStateWidget(
                key: ValueKey('empty-hint'),
                message: 'Search Everything',
                subMessage: 'Type keywords to find notices, jobs, resources, and gallery items.',
                icon: Icons.search,
              )
            : (!hasResults
                ? const EmptyStateWidget(
                    key: ValueKey('no-results'),
                    message: 'No results found',
                    subMessage: 'Try adjusting your search keywords.',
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
                      if (_galleryResults.isNotEmpty) ...[
                        _buildSectionHeader('Gallery', Icons.photo_library, colors),
                        ..._galleryResults.map((g) => _buildGalleryResult(g, colors)),
                      ],
                    ],
                  )),
      )
    );
  }

  Widget _buildSectionHeader(String title, IconData icon, ColorScheme colors) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 12),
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
        final uri = Uri.parse(resource.fileUrl);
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
        Navigator.push(context, MaterialPageRoute(builder: (_) => GalleryDetailScreen(item: item)));
      },
    );
  }
}
