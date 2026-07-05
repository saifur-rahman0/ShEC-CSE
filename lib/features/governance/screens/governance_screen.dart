import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:ShEC_CSE/features/governance/models/poll_model.dart';
import 'package:ShEC_CSE/features/governance/models/election_model.dart';
import 'package:ShEC_CSE/features/governance/services/governance_service.dart';
import 'package:ShEC_CSE/features/profile/models/profile_state.dart';
import 'package:ShEC_CSE/core/utils/snackbar_utils.dart';
import 'package:ShEC_CSE/features/dashboard/presentation/widgets/ambient_background.dart';

// ─── Custom Premium Animated Result Chart ──────────────────────────────────────
class VoteResultChart extends StatelessWidget {
  final Map<String, int> data; // Choice -> Vote Count

  const VoteResultChart({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final totalVotes = data.values.fold<int>(0, (sum, val) => sum + val);
    final sortedData = data.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: sortedData.map((entry) {
        final pct = totalVotes > 0 ? entry.value / totalVotes : 0.0;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 6.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(entry.key, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  Text(
                    '${entry.value} ${entry.value == 1 ? "vote" : "votes"} (${(pct * 100).toStringAsFixed(1)}%)',
                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0.0, end: pct),
                duration: const Duration(milliseconds: 800),
                curve: Curves.easeOutCubic,
                builder: (context, value, child) {
                  return Container(
                    height: 10,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceVariant.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: value,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Theme.of(context).colorScheme.primary,
                              Theme.of(context).colorScheme.secondary,
                            ],
                          ),
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

// ─── Timeline Stepper Widget for Election Configuration ──────────────────────────
class ElectionTimelineStepper extends StatelessWidget {
  final Election election;

  const ElectionTimelineStepper({super.key, required this.election});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final fmt = DateFormat('MMM dd, hh:mm a');

    Widget step(String title, DateTime? start, DateTime? end, bool isActive, bool isDone) {
      final color = isActive 
          ? Theme.of(context).colorScheme.primary 
          : (isDone ? Colors.green : Colors.grey);
      final icon = isDone ? Icons.check_circle : (isActive ? Icons.play_circle : Icons.radio_button_unchecked);

      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Icon(icon, color: color, size: 18),
              Container(width: 2, height: 24, color: isDone ? Colors.green : Colors.grey.shade300),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title, 
                  style: TextStyle(
                    fontWeight: FontWeight.bold, 
                    fontSize: 12,
                    color: isActive ? Theme.of(context).colorScheme.primary : Colors.black87,
                  ),
                ),
                if (start != null && end != null)
                  Text('${fmt.format(start)} - ${fmt.format(end)}', style: const TextStyle(fontSize: 10, color: Colors.grey))
                else if (start != null)
                  Text('Starts: ${fmt.format(start)}', style: const TextStyle(fontSize: 10, color: Colors.grey)),
                const SizedBox(height: 6),
              ],
            ),
          ),
        ],
      );
    }

