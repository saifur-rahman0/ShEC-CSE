import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:ShEC_CSE/core/utils/csv_export_utils.dart';
import '../../../backend/services/activity_service.dart';
import '../models/activity_log_model.dart';
import 'package:ShEC_CSE/features/dashboard/presentation/widgets/ambient_background.dart';

// ── Module metadata ────────────────────────────────────────────────────────────
class _ModuleMeta {
  final String label;
  final IconData icon;
  final Color color;
  const _ModuleMeta(this.label, this.icon, this.color);
}

const _modules = {
  'all': _ModuleMeta('All', Icons.grid_view_rounded, Color(0xFF6366F1)),
  'notices': _ModuleMeta('Notices', Icons.campaign_rounded, Color(0xFF3B82F6)),
  'gallery': _ModuleMeta('Gallery', Icons.photo_library_rounded, Color(0xFF8B5CF6)),
  'jobs': _ModuleMeta('Jobs', Icons.work_rounded, Color(0xFFF59E0B)),
  'resources': _ModuleMeta('Resources', Icons.folder_rounded, Color(0xFF10B981)),
  'members': _ModuleMeta('Members', Icons.people_rounded, Color(0xFF14B8A6)),
  'elections': _ModuleMeta('Elections', Icons.how_to_vote_rounded, Color(0xFF6366F1)),
  'polls': _ModuleMeta('Polls', Icons.poll_rounded, Color(0xFFEC4899)),
  'accounting': _ModuleMeta('Accounts', Icons.account_balance_wallet_rounded, Color(0xFF06B6D4)),
};

// ── Action metadata ────────────────────────────────────────────────────────────
Color _actionColor(String action) {
  switch (action) {
    case 'created':
    case 'uploaded':
    case 'posted':
      return const Color(0xFF10B981);
    case 'approved':
    case 'published':
      return const Color(0xFF3B82F6);
    case 'updated':
      return const Color(0xFFF59E0B);
    case 'deleted':
    case 'removed':
      return const Color(0xFFEF4444);
    case 'hidden':
      return const Color(0xFF9CA3AF);
    case 'pinned':
      return const Color(0xFF8B5CF6);
    case 'unpinned':
      return const Color(0xFF6B7280);
    case 'role_changed':
    case 'approved_member':
      return const Color(0xFF14B8A6);
    default:
      return const Color(0xFF6B7280);
  }
}

IconData _actionIcon(String action) {
  switch (action) {
    case 'created':
    case 'uploaded':
    case 'posted':
      return Icons.add_circle_rounded;
    case 'approved':
      return Icons.check_circle_rounded;
    case 'published':
      return Icons.visibility_rounded;
    case 'updated':
      return Icons.edit_rounded;
    case 'deleted':
    case 'removed':
      return Icons.delete_rounded;
    case 'hidden':
      return Icons.visibility_off_rounded;
    case 'pinned':
      return Icons.push_pin_rounded;
    case 'unpinned':
      return Icons.push_pin_outlined;
    case 'role_changed':
      return Icons.swap_horiz_rounded;
    case 'approved_member':
      return Icons.person_add_rounded;
    default:
      return Icons.info_rounded;
  }
}

String _actionLabel(String action, String module) {
  switch (action) {
    case 'created':
      return 'Created';
    case 'uploaded':
      return 'Uploaded';
    case 'posted':
      return 'Posted';
    case 'approved':
      return 'Approved';
    case 'published':
      return 'Published';
    case 'updated':
      return 'Updated';
    case 'deleted':
      return 'Deleted';
    case 'removed':
      return 'Removed';
    case 'hidden':
      return 'Hidden';
    case 'pinned':
      return 'Pinned';
    case 'unpinned':
      return 'Unpinned';
    case 'role_changed':
      return 'Role Changed';
    case 'approved_member':
      return 'Approved Member';
    default:
      return action;
  }
}

// ── Time formatting ────────────────────────────────────────────────────────────
String _timeAgo(DateTime dt) {
  final now = DateTime.now();
  final diff = now.difference(dt);
  if (diff.inSeconds < 60) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  return DateFormat('dd MMM').format(dt);
}

String _groupLabel(DateTime dt) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final logDay = DateTime(dt.year, dt.month, dt.day);
  final diff = today.difference(logDay).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  if (diff < 7) return DateFormat('EEEE').format(dt);
  return DateFormat('MMM dd, yyyy').format(dt);
}

// ── Main Screen ────────────────────────────────────────────────────────────────
class ActivityLogScreen extends StatefulWidget {
  const ActivityLogScreen({super.key});

  @override
  State<ActivityLogScreen> createState() => _ActivityLogScreenState();
}

