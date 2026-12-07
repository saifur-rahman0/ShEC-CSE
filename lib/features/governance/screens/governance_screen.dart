import 'package:flutter/material.dart';
import 'dart:async';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:ShEC_CSE/features/governance/models/poll_model.dart';
import 'package:ShEC_CSE/features/governance/models/election_model.dart';
import 'package:ShEC_CSE/features/governance/services/governance_service.dart';
import 'package:ShEC_CSE/features/profile/models/profile_state.dart';
import 'package:ShEC_CSE/core/utils/snackbar_utils.dart';
import 'package:ShEC_CSE/features/dashboard/presentation/widgets/ambient_background.dart';
import 'package:ShEC_CSE/features/permissions/services/permissions_service.dart';
import 'package:ShEC_CSE/core/widgets/reverse_countdown_widget.dart';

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
                  Text('Starts: ${fmt.format(start)}', style: const TextStyle(fontSize: 10, color: Colors.grey))
                else if (end != null)
                  Text('Deadline: ${fmt.format(end)}', style: const TextStyle(fontSize: 10, color: Colors.grey)),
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
    final isVotingUpcoming = election.nominationEnd != null && election.votingStart != null &&
        now.isAfter(election.nominationEnd!) && now.isBefore(election.votingStart!);
    final isVoting = election.votingStart != null && election.votingEnd != null &&
        now.isAfter(election.votingStart!) && now.isBefore(election.votingEnd!);
    final isComp = election.votingEnd != null && now.isAfter(election.votingEnd!);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Election Timeline Tracker', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
        const SizedBox(height: 12),
        step('1. Preparing', null, election.nominationStart, isUpcoming, isNom || isVotingUpcoming || isVoting || isComp),
        step('2. Nominations Open', election.nominationStart, election.nominationEnd, isNom, isVotingUpcoming || isVoting || isComp),
        step('3. Campaigning / Review', election.nominationEnd, election.votingStart, isVotingUpcoming, isVoting || isComp),
        step('4. Voting Open', election.votingStart, election.votingEnd, isVoting, isComp),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(isComp ? Icons.check_circle : Icons.radio_button_unchecked, color: isComp ? Colors.green : Colors.grey, size: 18),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '5. Completed & Results', 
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
  final int initialTabIndex;
  const GovernanceScreen({super.key, this.initialTabIndex = 0});

  @override
  State<GovernanceScreen> createState() => _GovernanceScreenState();
}