    final isUpcoming = election.nominationStart != null && now.isBefore(election.nominationStart!);
    final isNom = election.nominationStart != null && election.nominationEnd != null &&
        now.isAfter(election.nominationStart!) && now.isBefore(election.nominationEnd!);
    final isReview = election.nominationEnd != null && election.votingStart != null &&
        now.isAfter(election.nominationEnd!) && now.isBefore(election.votingStart!);
    final isVote = election.votingStart != null && election.votingEnd != null &&
        now.isAfter(election.votingStart!) && now.isBefore(election.votingEnd!);
    final isComp = election.votingEnd != null && now.isAfter(election.votingEnd!);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Election Timeline Tracker', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
        const SizedBox(height: 12),
        step('1. Nominations Period', election.nominationStart, election.nominationEnd, isNom, isReview || isVote || isComp),
        step('2. Candidate Review & Approval', election.nominationEnd, election.votingStart, isReview, isVote || isComp),
        step('3. Voting Period', election.votingStart, election.votingEnd, isVote, isComp),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(isComp ? Icons.check_circle : Icons.radio_button_unchecked, color: isComp ? Colors.green : Colors.grey, size: 18),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '4. Results Announced', 
                style: TextStyle(
                  fontWeight: FontWeight.bold, 
                  fontSize: 12,
                  color: isComp ? Colors.green : Colors.black87,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// ─── Main Governance Screen ───────────────────────────────────────────────────
class GovernanceScreen extends StatefulWidget {
  const GovernanceScreen({super.key});

  @override
  State<GovernanceScreen> createState() => _GovernanceScreenState();
}

class _GovernanceScreenState extends State<GovernanceScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<Poll> _polls = [];
  List<Election> _elections = [];
  bool _isLoading = true;

  final Set<String> _votedPollIds = {};
  final Set<String> _votedElectionIds = {};

  bool get isAdmin => currentProfile.value.role == UserRole.superUser || currentProfile.value.role == UserRole.committeeMember;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final polls = await GovernanceService.fetchActivePolls();
      final elections = await GovernanceService.fetchElections();
      
      _votedPollIds.clear();
      _votedElectionIds.clear();
      for (var poll in polls) {
        final vote = await GovernanceService.fetchUserPollVote(poll.id, currentProfile.value.id);
        if (vote != null) _votedPollIds.add(poll.id);
      }
      for (var election in elections) {
        final vote = await GovernanceService.fetchUserElectionVote(election.id, currentProfile.value.id);
        if (vote != null) _votedElectionIds.add(election.id);
      }

      if (mounted) {
        setState(() {
          _polls = polls;
          _elections = elections;
        });
      }
    } catch (e) {
      if (mounted) SnackBarUtils.showError(context, 'Failed to load governance data: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<DateTime?> _selectDateTime(BuildContext context, String title, DateTime? initial) async {
    final date = await showDatePicker(
      context: context,
      initialDate: initial ?? DateTime.now(),
      firstDate: DateTime(2025),
      lastDate: DateTime(2030),
      helpText: 'Select $title Date',
    );
    if (date == null) return null;
    
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial ?? DateTime.now()),
      helpText: 'Select $title Time',
    );
    if (time == null) return null;
    
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  void _showCreatePollDialog() {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    
    final List<TextEditingController> optionCtrls = [
      TextEditingController(text: 'Yes'),
      TextEditingController(text: 'No'),
    ];

    bool isPublic = false;
    DateTime? startTime = DateTime.now();
    DateTime? endTime = DateTime.now().add(const Duration(days: 7));
    
    showDialog(
      context: context, 
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          final startStr = startTime != null ? DateFormat('yyyy-MM-dd HH:mm').format(startTime!) : 'Select Start Time';
          final endStr = endTime != null ? DateFormat('yyyy-MM-dd HH:mm').format(endTime!) : 'Select End Time';

          return AlertDialog(
            title: const Text('Create New Poll'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: titleCtrl, 
                    decoration: const InputDecoration(labelText: 'Poll Question', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: descCtrl, 
                    decoration: const InputDecoration(labelText: 'Description (Optional)', border: OutlineInputBorder()),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Options:', style: TextStyle(fontWeight: FontWeight.bold)),
                      TextButton.icon(
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('Add Option'),
                        onPressed: () {
                          setModalState(() {
                            optionCtrls.add(TextEditingController());
                          });
                        },
                      ),
                    ],
                  ),
                  ...List.generate(optionCtrls.length, (index) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8.0),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: optionCtrls[index],
                              decoration: InputDecoration(
                                labelText: 'Option ${index + 1}',
                                border: const OutlineInputBorder(),
                              ),
                            ),
                          ),
                          if (optionCtrls.length > 2)
                            IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () {
                                setModalState(() {
                                  optionCtrls.removeAt(index);
                                });
                              },
                            ),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 12),
                  const Divider(),
                  ListTile(
                    title: const Text('Start Voting Time'),
                    subtitle: Text(startStr),
                    trailing: const Icon(Icons.calendar_today),
                    onTap: () async {
                      final dt = await _selectDateTime(context, 'Start', startTime);
                      if (dt != null) {
                        setModalState(() => startTime = dt);
                      }
                    },
                  ),
                  ListTile(
                    title: const Text('End Voting Time'),
                    subtitle: Text(endStr),
                    trailing: const Icon(Icons.calendar_today),
                    onTap: () async {
                      final dt = await _selectDateTime(context, 'End', endTime);
                      if (dt != null) {
                        setModalState(() => endTime = dt);
                      }
                    },
                  ),
                  const Divider(),
                  SwitchListTile(
                    title: const Text('Public Voters'),
                    subtitle: const Text('Everyone can see who voted for what.'),
                    value: isPublic,
                    onChanged: (v) => setModalState(() => isPublic = v),
                    contentPadding: EdgeInsets.zero,
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              ElevatedButton(
                onPressed: () async {
                  if (titleCtrl.text.isEmpty) {
                    SnackBarUtils.showError(ctx, 'Please enter a poll question');
                    return;
                  }
                  final validOptions = optionCtrls.map((c) => c.text.trim()).where((t) => t.isNotEmpty).toList();
                  if (validOptions.length < 2) {
                    SnackBarUtils.showError(ctx, 'Please enter at least 2 options');
                    return;
                  }
                  
                  final poll = Poll(
                    id: '',
                    title: titleCtrl.text.trim(),
                    description: descCtrl.text.trim(),
                    isPublic: isPublic,
                    startTime: startTime,
                    deadline: endTime,
                    createdAt: DateTime.now(),
                  );
                  
                  try {
                    await GovernanceService.createPoll(poll, validOptions, currentProfile.value.id);
                    if (ctx.mounted) {
                      Navigator.pop(ctx);
                      SnackBarUtils.showSuccess(ctx, 'Poll created successfully!');
                      _loadData();
                    }
                  } catch (e) {
                    if (ctx.mounted) SnackBarUtils.showError(ctx, 'Failed to create poll');
                  }
                },
                child: const Text('Create'),
              ),
            ],
          );
        }
      )
    );
  }

  void _showCreateElectionDialog() {
    final titleCtrl = TextEditingController();
    final posCtrl = TextEditingController();
    
    DateTime? nominationStart = DateTime.now();
    DateTime? nominationEnd = DateTime.now().add(const Duration(days: 3));
    DateTime? votingStart = DateTime.now().add(const Duration(days: 3));
    DateTime? votingEnd = DateTime.now().add(const Duration(days: 7));

    showDialog(
      context: context, 
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          final nomStartStr = nominationStart != null ? DateFormat('yyyy-MM-dd HH:mm').format(nominationStart!) : 'Select Nom Start';
          final nomEndStr = nominationEnd != null ? DateFormat('yyyy-MM-dd HH:mm').format(nominationEnd!) : 'Select Nom End';
          final voteStartStr = votingStart != null ? DateFormat('yyyy-MM-dd HH:mm').format(votingStart!) : 'Select Vote Start';
          final voteEndStr = votingEnd != null ? DateFormat('yyyy-MM-dd HH:mm').format(votingEnd!) : 'Select Vote End';

          return AlertDialog(
            title: const Text('Create New Election'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Election Name (e.g. 2026 Committee)')),
                  TextField(controller: posCtrl, decoration: const InputDecoration(labelText: 'Position (e.g. President)')),
                  const SizedBox(height: 12),
                  const Divider(),
                  const Align(alignment: Alignment.centerLeft, child: Text('Timeline Configuration', style: TextStyle(fontWeight: FontWeight.bold))),
                  ListTile(
                    title: const Text('Nomination Start'),
                    subtitle: Text(nomStartStr),
                    trailing: const Icon(Icons.calendar_today),
                    onTap: () async {
                      final dt = await _selectDateTime(context, 'Nomination Start', nominationStart);
                      if (dt != null) setModalState(() => nominationStart = dt);
                    },
                  ),
                  ListTile(
                    title: const Text('Nomination End'),
                    subtitle: Text(nomEndStr),
                    trailing: const Icon(Icons.calendar_today),
                    onTap: () async {
                      final dt = await _selectDateTime(context, 'Nomination End', nominationEnd);
                      if (dt != null) setModalState(() => nominationEnd = dt);
                    },
                  ),
                  ListTile(
                    title: const Text('Voting Start'),
                    subtitle: Text(voteStartStr),
                    trailing: const Icon(Icons.calendar_today),
                    onTap: () async {
                      final dt = await _selectDateTime(context, 'Voting Start', votingStart);
                      if (dt != null) setModalState(() => votingStart = dt);
                    },
                  ),
                  ListTile(
                    title: const Text('Voting End'),
                    subtitle: Text(voteEndStr),
                    trailing: const Icon(Icons.calendar_today),
                    onTap: () async {
                      final dt = await _selectDateTime(context, 'Voting End', votingEnd);
                      if (dt != null) setModalState(() => votingEnd = dt);
                    },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              ElevatedButton(
                onPressed: () async {
                  if (titleCtrl.text.isEmpty || posCtrl.text.isEmpty) return;
                  
                  final e = Election(
                    id: '',
                    title: titleCtrl.text.trim(),
                    position: posCtrl.text.trim(),
                    nominationStart: nominationStart,
                    nominationEnd: nominationEnd,
                    votingStart: votingStart,
                    votingEnd: votingEnd,
                    status: 'upcoming',
                    createdAt: DateTime.now(),
                  );
                  
                  try {
                    await GovernanceService.createElection(e, currentProfile.value.id);
                    if (ctx.mounted) {
                      Navigator.pop(ctx);
                      SnackBarUtils.showSuccess(ctx, 'Election created successfully!');
                      _loadData();
                    }
                  } catch (err) {
                    if (ctx.mounted) SnackBarUtils.showError(ctx, 'Failed to create election');
                  }
                },
                child: const Text('Create'),
              ),
            ],
          );
        }
      )
    );
  }

  void _showCandidacyDialog(Election election) {
    final manifestoCtrl = TextEditingController();
    
    showDialog(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Apply for Candidacy'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Apply for ${election.position} in ${election.title}.'),
          const SizedBox(height: 16),
          TextField(
            controller: manifestoCtrl,
            maxLines: 4,
            decoration: const InputDecoration(labelText: 'Your Manifesto/Pitch', border: OutlineInputBorder()),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        ElevatedButton(
          onPressed: () async {
            if (manifestoCtrl.text.isEmpty) return;
            try {
              await GovernanceService.applyForCandidacy(
                election.id, 
                currentProfile.value.id, 
                manifestoCtrl.text.trim(), 
                currentProfile.value.imagePath,
              );
              if (ctx.mounted) {
                Navigator.pop(ctx);
                SnackBarUtils.showSuccess(ctx, 'Application submitted! Awaiting admin approval.');
                _loadData();
              }
            } catch (e) {
              if (ctx.mounted) SnackBarUtils.showError(ctx, 'Failed to apply: $e');
            }
          },
          child: const Text('Submit Application'),
        ),
      ],
    ));
  }

  void _showVotersList(Poll poll) async {
    setState(() => _isLoading = true);
    final voters = await GovernanceService.fetchDetailedPollVotes(poll.id);
    setState(() => _isLoading = false);

    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        return Container(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Voters for: ${poll.title}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              Expanded(
                child: voters.isEmpty
                    ? const Center(child: Text('No votes cast yet.'))
                    : ListView.builder(
                        itemCount: voters.length,
                        itemBuilder: (context, index) {
                          final vote = voters[index];
                          final prof = vote['profiles'];
                          final opt = vote['poll_options'];
                          final fName = prof?['first_name'] ?? '';
                          final lName = prof?['last_name'] ?? '';
                          final name = '$fName $lName'.trim().isNotEmpty ? '$fName $lName'.trim() : 'Unknown Member';
                          final batch = prof?['batch'] ?? 'N/A';
                          final choice = opt?['text_value'] ?? 'Unknown';

                          return ListTile(
                            leading: const CircleAvatar(child: Icon(Icons.person)),
                            title: Text(name),
                            subtitle: Text('Batch $batch'),
                            trailing: Chip(label: Text(choice)),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return AmbientTimeBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('Club Governance'),
          backgroundColor: Colors.transparent,
          bottom: TabBar(
            controller: _tabController,
            tabs: const [
              Tab(text: 'Polls'),
              Tab(text: 'Elections'),
            ],
          ),
        ),
        body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                _buildPollsTab(),
                _buildElectionsTab(),
              ],
            ),
        floatingActionButton: isAdmin
            ? FloatingActionButton.extended(
                onPressed: () {
                  if (_tabController.index == 0) {
                    _showCreatePollDialog();
                  } else {
                    _showCreateElectionDialog();
                  }
                },
                icon: const Icon(Icons.add),
                label: Text(_tabController.index == 0 ? 'New Poll' : 'New Election'),
              )
            : null,
      ),
    );
  }

  Widget _buildPollsTab() {
    if (_polls.isEmpty) return const Center(child: Text('No active polls.'));
    final now = DateTime.now();

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _polls.length,
      itemBuilder: (ctx, idx) {
        final poll = _polls[idx];
        final hasVoted = _votedPollIds.contains(poll.id);
        
        final isUpcoming = poll.startTime != null && poll.startTime!.isAfter(now);
        final isClosed = poll.deadline != null && poll.deadline!.isBefore(now);
        final isActive = !isUpcoming && !isClosed;

        String statusLabel = 'ACTIVE';
        Color statusColor = Colors.green;
        if (isUpcoming) {
          statusLabel = 'UPCOMING';
          statusColor = Colors.amber;
        } else if (isClosed) {
          statusLabel = 'CLOSED';
          statusColor = Colors.grey;
        }

        // Map poll options to data map for visual graph
        final Map<String, int> chartData = {};
        for (var opt in poll.options) {
          chartData[opt.textValue] = opt.voteCount;
        }

        return Card(
          margin: const EdgeInsets.only(bottom: 16),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Chip(
                      label: Text(statusLabel, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 10)),
                      backgroundColor: statusColor,
                    ),
                    if (poll.deadline != null)
                      Text(
                        'Ends: ${DateFormat('MM-dd HH:mm').format(poll.deadline!)}',
                        style: const TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(poll.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                if (poll.description != null && poll.description!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(poll.description!),
                ],
                const SizedBox(height: 16),
                
                if (isUpcoming)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8.0),
                    child: Text(
                      'Voting starts at ${DateFormat('yyyy-MM-dd HH:mm').format(poll.startTime!)}',
                      style: const TextStyle(fontStyle: FontStyle.italic, color: Colors.grey),
                    ),
                  )
                else if (isActive && !hasVoted)
                  ...poll.options.map((opt) => Padding(
                    padding: const EdgeInsets.only(bottom: 8.0),
                    child: ElevatedButton(
                      onPressed: () async {
                        try {
                          await GovernanceService.castPollVote(poll.id, opt.id, currentProfile.value.id);
                          setState(() {
                            _votedPollIds.add(poll.id);
                            // Optimistically update count
                            final updatedOptions = List<PollOption>.from(poll.options);
                            final optIdx = updatedOptions.indexWhere((o) => o.id == opt.id);
                            if (optIdx != -1) {
                              updatedOptions[optIdx] = PollOption(
                                id: opt.id, pollId: opt.pollId, textValue: opt.textValue, 
                                voteCount: opt.voteCount + 1,
                              );
                              _polls[idx] = Poll(
                                id: poll.id, title: poll.title, description: poll.description,
                                isPublic: poll.isPublic, startTime: poll.startTime, deadline: poll.deadline, 
                                createdBy: poll.createdBy, createdAt: poll.createdAt, options: updatedOptions,
                              );
                            }
                          });
                          if (mounted) SnackBarUtils.showSuccess(context, 'Vote cast successfully!');
                        } catch (e) {
                          if (mounted) SnackBarUtils.showError(context, 'Failed to cast vote: $e');
                        }
                      },
                      child: Text(opt.textValue),
                    ),
                  ))
                else if (hasVoted)
                  const Text('✅ You have voted on this poll.', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
                
                if (hasVoted || isClosed || isAdmin) ...[
                  const SizedBox(height: 16),
                  const Divider(),
                  const SizedBox(height: 8),
                  const Text('Voting Results Graph:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 12),
                  VoteResultChart(data: chartData),
                ],

                // Admin voter visibility Controls
                if (isAdmin) ...[
                  const SizedBox(height: 12),
                  const Divider(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton.icon(
                        icon: const Icon(Icons.people_outline),
                        label: const Text('View Voters Info'),
                        onPressed: () => _showVotersList(poll),
                      ),
                      Text(
                        poll.isPublic ? 'Public Poll (Visible to all)' : 'Private Poll (Admin Only)',
                        style: const TextStyle(fontSize: 11, color: Colors.grey),
                      ),
                    ],
                  )
                ] else if (poll.isPublic && (hasVoted || isClosed)) ...[
                  const SizedBox(height: 12),
                  const Divider(),
                  TextButton.icon(
                    icon: const Icon(Icons.people_outline),
                    label: const Text('View Voters Info'),
                    onPressed: () => _showVotersList(poll),
                  ),
                ]
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildElectionsTab() {
    if (_elections.isEmpty) return const Center(child: Text('No elections created yet.'));
    final now = DateTime.now();

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _elections.length,
      itemBuilder: (ctx, idx) {
        final el = _elections[idx];
        final hasVoted = _votedElectionIds.contains(el.id);
        
        final isNominating = el.nominationStart != null && el.nominationEnd != null &&
            now.isAfter(el.nominationStart!) && now.isBefore(el.nominationEnd!);
            
        final isVoting = el.votingStart != null && el.votingEnd != null &&
            now.isAfter(el.votingStart!) && now.isBefore(el.votingEnd!);
            
        final isUpcoming = el.nominationStart != null && now.isBefore(el.nominationStart!);
        final isCompleted = el.votingEnd != null && now.isAfter(el.votingEnd!);

        String statusLabel = el.status.toUpperCase();
        Color statusColor = Colors.blue;
        if (isUpcoming) {
          statusLabel = 'UPCOMING';
          statusColor = Colors.amber;
        } else if (isNominating) {
          statusLabel = 'NOMINATIONS OPEN';
          statusColor = Colors.teal;
        } else if (isVoting) {
          statusLabel = 'VOTING LIVE';
          statusColor = Colors.green;
        } else if (isCompleted) {
          statusLabel = 'COMPLETED';
          statusColor = Colors.grey;
        }

        final approvedCandidates = el.candidates.where((c) => c.isApproved).toList();
        final pendingCandidates = el.candidates.where((c) => !c.isApproved).toList();

        // Map candidates to data map for visual graph
        final Map<String, int> chartData = {};
        for (var c in approvedCandidates) {
          chartData[c.name ?? 'Unknown Candidate'] = c.voteCount;
        }

        return Card(
          margin: const EdgeInsets.only(bottom: 16),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Chip(
                      label: Text(statusLabel, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 10)),
                      backgroundColor: statusColor,
                    ),
                    if (el.votingEnd != null)
                      Text(
                        'Ends: ${DateFormat('MM-dd HH:mm').format(el.votingEnd!)}',
                        style: const TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(el.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                Text('Position: ${el.position}', style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold)),
                const SizedBox(height: 16),
                
                // Timeline Configuration Stepper
                ExpansionTile(
                  title: const Text('View Timeline Configuration', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  leading: const Icon(Icons.date_range_outlined, size: 18),
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                      child: ElectionTimelineStepper(election: el),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                if (isUpcoming)
                  Text('Nominations start on ${DateFormat('yyyy-MM-dd HH:mm').format(el.nominationStart!)}')
                else if (isNominating) ...[
                  const Text('Nominations are currently open! Eligible members can apply to run for this position.'),
                  const SizedBox(height: 8),
                  Text('Nomination Deadline: ${DateFormat('yyyy-MM-dd HH:mm').format(el.nominationEnd!)}', style: const TextStyle(color: Colors.grey, fontSize: 12)),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.how_to_reg),
                    label: const Text('Apply for Candidacy'),
                    onPressed: () => _showCandidacyDialog(el),
                  ),
                ],

                if (isVoting || isCompleted) ...[
                  if (hasVoted) 
                    const Padding(
                      padding: EdgeInsets.only(bottom: 16.0),
                      child: Text('✅ You have cast your vote.', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
                    ),
                  if (approvedCandidates.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8.0),
                      child: Text('No candidates were approved for this election.', style: TextStyle(fontStyle: FontStyle.italic)),
                    ),
                  ...approvedCandidates.map((c) {
                    return Card(
                      color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.3),
                      elevation: 0,
                      child: Padding(
                        padding: const EdgeInsets.all(12.0),
                        child: Row(
                          children: [
                            CircleAvatar(
                              backgroundImage: c.photoUrl != null ? NetworkImage(c.photoUrl!) : null,
                              child: c.photoUrl == null ? const Icon(Icons.person) : null,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(c.name ?? 'Unknown', style: const TextStyle(fontWeight: FontWeight.bold)),
                                  Text('Batch ${c.batch}', style: const TextStyle(fontSize: 12)),
                                  const SizedBox(height: 4),
                                  Text('"${c.manifesto}"', style: const TextStyle(fontStyle: FontStyle.italic)),
                                ],
                              ),
                            ),
                            if (isVoting && !hasVoted)
                              ElevatedButton(
                                onPressed: () async {
                                  try {
                                    await GovernanceService.castElectionVote(el.id, c.id, currentProfile.value.id);
                                    setState(() => _votedElectionIds.add(el.id));
                                    if (mounted) SnackBarUtils.showSuccess(context, 'Vote cast successfully!');
                                    _loadData();
                                  } catch (e) {
                                    if (mounted) SnackBarUtils.showError(context, 'Failed to vote: $e');
                                  }
                                },
                                child: const Text('Vote'),
                              ),
                          ],
                        ),
                      ),
                    );
                  }),
                  
                  // Visual Graph of candidate results
                  if (isCompleted || hasVoted || isAdmin) ...[
                    const SizedBox(height: 16),
                    const Divider(),
                    const SizedBox(height: 8),
                    const Text('Election Results Graph:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 12),
                    VoteResultChart(data: chartData),
                  ],
                ],

                // Admin actions panel inside the card
                if (isAdmin) ...[
                  const SizedBox(height: 16),
                  const Divider(),
                  const Text('Admin Controls:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.blue)),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: el.status,
                    decoration: const InputDecoration(labelText: 'Override Status', border: OutlineInputBorder()),
                    items: const [
                      DropdownMenuItem(value: 'upcoming', child: Text('Upcoming')),
                      DropdownMenuItem(value: 'nominating', child: Text('Nominations Open')),
                      DropdownMenuItem(value: 'voting', child: Text('Voting Live')),
                      DropdownMenuItem(value: 'completed', child: Text('Completed')),
                    ],
                    onChanged: (v) async {
                      if (v != null) {
                        await GovernanceService.updateElectionStatus(el.id, v);
                        _loadData();
                      }
                    },
                  ),
                  if (pendingCandidates.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    const Text('Pending Candidate Applications:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                    ...pendingCandidates.map((c) => ListTile(
                      leading: const CircleAvatar(child: Icon(Icons.person_pin)),
                      title: Text(c.name ?? 'Unknown candidate'),
                      subtitle: Text('Pitch: ${c.manifesto}'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.check, color: Colors.green),
                            onPressed: () async {
                              await GovernanceService.approveCandidate(c.id, true);
                              _loadData();
                            },
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, color: Colors.red),
                            onPressed: () async {
                              await GovernanceService.approveCandidate(c.id, false);
                              _loadData();
                            },
                          ),
                        ],
                      ),
                    ))
                  ]
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