class _ActivityLogScreenState extends State<ActivityLogScreen> {
  List<ActivityLog> _logs = [];
  bool _isLoading = true;
  String _selectedModule = 'all';
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _fetchLogs();
  }

  Future<void> _fetchLogs() async {
    setState(() => _isLoading = true);
    try {
      final logs = await ActivityService.fetchLogs(
        module: _selectedModule == 'all' ? null : _selectedModule,
      );
      if (mounted) setState(() => _logs = logs);
    } catch (e) {
      debugPrint('Error fetching activity logs: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ── Stats derived from logs ──────────────────────────────────────────────────
  int get _todayCount {
    final today = DateTime.now();
    return _logs.where((l) {
      final d = l.createdAt;
      return d.year == today.year && d.month == today.month && d.day == today.day;
    }).length;
  }

  int get _weekCount {
    final weekAgo = DateTime.now().subtract(const Duration(days: 7));
    return _logs.where((l) => l.createdAt.isAfter(weekAgo)).length;
  }

  Map<String, int> get _actorCounts {
    final map = <String, int>{};
    for (final log in _logs) {
      map[log.userName] = (map[log.userName] ?? 0) + 1;
    }
    return map;
  }

  // ── Group logs by date ───────────────────────────────────────────────────────
  Map<String, List<ActivityLog>> get _grouped {
    final map = <String, List<ActivityLog>>{};
    for (final log in _logs) {
      final label = _groupLabel(log.createdAt);
      map.putIfAbsent(label, () => []).add(log);
    }
    return map;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final grouped = _grouped;
    final groupKeys = grouped.keys.toList();

    // Most active actor
    final actorCounts = _actorCounts;
    String? topActor;
    if (actorCounts.isNotEmpty) {
      topActor = actorCounts.entries
          .reduce((a, b) => a.value >= b.value ? a : b)
          .key;
    }

    return AmbientTimeBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: NestedScrollView(
          controller: _scrollController,
          headerSliverBuilder: (context, innerBoxIsScrolled) => [
            SliverAppBar(
              expandedHeight: 200,
              floating: false,
              pinned: true,
              elevation: 0,
              backgroundColor: Colors.transparent,
              flexibleSpace: FlexibleSpaceBar(
                background: _buildHeader(colors, isDark, topActor),
              ),
              title: AnimatedOpacity(
                opacity: innerBoxIsScrolled ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 200),
                child: const Text(
                  'Activity Log',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                ),
              ),
              actions: [
                if (_logs.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.download_rounded),
                    tooltip: 'Export Logs CSV',
                    onPressed: () {
                      final csv = CsvExportUtils.buildActivityLogsCsv(_logs);
                      CsvExportUtils.saveAndCopyCsv(
                        context,
                        filename: 'ShEC_CPC_ActivityLogs_${DateFormat('yyyyMMdd').format(DateTime.now())}.csv',
                        csvContent: csv,
                      );
                    },
                  ),
                IconButton(
                  icon: const Icon(Icons.refresh_rounded),
                  tooltip: 'Refresh',
                  onPressed: _fetchLogs,
                ),
              ],
            ),
          ],
          body: Column(
            children: [
              // Module filter chips
              _buildModuleFilter(colors),
              const SizedBox(height: 4),
              // Log list
              Expanded(
                child: _isLoading
                    ? _buildLoading(colors)
                    : _logs.isEmpty
                        ? _buildEmpty(colors)
                        : RefreshIndicator(
                            onRefresh: _fetchLogs,
                            child: ListView.builder(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                              itemCount: groupKeys.length,
                              itemBuilder: (context, gi) {
                                final groupLabel = groupKeys[gi];
                                final groupLogs = grouped[groupLabel]!;
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _buildDateHeader(groupLabel, colors),
                                    ...List.generate(groupLogs.length, (li) {
                                      final log = groupLogs[li];
                                      final isLast = li == groupLogs.length - 1;
                                      return _buildLogEntry(
                                          log, isLast, colors, isDark);
                                    }),
                                  ],
                                );
                              },
                            ),
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Header with gradient stats ───────────────────────────────────────────────
  Widget _buildHeader(ColorScheme colors, bool isDark, String? topActor) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [const Color(0xFF1E1B4B), const Color(0xFF312E81)]
              : [const Color(0xFF4F46E5), const Color(0xFF7C3AED)],
        ),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 60, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Activity Log',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'All admin actions across the club app',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 13),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  _statChip(Icons.today_rounded, '$_todayCount', 'Today'),
                  const SizedBox(width: 10),
                  _statChip(Icons.date_range_rounded, '$_weekCount', 'This Week'),
                  const SizedBox(width: 10),
                  if (topActor != null)
                    _statChip(Icons.emoji_events_rounded, topActor, 'Top Actor',
                        maxWidth: 120),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statChip(IconData icon, String value, String label,
      {double maxWidth = 80}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 14),
          const SizedBox(width: 5),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  label,
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.7), fontSize: 9),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Module filter row ────────────────────────────────────────────────────────
  Widget _buildModuleFilter(ColorScheme colors) {
    final moduleKeys = _modules.keys.toList();
    return SizedBox(
      height: 46,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        scrollDirection: Axis.horizontal,
        itemCount: moduleKeys.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final key = moduleKeys[i];
          final meta = _modules[key]!;
          final isSelected = _selectedModule == key;
          return FilterChip(
            selected: isSelected,
            onSelected: (_) {
              setState(() => _selectedModule = key);
              _fetchLogs();
            },
            label: Text(meta.label, style: const TextStyle(fontSize: 12)),
            avatar: Icon(meta.icon, size: 14,
                color: isSelected ? Colors.white : meta.color),
            selectedColor: meta.color,
            backgroundColor: colors.surfaceContainerLowest,
            labelStyle: TextStyle(
              color: isSelected ? Colors.white : colors.onSurface,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            ),
            showCheckmark: false,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
          );
        },
      ),
    );
  }

  // ── Date group header ────────────────────────────────────────────────────────
  Widget _buildDateHeader(String label, ColorScheme colors) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: colors.primaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: colors.onPrimaryContainer,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: Divider(color: colors.outlineVariant, thickness: 0.5)),
        ],
      ),
    );
  }

  // ── Single log entry (timeline style) ───────────────────────────────────────
  Widget _buildLogEntry(
      ActivityLog log, bool isLast, ColorScheme colors, bool isDark) {
    final moduleMeta = _modules[log.module] ??
        const _ModuleMeta('Other', Icons.circle, Color(0xFF6B7280));
    final aColor = _actionColor(log.action);
    final aIcon = _actionIcon(log.action);
    final aLabel = _actionLabel(log.action, log.module);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Left: timeline line + dot
          SizedBox(
            width: 32,
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: aColor,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                          color: aColor.withValues(alpha: 0.4),
                          blurRadius: 4,
                          spreadRadius: 1)
                    ],
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 1.5,
                      color: colors.outlineVariant,
                    ),
                  )
                else
                  const SizedBox(height: 20),
              ],
            ),
          ),

          // Right: card
          Expanded(
            child: Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: colors.outlineVariant.withValues(alpha: 0.5)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      // Module badge
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: moduleMeta.color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(moduleMeta.icon,
                                size: 10, color: moduleMeta.color),
                            const SizedBox(width: 3),
                            Text(
                              moduleMeta.label,
                              style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                  color: moduleMeta.color),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      // Action badge
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: aColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(aIcon, size: 10, color: aColor),
                            const SizedBox(width: 3),
                            Text(
                              aLabel,
                              style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                  color: aColor),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      Text(
                        _timeAgo(log.createdAt),
                        style: TextStyle(
                            fontSize: 10,
                            color: colors.onSurface.withValues(alpha: 0.45)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // Entity title
                  Text(
                    log.entityTitle,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 13),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  // Actor row
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 10,
                        backgroundColor:
                            colors.primary.withValues(alpha: 0.15),
                        child: Text(
                          log.userName.isNotEmpty
                              ? log.userName[0].toUpperCase()
                              : '?',
                          style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              color: colors.primary),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${log.userName} • ${log.userDesignation}',
                          style: TextStyle(
                              fontSize: 11,
                              color: colors.onSurface.withValues(alpha: 0.6)),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Loading skeleton ─────────────────────────────────────────────────────────
  Widget _buildLoading(ColorScheme colors) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: 6,
      itemBuilder: (_, __) => _SkeletonEntry(colors: colors),
    );
  }

  // ── Empty state ──────────────────────────────────────────────────────────────
  Widget _buildEmpty(ColorScheme colors) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.history_rounded,
              size: 64, color: colors.onSurface.withValues(alpha: 0.2)),
          const SizedBox(height: 16),
          Text(
            'No activity yet',
            style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: colors.onSurface.withValues(alpha: 0.4)),
          ),
          const SizedBox(height: 8),
          Text(
            'Actions like creating notices, uploading\ngallery items, and more will appear here.',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 13, color: colors.onSurface.withValues(alpha: 0.35)),
          ),
        ],
      ),
    );
  }
}

// ── Skeleton placeholder ───────────────────────────────────────────────────────
class _SkeletonEntry extends StatelessWidget {
  final ColorScheme colors;
  const _SkeletonEntry({required this.colors});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 32,
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: colors.outlineVariant,
                  shape: BoxShape.circle,
                ),
              ),
              Container(width: 1.5, height: 80, color: colors.outlineVariant),
            ],
          ),
        ),
        Expanded(
          child: Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _shimmer(60, 18, colors),
                    const SizedBox(width: 6),
                    _shimmer(50, 18, colors),
                  ],
                ),
                const SizedBox(height: 8),
                _shimmer(double.infinity, 14, colors),
                const SizedBox(height: 4),
                _shimmer(120, 14, colors),
                const SizedBox(height: 6),
                _shimmer(140, 12, colors),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _shimmer(double width, double height, ColorScheme colors) {
    return Container(
      width: width == double.infinity ? null : width,
      height: height,
      decoration: BoxDecoration(
        color: colors.outlineVariant.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(4),
      ),
    );
  }
}