class _GovernanceScreenState extends State<GovernanceScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<Poll> _polls = [];
  List<Election> _elections = [];
  bool _isLoading = true;
  Timer? _refreshTimer;

  final Set<String> _votedPollIds = {};
  final Set<String> _votedElectionIds = {};
  final Set<String> _endorsedCandidateIds = {};
  int _totalEligibleVoters = 0;

  bool get isAdmin => currentProfile.value.role == UserRole.superUser || 
      (currentProfile.value.role == UserRole.committeeMember && (PermissionsService.currentPermissions.value?.canManageGovernance ?? false));

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this, initialIndex: widget.initialTabIndex);
    _loadData();
    
    // Auto-update countdowns and active status badges dynamically every 15 seconds
    _refreshTimer = Timer.periodic(const Duration(seconds: 15), (timer) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final polls = await GovernanceService.fetchActivePolls();
      final elections = await GovernanceService.fetchElections();
      final eligibleCount = await GovernanceService.fetchTotalApprovedVoterCount();
      
      _votedPollIds.clear();
      _votedElectionIds.clear();
      for (var poll in polls) {
        final vote = await GovernanceService.fetchUserPollVote(poll.id, currentProfile.value.id);
        if (vote != null) _votedPollIds.add(poll.id);
      }
      for (var election in elections) {
        final votes = await GovernanceService.fetchUserElectionVotes(election.id, currentProfile.value.id);
        if (votes.isNotEmpty) _votedElectionIds.add(election.id);
      }
      final endorsements = await GovernanceService.fetchUserEndorsements(currentProfile.value.id);
      _endorsedCandidateIds.addAll(endorsements);

      if (mounted) {
        setState(() {
          _polls = polls;
          _elections = elections;
          _totalEligibleVoters = eligibleCount;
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

  void _showCreateElectionDialog({Election? existingElection}) async {
    final titleCtrl = TextEditingController();
    
    final List<Map<String, dynamic>> selectedPositions = [];
    DateTime? nominationStart = DateTime.now();
    DateTime? nominationEnd = DateTime.now().add(const Duration(days: 3));
    DateTime? votingStart = DateTime.now().add(const Duration(days: 5));
    DateTime? votingEnd = DateTime.now().add(const Duration(days: 7));
    String? errorMessage;

    const List<String> designations = [
      'President',
      'Vice President',
      'General Secretary',
      'Joint Secretary',
      'Treasurer',
      'Press Secretary',
      'Executive Member',
      'Member'
    ];

    if (existingElection != null) {
      titleCtrl.text = existingElection.title;
      nominationStart = existingElection.nominationStart;
      nominationEnd = existingElection.nominationEnd;
      votingStart = existingElection.votingStart;
      votingEnd = existingElection.votingEnd;
      
      for (var p in existingElection.positions) {
        final List<Map<String, dynamic>> cands = p.candidates.map((c) => {
          'id': c.id,
          'candidate_id': c.candidateId,
          'name': c.name ?? 'Unknown',
          'manifesto': c.manifesto,
          'pledges': c.pledges,
          'photo_url': c.photoUrl,
          'is_approved': c.isApproved,
        }).toList();
        
        selectedPositions.add({
          'id': p.id,
          'title': p.title,
          'candidates': cands,
        });
      }
    } else {
      selectedPositions.addAll([
        { 'title': 'President', 'candidates': <Map<String, dynamic>>[] },
        { 'title': 'Vice President', 'candidates': <Map<String, dynamic>>[] },
        { 'title': 'General Secretary', 'candidates': <Map<String, dynamic>>[] },
      ]);
    }

    showDialog(
      context: context, 
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          final nomStartStr = nominationStart != null ? DateFormat('yyyy-MM-dd HH:mm').format(nominationStart!) : 'Select Nomination Start';
          final nomEndStr = nominationEnd != null ? DateFormat('yyyy-MM-dd HH:mm').format(nominationEnd!) : 'Select Nomination End';
          final voteStartStr = votingStart != null ? DateFormat('yyyy-MM-dd HH:mm').format(votingStart!) : 'Select Voting Start';
          final voteEndStr = votingEnd != null ? DateFormat('yyyy-MM-dd HH:mm').format(votingEnd!) : 'Select Voting End';

          return AlertDialog(
            insetPadding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 24.0),
            title: Text(existingElection == null ? 'Create New Nomination Call' : 'Edit Nomination Call'),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (errorMessage != null) ...[
                      Container(
                        padding: const EdgeInsets.all(8.0),
                        margin: const EdgeInsets.only(bottom: 12.0),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(6.0),
                          border: Border.all(color: Colors.red.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.error_outline, color: Colors.red.shade700, size: 18),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                errorMessage!,
                                style: TextStyle(color: Colors.red.shade900, fontSize: 12, fontWeight: FontWeight.w500),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    TextField(
                      controller: titleCtrl, 
                      decoration: const InputDecoration(
                        labelText: 'Nomination Name (e.g. 2026 Committee)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    
                    const Divider(),
                    const Align(
                      alignment: Alignment.centerLeft, 
                      child: Text('Timeline Configuration', style: TextStyle(fontWeight: FontWeight.bold))
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Nomination Start'),
                      subtitle: Text(nomStartStr),
                      trailing: const Icon(Icons.calendar_today),
                      onTap: () async {
                        final dt = await _selectDateTime(context, 'Nomination Start', nominationStart);
                        if (dt != null) setModalState(() => nominationStart = dt);
                      },
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Nomination End'),
                      subtitle: Text(nomEndStr),
                      trailing: const Icon(Icons.calendar_today),
                      onTap: () async {
                        final dt = await _selectDateTime(context, 'Nomination End', nominationEnd);
                        if (dt != null) setModalState(() => nominationEnd = dt);
                      },
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Voting Start'),
                      subtitle: Text(voteStartStr),
                      trailing: const Icon(Icons.calendar_today),
                      onTap: () async {
                        final dt = await _selectDateTime(context, 'Voting Start', votingStart);
                        if (dt != null) setModalState(() => votingStart = dt);
                      },
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Voting End'),
                      subtitle: Text(voteEndStr),
                      trailing: const Icon(Icons.calendar_today),
                      onTap: () async {
                        final dt = await _selectDateTime(context, 'Voting End', votingEnd);
                        if (dt != null) setModalState(() => votingEnd = dt);
                      },
                    ),
                    
                    const Divider(),
                    const SizedBox(height: 8),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Positions Needed', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    ),
                    const SizedBox(height: 12),
                    
                    ...List.generate(selectedPositions.length, (idx) {
                      final pos = selectedPositions[idx];
                      
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        color: Colors.grey.shade50,
                        shape: RoundedRectangleBorder(
                          side: BorderSide(color: Colors.grey.shade300),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(10.0),
                          child: Row(
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  isExpanded: true,
                                  value: designations.contains(pos['title']) ? pos['title'] : designations.first,
                                  decoration: const InputDecoration(labelText: 'Position Designation', isDense: true),
                                  style: const TextStyle(fontSize: 14, color: Colors.black),
                                  items: designations.map((d) => DropdownMenuItem(value: d, child: Text(d, style: const TextStyle(fontSize: 14)))).toList(),
                                  onChanged: (v) {
                                    if (v != null) {
                                      setModalState(() {
                                        pos['title'] = v;
                                      });
                                    }
                                  },
                                ),
                              ),
                              const SizedBox(width: 8),
                              IconButton(
                                icon: const Icon(Icons.delete, color: Colors.red, size: 20),
                                onPressed: () {
                                  setModalState(() {
                                    selectedPositions.removeAt(idx);
                                  });
                                },
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                    
                    const SizedBox(height: 8),
                    ElevatedButton.icon(
                      onPressed: () {
                        setModalState(() {
                          selectedPositions.add({
                            'title': designations.first,
                            'candidates': <Map<String, dynamic>>[],
                          });
                        });
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('Add Position'),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              ElevatedButton(
                onPressed: () async {
                  if (titleCtrl.text.isEmpty || selectedPositions.isEmpty) {
                    setModalState(() {
                      errorMessage = 'Please enter a title and add at least one position';
                    });
                    return;
                  }
                  
                  final e = Election(
                    id: existingElection?.id ?? '',
                    title: titleCtrl.text.trim(),
                    nominationStart: nominationStart,
                    nominationEnd: nominationEnd,
                    votingStart: votingStart,
                    votingEnd: votingEnd,
                    status: existingElection?.status ?? 'upcoming',
                    createdAt: existingElection?.createdAt ?? DateTime.now(),
                  );
                  
                  try {
                    if (existingElection == null) {
                      await GovernanceService.createElectionWithCandidates(e, currentProfile.value.id, selectedPositions);
                      if (ctx.mounted) {
                        Navigator.pop(ctx);
                        SnackBarUtils.showSuccess(context, 'Nomination call created successfully!');
                      }
                    } else {
                      await GovernanceService.updateElectionWithCandidates(existingElection.id, e, selectedPositions);
                      if (ctx.mounted) {
                        Navigator.pop(ctx);
                        SnackBarUtils.showSuccess(context, 'Nomination call updated successfully!');
                      }
                    }
                    _loadData();
                  } catch (err) {
                    setModalState(() {
                      errorMessage = 'Failed to save nomination call: $err';
                    });
                  }
                },
                child: Text(existingElection == null ? 'Create' : 'Save'),
              ),
            ],
          );
        }
      )
    );
  }

  void _showCandidacyDialog(Election election) {
    final manifestoCtrl = TextEditingController();
    final List<TextEditingController> pledgeCtrls = [
      TextEditingController(),
      TextEditingController(),
      TextEditingController(),
    ];
    String? selectedPositionId;
    if (election.positions.isNotEmpty) {
      selectedPositionId = election.positions.first.id;
    }
    
    showDialog(
      context: context, 
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          return AlertDialog(
            insetPadding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 24.0),
            title: const Text('Apply for Candidacy'),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Apply for ${election.title}. Nominate yourself for a specific position and share your campaign platform.',
                      style: const TextStyle(fontSize: 13, color: Colors.grey),
                    ),
                    const SizedBox(height: 16),
                    if (election.positions.isNotEmpty)
                      DropdownButtonFormField<String>(
                        value: selectedPositionId,
                        decoration: const InputDecoration(labelText: 'Select Position', border: OutlineInputBorder()),
                        items: election.positions.map((p) => DropdownMenuItem(value: p.id, child: Text(p.title))).toList(),
                        onChanged: (v) {
                          setModalState(() {
                            selectedPositionId = v;
                          });
                        },
                      ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: manifestoCtrl,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Your Manifesto/Pitch',
                        hintText: 'Describe your vision, qualifications, and why members should vote for you...',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Campaign Pledges (Max 3 Key Goals):',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    const SizedBox(height: 8),
                    ...List.generate(3, (index) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8.0),
                        child: TextField(
                          controller: pledgeCtrls[index],
                          decoration: InputDecoration(
                            labelText: 'Pledge #${index + 1}',
                            hintText: 'e.g. ${index == 0 ? "Organize 2 major department programming contests" : index == 1 ? "Acquire new hardware resources for program club" : "Host monthly developer networking seminars"}',
                            isDense: true,
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              ElevatedButton(
                onPressed: () async {
                  if (manifestoCtrl.text.isEmpty || selectedPositionId == null) {
                    SnackBarUtils.showError(ctx, 'Please select a position and enter your manifesto.');
                    return;
                  }

                  final pledges = pledgeCtrls
                      .map((c) => c.text.trim())
                      .where((text) => text.isNotEmpty)
                      .toList();

                  try {
                    await GovernanceService.applyForCandidacy(
                      positionId: selectedPositionId!, 
                      userId: currentProfile.value.id, 
                      manifesto: manifestoCtrl.text.trim(), 
                      pledges: pledges,
                      photoUrl: currentProfile.value.imagePath,
                    );
                    if (ctx.mounted) {
                      Navigator.pop(ctx);
                      SnackBarUtils.showSuccess(ctx, 'Nomination submitted! Awaiting admin approval.');
                      _loadData();
                    }
                  } catch (e) {
                    if (ctx.mounted) SnackBarUtils.showError(ctx, 'Failed to apply: $e');
                  }
                },
                child: const Text('Apply'),
              ),
            ],
          );
        }
      )
    );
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

  void _confirmDeletePoll(String pollId) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Poll'),
        content: const Text('Are you sure you want to delete this poll? This action cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              try {
                await GovernanceService.deletePoll(pollId);
                if (ctx.mounted) {
                  Navigator.pop(ctx);
                  SnackBarUtils.showSuccess(ctx, 'Poll deleted successfully');
                  _loadData();
                }
              } catch (e) {
                if (ctx.mounted) SnackBarUtils.showError(ctx, 'Failed to delete poll');
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteElection(String electionId) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Election'),
        content: const Text('Are you sure you want to delete this election? All positions, candidates, and votes will be permanently deleted.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              try {
                await GovernanceService.deleteElection(electionId);
                if (ctx.mounted) {
                  Navigator.pop(ctx);
                  SnackBarUtils.showSuccess(ctx, 'Election deleted successfully');
                  _loadData();
                }
              } catch (e) {
                if (ctx.mounted) SnackBarUtils.showError(ctx, 'Failed to delete election');
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _showEditPollDialog(Poll poll) {
    final titleCtrl = TextEditingController(text: poll.title);
    final descCtrl = TextEditingController(text: poll.description);
    bool isPublic = poll.isPublic;
    DateTime? startTime = poll.startTime;
    DateTime? endTime = poll.deadline;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          final startStr = startTime != null ? DateFormat('yyyy-MM-dd HH:mm').format(startTime!) : 'Select Start Time';
          final endStr = endTime != null ? DateFormat('yyyy-MM-dd HH:mm').format(endTime!) : 'Select End Time';

          return AlertDialog(
            title: const Text('Edit Poll'),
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

                  final updatedPoll = Poll(
                    id: poll.id,
                    title: titleCtrl.text.trim(),
                    description: descCtrl.text.trim(),
                    isPublic: isPublic,
                    startTime: startTime,
                    deadline: endTime,
                    createdAt: poll.createdAt,
                  );

                  try {
                    await GovernanceService.updatePoll(updatedPoll);
                    if (ctx.mounted) {
                      Navigator.pop(ctx);
                      SnackBarUtils.showSuccess(ctx, 'Poll updated successfully!');
                      _loadData();
                    }
                  } catch (e) {
                    if (ctx.mounted) SnackBarUtils.showError(ctx, 'Failed to update poll');
                  }
                },
                child: const Text('Save'),
              ),
            ],
          );
        },
      ),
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
    if (_polls.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadData,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 100),
            Center(child: Text('No active polls.')),
          ],
        ),
      );
    }
    final now = DateTime.now();

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView.builder(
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
                      if (poll.deadline != null && isActive)
                        ReverseCountdownWidget(
                          targetDate: poll.deadline!,
                          color: Colors.green,
                          onFinished: () => _loadData(),
                        )
                      else if (poll.deadline != null && isClosed)
                        Text(
                          'Ended: ${DateFormat('MM-dd HH:mm').format(poll.deadline!)}',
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
                            HapticFeedback.lightImpact();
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
                        Row(
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit, color: Colors.blue, size: 20),
                              tooltip: 'Edit Poll',
                              onPressed: () => _showEditPollDialog(poll),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red, size: 20),
                              tooltip: 'Delete Poll',
                              onPressed: () => _confirmDeletePoll(poll.id),
                            ),
                          ],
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
      ),
    );
  }

  Widget _buildElectionsTab() {
    if (_elections.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadData,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 100),
            Center(child: Text('No elections created yet.')),
          ],
        ),
      );
    }
    final now = DateTime.now();

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _elections.length,
        itemBuilder: (ctx, idx) {
          final el = _elections[idx];
          final isUpcoming = el.nominationStart != null && now.isBefore(el.nominationStart!);
          final isNominating = el.nominationStart != null && el.nominationEnd != null &&
              now.isAfter(el.nominationStart!) && now.isBefore(el.nominationEnd!);
          final isCompleted = el.nominationEnd != null && now.isAfter(el.nominationEnd!);

          String statusLabel = el.status.toUpperCase();
          Color statusColor = Colors.blue;
          if (isUpcoming) {
            statusLabel = 'UPCOMING';
            statusColor = Colors.grey;
          } else if (isNominating) {
            statusLabel = 'NOMINATIONS OPEN';
            statusColor = Colors.orange;
          } else if (isCompleted) {
            statusLabel = 'COMPLETED';
            statusColor = Colors.blueGrey;
          }

          final List<ElectionCandidate> allPending = [];
          for (var p in el.positions) {
            allPending.addAll(p.candidates.where((c) => !c.isApproved));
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
                      if (el.nominationEnd != null && isNominating)
                        ReverseCountdownWidget(
                          targetDate: el.nominationEnd!,
                          color: Colors.orange,
                          onFinished: () => _loadData(),
                        )
                      else if (el.votingEnd != null && (isUpcoming || isCompleted))
                        Text(
                          'Ends: ${DateFormat('MM-dd HH:mm').format(el.votingEnd!)}',
                          style: const TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(el.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  Text('${el.positions.length} Positions Available', style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold)),
                  Builder(builder: (context) {
                    final turnout = GovernanceService.computeElectionTurnout(el, _totalEligibleVoters);
                    if (turnout.votersCast == 0 && _totalEligibleVoters == 0) {
                      return const SizedBox.shrink();
                    }
                    final pctText = turnout.percentage.toStringAsFixed(1);
                    return Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Voter Turnout',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
                                ),
                              ),
                              Text(
                                _totalEligibleVoters > 0
                                    ? '${turnout.votersCast} / $_totalEligibleVoters voted ($pctText%)'
                                    : '${turnout.votersCast} ballots cast',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: _totalEligibleVoters > 0 ? (turnout.percentage / 100).clamp(0.0, 1.0) : 0.0,
                              minHeight: 6,
                              backgroundColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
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

                  // Dynamic Timeline Status Message
                  if (isUpcoming && el.nominationStart != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12.0),
                      child: Text(
                        'Nominations open on: ${DateFormat('yyyy-MM-dd HH:mm').format(el.nominationStart!)}',
                        style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blueGrey, fontSize: 13),
                      ),
                    )
                  else if (isNominating && el.nominationEnd != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12.0),
                      child: Text(
                        'Nominations are active! Submissions close on: ${DateFormat('yyyy-MM-dd HH:mm').format(el.nominationEnd!)}',
                        style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.orange, fontSize: 13),
                      ),
                    )
                  else if (isCompleted && el.nominationEnd != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12.0),
                      child: Text(
                        'Nominations closed on: ${DateFormat('yyyy-MM-dd HH:mm').format(el.nominationEnd!)}',
                        style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blueGrey, fontSize: 13),
                      ),
                    ),

                  // Apply for Nomination / Candidacy Action Button
                  if (isNominating) ...[
                    Builder(builder: (ctx) {
                      final hasApplied = el.positions.any((p) => p.candidates.any((c) => c.candidateId == currentProfile.value.id));
                      if (hasApplied) {
                        return const Card(
                          color: Colors.blueGrey,
                          margin: EdgeInsets.only(bottom: 16),
                          child: Padding(
                            padding: EdgeInsets.all(10.0),
                            child: Row(
                              children: [
                                Icon(Icons.check_circle_outline, color: Colors.white),
                                SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'You have successfully nominated yourself for this election. Awaiting admin approval.',
                                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 16.0),
                        child: ElevatedButton.icon(
                          icon: const Icon(Icons.assignment_ind),
                          label: const Text('Apply for Nomination'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.orange.shade800,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          onPressed: () => _showCandidacyDialog(el),
                        ),
                      );
                    }),
                  ],

                  // Render Candidates List by Position
                  if (!isUpcoming) ...[
                    const Text('Election Candidates:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 8),
                    ...el.positions.map((p) {
                      final approved = p.candidates.where((c) => c.isApproved).toList();
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(p.title, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue, fontSize: 13)),
                            const SizedBox(height: 6),
                            if (approved.isEmpty)
                              const Text('No candidates nominated yet.', style: TextStyle(fontStyle: FontStyle.italic, fontSize: 12, color: Colors.grey))
                            else
                              ...approved.map((c) {
                                final isEndorsed = _endorsedCandidateIds.contains(c.id);
                                return Card(
                                  margin: const EdgeInsets.symmetric(vertical: 4),
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    side: BorderSide(color: Colors.grey.shade300),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(10.0),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            CircleAvatar(
                                              radius: 16,
                                              backgroundImage: c.photoUrl != null ? NetworkImage(c.photoUrl!) : null,
                                              child: c.photoUrl == null ? const Icon(Icons.person, size: 16) : null,
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(c.name ?? 'Unknown', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                                  Text('Batch ${c.batch ?? "N/A"}', style: const TextStyle(fontSize: 10, color: Colors.grey)),
                                                ],
                                              ),
                                            ),
                                            
                                            // Endorsement Button Action
                                            if (isNominating) ...[
                                              Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  IconButton(
                                                    icon: Icon(
                                                      isEndorsed ? Icons.thumb_up : Icons.thumb_up_alt_outlined,
                                                      color: isEndorsed ? Colors.blue : Colors.grey,
                                                      size: 18,
                                                    ),
                                                    padding: EdgeInsets.zero,
                                                    constraints: const BoxConstraints(),
                                                    onPressed: () async {
                                                      try {
                                                        if (isEndorsed) {
                                                          await GovernanceService.removeEndorsement(c.id, currentProfile.value.id);
                                                        } else {
                                                          await GovernanceService.endorseCandidate(c.id, currentProfile.value.id);
                                                        }
                                                        _loadData();
                                                      } catch (e) {
                                                        if (mounted) SnackBarUtils.showError(context, 'Error updating endorsement');
                                                      }
                                                    },
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    '${c.endorsementCount} ${c.endorsementCount == 1 ? "endorsement" : "endorsements"}',
                                                    style: const TextStyle(fontSize: 9, color: Colors.grey, fontWeight: FontWeight.bold),
                                                  ),
                                                ],
                                              ),
                                            ] else ...[
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(4)),
                                                child: Text(
                                                  '👍 ${c.endorsementCount}',
                                                  style: TextStyle(color: Colors.blue.shade700, fontSize: 10, fontWeight: FontWeight.bold),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                        if (c.manifesto.isNotEmpty) ...[
                                          const SizedBox(height: 8),
                                          Text(
                                            'manifesto: "${c.manifesto}"',
                                            style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: Colors.black87),
                                          ),
                                        ],
                                        if (c.pledges.isNotEmpty) ...[
                                          const SizedBox(height: 8),
                                          const Text('Campaign Pledges:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 10, color: Colors.blueGrey)),
                                          const SizedBox(height: 4),
                                          ...c.pledges.map((p) => Padding(
                                            padding: const EdgeInsets.only(left: 4.0, bottom: 2.0),
                                            child: Row(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                const Text('• ', style: TextStyle(fontSize: 11)),
                                                Expanded(
                                                  child: Text(p, style: const TextStyle(fontSize: 11)),
                                                ),
                                              ],
                                            ),
                                          )),
                                        ],
                                      ],
                                    ),
                                  ),
                                );
                              }),
                          ],
                        ),
                      );
                    }),
                  ],

                  if (isCompleted) ...[
                    const SizedBox(height: 16),
                    const Divider(),
                    const SizedBox(height: 8),
                    const Text('Appointed Officers:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.green)),
                    const SizedBox(height: 12),
                    ...el.positions.map((p) {
                      final appointed = p.candidates.where((c) => c.isApproved).toList();
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(p.title, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue)),
                            const SizedBox(height: 4),
                            if (appointed.isEmpty)
                              const Text('No candidates appointed/approved for this position.', style: TextStyle(fontStyle: FontStyle.italic, fontSize: 12, color: Colors.grey))
                            else
                              ...appointed.map((c) => Padding(
                                padding: const EdgeInsets.only(top: 4.0),
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 12,
                                      backgroundImage: c.photoUrl != null ? NetworkImage(c.photoUrl!) : null,
                                      child: c.photoUrl == null ? const Icon(Icons.person, size: 12) : null,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(c.name ?? 'Unknown', style: const TextStyle(fontWeight: FontWeight.bold)),
                                    const SizedBox(width: 4),
                                    Text('(Batch ${c.batch ?? "N/A"})', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                                  ],
                                ),
                              )),
                          ],
                        ),
                      );
                    }),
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
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        TextButton.icon(
                          onPressed: () => _showCreateElectionDialog(existingElection: el),
                          icon: const Icon(Icons.edit, color: Colors.blue),
                          label: const Text('Edit Election', style: TextStyle(color: Colors.blue)),
                        ),
                        TextButton.icon(
                          onPressed: () => _confirmDeleteElection(el.id),
                          icon: const Icon(Icons.delete, color: Colors.red),
                          label: const Text('Delete Election', style: TextStyle(color: Colors.red)),
                        ),
                      ],
                    ),
                    if (allPending.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      const Text('Pending Candidate Applications:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                      ...allPending.map((c) {
                        final pos = el.positions.firstWhere((p) => p.id == c.positionId);
                        return Card(
                          margin: const EdgeInsets.only(top: 8),
                          color: Colors.amber.shade50,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          child: Padding(
                            padding: const EdgeInsets.all(10.0),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CircleAvatar(
                                  radius: 16,
                                  backgroundImage: c.photoUrl != null ? NetworkImage(c.photoUrl!) : null,
                                  child: c.photoUrl == null ? const Icon(Icons.person, size: 16) : null,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${c.name ?? 'Unknown'} running for ${pos.title}',
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                      ),
                                      const SizedBox(height: 4),
                                      Text('Pitch: "${c.manifesto}"', style: const TextStyle(fontSize: 12)),
                                      if (c.pledges.isNotEmpty) ...[
                                        const SizedBox(height: 6),
                                        const Text('Pledges:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 10, color: Colors.blueGrey)),
                                        const SizedBox(height: 2),
                                        ...c.pledges.map((p) => Text('• $p', style: const TextStyle(fontSize: 11))),
                                      ],
                                      const SizedBox(height: 6),
                                      Text(
                                        'Endorsements Count: ${c.endorsementCount}',
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.blue),
                                      ),
                                    ],
                                  ),
                                ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.check_circle, color: Colors.green, size: 24),
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(),
                                      onPressed: () async {
                                        await GovernanceService.approveCandidate(c.id, true);
                                        _loadData();
                                      },
                                    ),
                                    const SizedBox(width: 8),
                                    IconButton(
                                      icon: const Icon(Icons.cancel, color: Colors.red, size: 24),
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(),
                                      onPressed: () async {
                                        // Reject candidate
                                        await GovernanceService.approveCandidate(c.id, false);
                                        _loadData();
                                      },
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      })
                    ]
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
