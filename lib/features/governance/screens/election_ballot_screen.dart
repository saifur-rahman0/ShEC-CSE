import 'package:flutter/material.dart';
import 'package:ShEC_CSE/features/governance/models/election_model.dart';
import 'package:flutter/services.dart';
import 'package:ShEC_CSE/features/governance/services/governance_service.dart';
import 'package:ShEC_CSE/features/profile/models/profile_state.dart';
import 'package:ShEC_CSE/core/utils/snackbar_utils.dart';
import 'package:ShEC_CSE/features/dashboard/presentation/widgets/ambient_background.dart';

class ElectionBallotScreen extends StatefulWidget {
  final Election election;
  final VoidCallback onVoteCast;

  const ElectionBallotScreen({
    Key? key,
    required this.election,
    required this.onVoteCast,
  }) : super(key: key);

  @override
  State<ElectionBallotScreen> createState() => _ElectionBallotScreenState();
}

class _ElectionBallotScreenState extends State<ElectionBallotScreen> {
  // Map of positionId -> candidateId
  final Map<String, String> _selectedCandidates = {};
  bool _isSubmitting = false;

  void _submitBallot() async {
    if (_selectedCandidates.isEmpty) {
      SnackBarUtils.showError(context, 'Please vote for at least one position.');
      return;
    }

    if (_selectedCandidates.length < widget.election.positions.length) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Incomplete Ballot'),
          content: const Text('You have not selected candidates for all positions. Are you sure you want to submit your ballot? You cannot vote again.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Submit Anyway')),
          ],
        ),
      );
      if (confirm != true) return;
    } else {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Confirm Ballot'),
          content: const Text('Are you sure you want to submit your ballot? Once submitted, it cannot be changed.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Submit Ballot')),
          ],
        ),
      );
      if (confirm != true) return;
    }

    setState(() => _isSubmitting = true);

    try {
      final userId = currentProfile.value.id;
      final List<Map<String, dynamic>> votesData = [];
      final List<String> candidateIds = [];

      _selectedCandidates.forEach((positionId, candidateId) {
        votesData.add({
          'position_id': positionId,
          'voter_id': userId,
          'candidate_id': candidateId,
        });
        candidateIds.add(candidateId);
      });

      await GovernanceService.castElectionVotesBatch(votesData, candidateIds);
      HapticFeedback.lightImpact();
      
      if (mounted) {
        SnackBarUtils.showSuccess(context, 'Your ballot has been securely cast!');
        widget.onVoteCast();
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) SnackBarUtils.showError(context, 'Failed to cast ballot: $e');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AmbientTimeBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('Election Ballot'),
          backgroundColor: Colors.transparent,
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Text(
                'Cast your vote for ${widget.election.title}',
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                itemCount: widget.election.positions.length,
                itemBuilder: (context, index) {
                  final position = widget.election.positions[index];
                  final approvedCandidates = position.candidates.where((c) => c.isApproved).toList();

                  return Card(
                    margin: const EdgeInsets.only(bottom: 24.0),
                    elevation: 4,
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            position.title,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                          const Divider(),
                          if (approvedCandidates.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 16.0),
                              child: Text('No candidates running for this position.', style: TextStyle(fontStyle: FontStyle.italic)),
                            )
                          else
                            ...approvedCandidates.map((c) {
                              return RadioListTile<String>(
                                contentPadding: EdgeInsets.zero,
                                value: c.id,
                                groupValue: _selectedCandidates[position.id],
                                onChanged: (value) {
                                  setState(() {
                                    if (value != null) {
                                      _selectedCandidates[position.id] = value;
                                    }
                                  });
                                },
                                title: Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 16,
                                      backgroundImage: c.photoUrl != null ? NetworkImage(c.photoUrl!) : null,
                                      child: c.photoUrl == null ? const Icon(Icons.person, size: 16) : null,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(child: Text(c.name ?? 'Unknown', style: const TextStyle(fontWeight: FontWeight.bold))),
                                  ],
                                ),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(left: 44.0, top: 4.0),
                                  child: Text('"${c.manifesto}"', style: const TextStyle(fontStyle: FontStyle.italic)),
                                ),
                              );
                            }).toList(),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: ElevatedButton(
              onPressed: _isSubmitting ? null : _submitBallot,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              child: _isSubmitting 
                  ? const CircularProgressIndicator() 
                  : const Text('Submit Ballot'),
            ),
          ),
        ),
      ),
    );
  }
}
