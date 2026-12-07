import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:ShEC_CSE/backend/services/cp_leaderboard_service.dart';
import 'package:ShEC_CSE/backend/services/notification_service.dart';
import 'package:ShEC_CSE/core/utils/validation_rules.dart';
import 'package:ShEC_CSE/features/profile/models/profile_state.dart';
import 'package:ShEC_CSE/features/profile/presentation/screens/profile_screen.dart';
import '../models/contest_state.dart';
import '../presentation/bloc/contest_bloc.dart';
import '../presentation/bloc/contest_event.dart';
import '../presentation/bloc/contest_state.dart';

class ContestsScreen extends StatefulWidget {
  const ContestsScreen({super.key});

  @override
  State<ContestsScreen> createState() => _ContestsScreenState();
}

class _ContestsScreenState extends State<ContestsScreen> {
  static const String _remindersKey = 'contest_reminders';

  Set<String> _remindedContestIds = {};
  List<CpCoderEntry> _leaderboard = [];
  bool _isLoadingLeaderboard = false;

  @override
  void initState() {
    super.initState();
    context.read<ContestBloc>().add(const FetchContestsRequested(forceRefresh: true));
    _loadReminders();
    _loadLeaderboard();
  }

  Future<void> _loadReminders() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_remindersKey) ?? [];
      if (mounted) {
        setState(() => _remindedContestIds = list.toSet());
      }
    } catch (_) {}
  }

  Future<void> _toggleReminder(ContestItem item) async {
    final isCurrentlySet = _remindedContestIds.contains(item.id);
    final updated = Set<String>.from(_remindedContestIds);
    if (isCurrentlySet) {
      updated.remove(item.id);
    } else {
      updated.add(item.id);
    }
    setState(() => _remindedContestIds = updated);

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_remindersKey, updated.toList());
    } catch (_) {}

    if (!isCurrentlySet) {
      await NotificationService.showNotification(
        id: item.id.hashCode,
        title: 'Contest Reminder Set: ${item.title}',
        body: '${item.platform}${item.date.isNotEmpty ? ' • ${item.date}' : ''}',
        category: 'contests',
      );
      if (mounted) {
        _showToast(context, 'Reminder saved for ${item.title}!', isError: false);
      }
    } else if (mounted) {
      _showToast(context, 'Reminder removed for ${item.title}.', isError: false);
    }
  }

  Future<void> _loadLeaderboard({bool forceRefresh = false}) async {
    if (mounted) setState(() => _isLoadingLeaderboard = true);
    final entries = await CpLeaderboardService.fetchLeaderboard(forceRefresh: forceRefresh);
    if (mounted) {
      setState(() {
        _leaderboard = entries;
        _isLoadingLeaderboard = false;
      });
    }
  }

  Color _cfRankColor(int rating) {
    if (rating >= 2400) return Colors.red;
    if (rating >= 2100) return Colors.deepOrange;
    if (rating >= 1900) return Colors.purple;
    if (rating >= 1600) return Colors.blue;
    if (rating >= 1400) return Colors.cyan.shade700;
    if (rating >= 1200) return Colors.green;
    return Colors.grey;
  }

  Future<void> _launchURL(String urlString) async {
    if (urlString.isEmpty) return;
    final Uri url = Uri.parse(urlString);
    try {
      if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not open link')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  void _showForm(BuildContext context, {ContestItem? existingItem}) {
    final contestBloc = context.read<ContestBloc>();
    final titleController = TextEditingController(text: existingItem?.title ?? '');
    final platformController = TextEditingController(text: existingItem?.platform ?? '');
    final levelController = TextEditingController(text: existingItem?.level ?? '');
    final dateController = TextEditingController(text: existingItem?.date ?? '');
    final urlController = TextEditingController(text: existingItem?.url ?? '');
    final descriptionController = TextEditingController(text: existingItem?.description ?? '');
    bool isVisible = existingItem?.isVisible ?? true;
    final formKey = GlobalKey<FormState>();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (modalContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(modalContext).viewInsets.bottom,
                left: 24, right: 24, top: 24,
              ),
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(existingItem == null ? 'Add Contest' : 'Edit Contest', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: titleController,
                        decoration: const InputDecoration(labelText: 'Contest Name *', border: OutlineInputBorder()),
                        validator: (v) => ValidationRules.validateRequired(v, 'Contest name'),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: platformController,
                        decoration: const InputDecoration(labelText: 'Platform (e.g. Codeforces) *', border: OutlineInputBorder()),
                        validator: (v) => ValidationRules.validateRequired(v, 'Platform name'),
                      ),
                      const SizedBox(height: 12),
                      Row(children: [
                        Expanded(child: TextFormField(
                          controller: levelController,
                          decoration: const InputDecoration(labelText: 'Level / Div', border: OutlineInputBorder()),
                        )),
                        const SizedBox(width: 12),
                        Expanded(
                          child: InkWell(
                            onTap: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: DateTime.now(),
                                firstDate: DateTime.now(),
                                lastDate: DateTime(2101),
                              );
                              if (picked != null) {
                                setModalState(() {
                                  dateController.text = "${picked.day}/${picked.month}/${picked.year}";
                                });
                              }
                            },
                            child: AbsorbPointer(
                              child: TextFormField(
                                controller: dateController,
                                decoration: const InputDecoration(labelText: 'Date', border: OutlineInputBorder(), prefixIcon: Icon(Icons.calendar_today, size: 18)),
                              ),
                            ),
                          ),
                        ),
                      ]),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: descriptionController,
                        decoration: const InputDecoration(labelText: 'Description / Rules', border: OutlineInputBorder()),
                        maxLines: 3,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: urlController,
                        decoration: const InputDecoration(labelText: 'Contest Link / URL *', border: OutlineInputBorder()),
                        validator: (v) => ValidationRules.validateUrl(v, 'Contest Link'),
                      ),
                      const SizedBox(height: 12),
                      SwitchListTile(
                        title: const Text('Visible to Members'),
                        value: isVisible,
                        onChanged: (val) => setModalState(() => isVisible = val),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () async {
                            if (!formKey.currentState!.validate()) return;

                            final messenger = ScaffoldMessenger.of(context);
                            Navigator.pop(modalContext);
                            try {
                              final item = ContestItem(
                                id: existingItem?.id ?? '',
                                title: titleController.text.trim(),
                                platform: platformController.text.trim(),
                                level: levelController.text.trim(),
                                date: dateController.text.trim(),
                                url: urlController.text.trim(),
                                description: descriptionController.text.trim(),
                                isVisible: isVisible,
                                createdByName: existingItem?.createdByName ?? currentProfile.value.name,
                              );

                              if (existingItem == null) {
                                contestBloc.add(AddContestRequested(item: item));
                                if (mounted) messenger.showSnackBar(const SnackBar(content: Text('Contest added')));
                              } else {
                                contestBloc.add(UpdateContestRequested(item: item));
                                if (mounted) messenger.showSnackBar(const SnackBar(content: Text('Contest updated')));
                              }
                            } catch (e) {
                              if (mounted) messenger.showSnackBar(SnackBar(content: Text('Error: $e')));
                            }
                          },
                          child: Text(existingItem == null ? 'Create' : 'Update'),
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          elevation: 0,
          title: const Text('CPC Arena'),
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.emoji_events_outlined, size: 18), text: 'Contests'),
              Tab(icon: Icon(Icons.leaderboard_outlined, size: 18), text: 'CPC Leaderboard'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            // ── Tab 1: Contests List ──────────────────────────────────────────
            BlocBuilder<ContestBloc, ContestState>(
              builder: (context, state) {
                final isAdmin = currentProfile.value.role != UserRole.student;
                List<ContestItem> visibleItems = [];

                if (state is ContestLoading || state is ContestInitial) {
                  return const Center(child: CircularProgressIndicator());
                } else if (state is ContestError) {
                  return Center(child: Text(state.message));
                } else if (state is ContestLoaded) {
                  visibleItems = state.items.where((j) {
                    if (isAdmin) return true;
                    return j.isApproved && j.isVisible;
                  }).toList();
                }

                if (visibleItems.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.emoji_events_outlined, size: 64, color: colors.onSurface.withValues(alpha: 0.1)),
                        const SizedBox(height: 16),
                        Text('No upcoming contests.', style: TextStyle(color: colors.onSurface.withValues(alpha: 0.4))),
                      ],
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async {
                    context.read<ContestBloc>().add(const FetchContestsRequested(forceRefresh: true));
                  },
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16.0),
                    itemCount: visibleItems.length,
                    itemBuilder: (context, index) => _buildContestCard(visibleItems[index]),
                  ),
                );
              },
            ),

            // ── Tab 2: Codeforces / CPC Leaderboard ───────────────────────────
            _buildLeaderboardTab(colors),
          ],
        ),
        floatingActionButton: ValueListenableBuilder<ProfileData>(
          valueListenable: currentProfile,
          builder: (context, profile, _) {
            if (profile.role != UserRole.student) {
              return FloatingActionButton(
                onPressed: () => _showForm(context),
                child: const Icon(Icons.add),
              );
            }
            return const SizedBox.shrink();
          },
        ),
      ),
    );
  }

  Widget _buildLeaderboardTab(ColorScheme colors) {
    final myCfHandle = currentProfile.value.codeforcesHandle;

    return RefreshIndicator(
      onRefresh: () => _loadLeaderboard(forceRefresh: true),
      child: _isLoadingLeaderboard && _leaderboard.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (myCfHandle.isEmpty)
                  Card(
                    elevation: 0,
                    color: colors.primary.withValues(alpha: 0.08),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(color: colors.primary.withValues(alpha: 0.25)),
                    ),
                    margin: const EdgeInsets.only(bottom: 16),
                    child: ListTile(
                      leading: Icon(Icons.link_rounded, color: colors.primary),
                      title: const Text(
                        'Link your Codeforces Handle',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      subtitle: const Text(
                        'Add your Codeforces or VJudge handle in Profile to join the CPC Leaderboard.',
                        style: TextStyle(fontSize: 12),
                      ),
                      trailing: TextButton(
                        onPressed: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const ProfileScreen()),
                          );
                          _loadLeaderboard(forceRefresh: true);
                        },
                        child: const Text('Link'),
                      ),
                    ),
                  ),
                if (_leaderboard.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 64),
                    child: Column(
                      children: [
                        Icon(Icons.leaderboard_outlined, size: 60, color: colors.onSurface.withValues(alpha: 0.2)),
                        const SizedBox(height: 12),
                        Text(
                          'No Codeforces handles linked yet.',
                          style: TextStyle(color: colors.onSurface.withValues(alpha: 0.5)),
                        ),
                      ],
                    ),
                  )
                else
                  ..._leaderboard.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final coder = entry.value;
                    final rankColor = _cfRankColor(coder.rating);
                    return Card(
                      elevation: 0,
                      margin: const EdgeInsets.only(bottom: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(color: colors.outline.withValues(alpha: 0.12)),
                      ),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: rankColor.withValues(alpha: 0.15),
                          child: Text(
                            '#${idx + 1}',
                            style: TextStyle(color: rankColor, fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                        ),
                        title: Text(
                          coder.name,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                        subtitle: Text(
                          [
                            if (coder.codeforcesHandle.isNotEmpty) 'CF: ${coder.codeforcesHandle}',
                            if (coder.vjudgeHandle.isNotEmpty) 'VJ: ${coder.vjudgeHandle}',
                            if (coder.batch.isNotEmpty) 'Batch ${coder.batch}',
                          ].join(' • '),
                          style: TextStyle(fontSize: 12, color: colors.onSurface.withValues(alpha: 0.65)),
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              coder.rating > 0 ? '${coder.rating}' : 'Unrated',
                              style: TextStyle(
                                color: rankColor,
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                            if (coder.maxRating > 0)
                              Text(
                                'Max ${coder.maxRating}',
                                style: TextStyle(fontSize: 10.5, color: colors.onSurface.withValues(alpha: 0.5)),
                              ),
                          ],
                        ),
                        onTap: coder.codeforcesHandle.isNotEmpty
                            ? () => _launchURL('https://codeforces.com/profile/${coder.codeforcesHandle}')
                            : null,
                      ),
                    );
                  }),
              ],
            ),
    );
  }

  Widget _buildContestCard(ContestItem item) {
    final colors = Theme.of(context).colorScheme;
    final isAdmin = currentProfile.value.role != UserRole.student;
    final isSuperUser = currentProfile.value.designation == 'President' || currentProfile.value.designation == 'Vice President';
    final isReminded = _remindedContestIds.contains(item.id);
    const contestIconColor = Colors.orange;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.outline.withValues(alpha: 0.1)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: contestIconColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.emoji_events, color: contestIconColor, size: 28),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                      const SizedBox(height: 4),
                      Text(item.platform, style: TextStyle(color: colors.primary, fontWeight: FontWeight.w600, fontSize: 14)),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: isReminded ? 'Remove reminder' : 'Set reminder',
                  icon: Icon(
                    isReminded ? Icons.notifications_active_rounded : Icons.notifications_none_rounded,
                    color: isReminded ? Colors.orange : colors.onSurface.withValues(alpha: 0.45),
                  ),
                  onPressed: () => _toggleReminder(item),
                ),
              ],
            ),
            if (item.description.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(item.description, style: TextStyle(color: colors.onSurface.withValues(alpha: 0.7), fontSize: 13)),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                if (item.level.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: colors.secondaryContainer, borderRadius: BorderRadius.circular(6)),
                    child: Text('Level/Div: ${item.level}', style: TextStyle(color: colors.onSecondaryContainer, fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                if (item.level.isNotEmpty) const SizedBox(width: 12),
                Icon(Icons.calendar_month, size: 14, color: colors.onSurface.withValues(alpha: 0.5)),
                const SizedBox(width: 4),
                Text(item.date, style: TextStyle(color: colors.onSurface.withValues(alpha: 0.6), fontSize: 12)),
                const Spacer(),
                if (!item.isApproved)
                  const Text('PENDING', style: TextStyle(color: Colors.red, fontSize: 10, fontWeight: FontWeight.bold)),
              ],
            ),
            if (isAdmin) ...[
              const Divider(height: 24, thickness: 0.5),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    'Admin Actions',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: colors.onSurface.withValues(alpha: 0.4),
                      letterSpacing: 0.5,
                    ),
                  ),
                  const Spacer(),
                  _buildContestAdminMenu(context, item, isSuperUser),
                ],
              ),
            ],
            const Divider(height: 32),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _launchURL(item.url),
                icon: const Icon(Icons.launch, size: 18),
                label: const Text('Join Now', style: TextStyle(fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: colors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContestAdminMenu(BuildContext context, ContestItem item, bool isSuperUser) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!item.isApproved && isSuperUser) ...[
          IconButton(
            icon: const Icon(Icons.check_circle, color: Colors.green, size: 20),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            tooltip: 'Approve Contest',
            onPressed: () {
              context.read<ContestBloc>().add(ApproveContestRequested(itemId: item.id));
              _showToast(context, 'Contest approved successfully!', isError: false);
            },
          ),
          const SizedBox(width: 12),
        ],
        IconButton(
          icon: Icon(item.isVisible ? Icons.visibility : Icons.visibility_off, color: Colors.orange, size: 20),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
          tooltip: item.isVisible ? 'Hide Contest' : 'Show Contest',
          onPressed: () {
            context.read<ContestBloc>().add(ToggleContestVisibilityRequested(itemId: item.id, isVisible: !item.isVisible));
            _showToast(context, item.isVisible ? 'Contest hidden!' : 'Contest is now visible!', isError: false);
          },
        ),
        const SizedBox(width: 12),
        IconButton(
          icon: const Icon(Icons.edit_outlined, color: Colors.blueAccent, size: 20),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
          tooltip: 'Edit Contest',
          onPressed: () => _showForm(context, existingItem: item),
        ),
        const SizedBox(width: 12),
        IconButton(
          icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
          tooltip: 'Delete Contest',
          onPressed: () {
            context.read<ContestBloc>().add(DeleteContestRequested(item: item));
            _showToast(context, 'Contest deleted successfully!', isError: false);
          },
        ),
      ],
    );
  }

  void _showToast(BuildContext context, String message, {required bool isError}) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(isError ? Icons.error_outline : Icons.check_circle_outline, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(message, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
          ],
        ),
        backgroundColor: isError ? Colors.redAccent : Colors.teal,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 2),
      ),
    );
  }
}
