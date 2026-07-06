import 'package:flutter/material.dart';
import 'dart:async';
import 'package:intl/intl.dart';
import 'package:ShEC_CSE/features/governance/models/poll_model.dart';
import 'package:ShEC_CSE/features/governance/models/election_model.dart';
import 'package:ShEC_CSE/features/governance/services/governance_service.dart';
import 'package:ShEC_CSE/features/governance/screens/election_ballot_screen.dart';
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

    final isUpcoming = election.votingStart != null && now.isBefore(election.votingStart!);
    final isVote = election.votingStart != null && election.votingEnd != null &&
        now.isAfter(election.votingStart!) && now.isBefore(election.votingEnd!);
    final isComp = election.votingEnd != null && now.isAfter(election.votingEnd!);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Election Timeline Tracker', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
        const SizedBox(height: 12),
        step('1. Setup & Preparing', null, election.votingStart, isUpcoming, isVote || isComp),
        step('2. Voting Period', election.votingStart, election.votingEnd, isVote, isComp),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(isComp ? Icons.check_circle : Icons.radio_button_unchecked, color: isComp ? Colors.green : Colors.grey, size: 18),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '3. Results Announced', 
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
  List<Map<String, dynamic>> _eligibleCandidates = [];
  bool _isLoading = true;
  Timer? _refreshTimer;

  final Set<String> _votedPollIds = {};
  final Set<String> _votedElectionIds = {};

  bool get isAdmin => currentProfile.value.role == UserRole.superUser || currentProfile.value.role == UserRole.committeeMember;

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
      final candidates = await GovernanceService.fetchEligibleCandidates();
      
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

      if (mounted) {
        setState(() {
          _polls = polls;
          _elections = elections;
          _eligibleCandidates = candidates;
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
    if (_eligibleCandidates.isEmpty) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => const Center(child: CircularProgressIndicator()),
      );
      try {
        _eligibleCandidates = await GovernanceService.fetchEligibleCandidates();
      } catch (e) {
        debugPrint('Error loading candidates: $e');
      }
      if (mounted) Navigator.pop(context);
    }

    final titleCtrl = TextEditingController();
    
    final List<Map<String, dynamic>> selectedPositions = [];
    DateTime? votingStart = DateTime.now();
    DateTime? votingEnd = DateTime.now().add(const Duration(days: 4));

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
      votingStart = existingElection.votingStart;
      votingEnd = existingElection.votingEnd;
      
      for (var p in existingElection.positions) {
        final List<Map<String, dynamic>> cands = p.candidates.map((c) => {
          'candidate_id': c.candidateId,
          'name': c.name ?? 'Unknown',
          'manifesto': c.manifesto,
          'photo_url': c.photoUrl,
        }).toList();
        
        selectedPositions.add({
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
          final voteStartStr = votingStart != null ? DateFormat('yyyy-MM-dd HH:mm').format(votingStart!) : 'Select Vote Start';
          final voteEndStr = votingEnd != null ? DateFormat('yyyy-MM-dd HH:mm').format(votingEnd!) : 'Select Vote End';

          return AlertDialog(
            insetPadding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 24.0),
            title: Text(existingElection == null ? 'Create New Election' : 'Edit Election'),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: titleCtrl, 
                      decoration: const InputDecoration(
                        labelText: 'Election Name (e.g. 2026 Committee)',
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
                      child: Text('Positions & Candidates', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    ),
                    const SizedBox(height: 12),
                    
                    ...List.generate(selectedPositions.length, (idx) {
                      final pos = selectedPositions[idx];
                      final posCandidates = List<Map<String, dynamic>>.from(pos['candidates']);
                      
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        color: Colors.grey.shade50,
                        shape: RoundedRectangleBorder(
                          side: BorderSide(color: Colors.grey.shade300),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(10.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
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
                              const SizedBox(height: 12),
                              const Text('Nominated Candidates:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                              const SizedBox(height: 6),
                              
                              if (posCandidates.isEmpty)
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 8.0),
                                  child: Text('No candidates added yet', style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: Colors.grey)),
                                )
                              else
                                ...posCandidates.asMap().entries.map((candidateEntry) {
                                  final cIdx = candidateEntry.key;
                                  final cand = candidateEntry.value;
                                  return Card(
                                    margin: const EdgeInsets.only(bottom: 6),
                                    color: Colors.white,
                                    child: Padding(
                                      padding: const EdgeInsets.all(8.0),
                                      child: Row(
                                        children: [
                                          CircleAvatar(
                                            radius: 14,
                                            backgroundImage: cand['photo_url'] != null ? NetworkImage(cand['photo_url']) : null,
                                            child: cand['photo_url'] == null ? const Icon(Icons.person, size: 14) : null,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(cand['name'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                                TextField(
                                                  decoration: const InputDecoration(
                                                    hintText: 'Enter manifesto (optional)', 
                                                    isDense: true,
                                                    hintStyle: TextStyle(fontSize: 11),
                                                    contentPadding: EdgeInsets.symmetric(vertical: 4),
                                                  ),
                                                  controller: TextEditingController(text: cand['manifesto'])..selection = TextSelection.fromPosition(TextPosition(offset: (cand['manifesto'] as String).length)),
                                                  style: const TextStyle(fontSize: 12),
                                                  onChanged: (val) {
                                                    cand['manifesto'] = val;
                                                  },
                                                ),
                                              ],
                                            ),
                                          ),
                                          IconButton(
                                            padding: EdgeInsets.zero,
                                            constraints: const BoxConstraints(),
                                            icon: const Icon(Icons.remove_circle_outline, color: Colors.redAccent, size: 20),
                                            onPressed: () {
                                              setModalState(() {
                                                posCandidates.removeAt(cIdx);
                                                pos['candidates'] = posCandidates;
                                              });
                                            },
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                }),
                              
                              const SizedBox(height: 6),
                              Center(
                                child: TextButton.icon(
                                  icon: const Icon(Icons.person_add, size: 16),
                                  label: const Text('Add Candidate', style: TextStyle(fontSize: 12)),
                                  onPressed: () {
                                    showDialog(
                                      context: context,
                                      builder: (selectCtx) {
                                        return AlertDialog(
                                          title: const Text('Select Candidate'),
                                          content: SizedBox(
                                            width: double.maxFinite,
                                            height: 300,
                                            child: _eligibleCandidates.isEmpty
                                                ? const Center(child: Text('No eligible members found.'))
                                                : ListView.builder(
                                                    itemCount: _eligibleCandidates.length,
                                                    itemBuilder: (sc, cIdx) {
                                                      final profile = _eligibleCandidates[cIdx];
                                                      final fName = profile['first_name'] ?? '';
                                                      final lName = profile['last_name'] ?? '';
                                                      final name = '$fName $lName'.trim();
                                                      final batch = profile['batch'] ?? 'N/A';
                                                      final photoUrl = profile['profile_pic'];
                                                      
                                                      return ListTile(
                                                        leading: CircleAvatar(
                                                          backgroundImage: photoUrl != null ? NetworkImage(photoUrl) : null,
                                                          child: photoUrl == null ? const Icon(Icons.person) : null,
                                                        ),
                                                        title: Text(name),
                                                        subtitle: Text('Batch $batch'),
                                                        onTap: () {
                                                          setModalState(() {
                                                            final exists = posCandidates.any((c) => c['candidate_id'] == profile['id']);
                                                            if (!exists) {
                                                              posCandidates.add({
                                                                'candidate_id': profile['id'],
                                                                'name': name,
                                                                'manifesto': '',
                                                                'photo_url': photoUrl,
                                                              });
                                                              pos['candidates'] = posCandidates;
                                                            }
                                                          });
                                                          Navigator.pop(selectCtx);
                                                        },
                                                      );
                                                    },
                                                  ),
                                          ),
                                        );
                                      },
                                    );
                                  },
                                ),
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
                    SnackBarUtils.showError(ctx, 'Please enter a title and add at least one position');
                    return;
                  }
                  
                  final e = Election(
                    id: existingElection?.id ?? '',
                    title: titleCtrl.text.trim(),
                    votingStart: votingStart,
                    votingEnd: votingEnd,
                    status: existingElection?.status ?? 'upcoming',
                    createdAt: existingElection?.createdAt ?? DateTime.now(),
                  );
                  
                  try {
                    if (existingElection == null) {
                      await GovernanceService.createElectionWithCandidates(e, currentProfile.value.id, selectedPositions);
                      if (ctx.mounted) SnackBarUtils.showSuccess(ctx, 'Election created successfully!');
                    } else {
                      await GovernanceService.updateElectionWithCandidates(existingElection.id, e, selectedPositions);
                      if (ctx.mounted) SnackBarUtils.showSuccess(ctx, 'Election updated successfully!');
                    }
                    if (ctx.mounted) {
                      Navigator.pop(ctx);
                      _loadData();
                    }
                  } catch (err) {
                    if (ctx.mounted) SnackBarUtils.showError(ctx, 'Failed to save election');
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
    String? selectedPositionId;
    if (election.positions.isNotEmpty) {
      selectedPositionId = election.positions.first.id;
    }
    
    showDialog(context: context, builder: (ctx) => StatefulBuilder(
      builder: (context, setModalState) {
        return AlertDialog(
          title: const Text('Apply for Candidacy'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Apply for ${election.title}.'),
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
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Your Manifesto/Pitch', border: OutlineInputBorder()),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (manifestoCtrl.text.isEmpty || selectedPositionId == null) return;
                try {
                  await GovernanceService.applyForCandidacy(
                    selectedPositionId!, 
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
              child: const Text('Apply'),
            ),
          ],
        );
      }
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
          final hasVoted = _votedElectionIds.contains(el.id);
          
          final isVoting = el.votingStart != null && el.votingEnd != null &&
              now.isAfter(el.votingStart!) && now.isBefore(el.votingEnd!);
              
          final isUpcoming = el.votingStart != null && now.isBefore(el.votingStart!);
          final isCompleted = el.votingEnd != null && now.isAfter(el.votingEnd!);

          String statusLabel = el.status.toUpperCase();
          Color statusColor = Colors.blue;
          if (isUpcoming) {
            statusLabel = 'UPCOMING';
            statusColor = Colors.amber;
          } else if (isVoting) {
            statusLabel = 'VOTING LIVE';
            statusColor = Colors.green;
          } else if (isCompleted) {
            statusLabel = 'COMPLETED';
            statusColor = Colors.grey;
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
                      if (el.votingEnd != null)
                        Text(
                          'Ends: ${DateFormat('MM-dd HH:mm').format(el.votingEnd!)}',
                          style: const TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(el.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  Text('${el.positions.length} Positions Available', style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold)),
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

                  if (isUpcoming) ...[
                    Text(
                      'Voting opens at: ${DateFormat('yyyy-MM-dd HH:mm').format(el.votingStart!)}',
                      style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.deepOrangeAccent),
                    ),
                    const SizedBox(height: 12),
                    const Text('Nominated Candidates:', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    ...el.positions.map((p) {
                      final approved = p.candidates.where((c) => c.isApproved).toList();
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(p.title, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue)),
                            if (approved.isEmpty)
                              const Text('No candidates nominated', style: TextStyle(fontStyle: FontStyle.italic, fontSize: 12))
                            else
                              ...approved.map((c) => Padding(
                                padding: const EdgeInsets.only(left: 8.0, top: 4.0),
                                child: Text('• ${c.name ?? 'Unknown'} (Batch ${c.batch})'),
                              )),
                          ],
                        ),
                      );
                    }),
                  ],

                  if (isVoting || isCompleted) ...[
                    if (hasVoted) 
                      const Padding(
                        padding: EdgeInsets.only(bottom: 16.0),
                        child: Text('✅ You have cast your vote.', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
                      ),
                    
                    if (isVoting && !hasVoted)
                      ElevatedButton.icon(
                        icon: const Icon(Icons.how_to_vote, size: 24),
                        label: const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12.0),
                          child: Text('Open Ballot (Vote for All Positions)', style: TextStyle(fontSize: 16)),
                        ),
                        style: ElevatedButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.primaryContainer),
                        onPressed: () {
                          Navigator.push(context, MaterialPageRoute(
                            builder: (_) => ElectionBallotScreen(
                              election: el,
                              onVoteCast: () {
                                _loadData();
                              },
                            )
                          ));
                        },
                      ),
                    
                    // Show results summary grouped by position if completed or voted or admin
                    if (isCompleted || hasVoted || isAdmin) ...[
                      const SizedBox(height: 16),
                      const Divider(),
                      const SizedBox(height: 8),
                      const Text('Results Summary:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      const SizedBox(height: 12),
                      ...el.positions.map((p) {
                        final approved = p.candidates.where((c) => c.isApproved).toList();
                        approved.sort((a, b) => b.voteCount.compareTo(a.voteCount));
                        
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(p.title, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue)),
                              const SizedBox(height: 4),
                              if (approved.isEmpty)
                                const Text('No candidates', style: TextStyle(fontStyle: FontStyle.italic, fontSize: 12))
                              else
                                ...approved.map((c) => Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(c.name ?? 'Unknown'),
                                    Text('${c.voteCount} votes', style: const TextStyle(fontWeight: FontWeight.bold)),
                                  ],
                                )),
                            ],
                          ),
                        );
                      }),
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
                        // Find which position this candidate applied for
                        final pos = el.positions.firstWhere((p) => p.id == c.positionId);
                        return ListTile(
                          leading: const CircleAvatar(child: Icon(Icons.person_pin)),
                          title: Text('${c.name ?? 'Unknown candidate'} (${pos.title})'),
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
