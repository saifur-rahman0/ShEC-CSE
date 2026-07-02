import 'package:flutter/material.dart';
import 'package:ShEC_CSE/backend/services/election_service.dart';
import 'package:ShEC_CSE/features/dashboard/presentation/widgets/ambient_background.dart';
import 'package:ShEC_CSE/features/profile/models/profile_state.dart';

class ElectionDetailScreen extends StatefulWidget {
  final String electionId;
  final String electionTitle;
  final String status;

  const ElectionDetailScreen({
    super.key,
    required this.electionId,
    required this.electionTitle,
    required this.status,
  });

  @override
  State<ElectionDetailScreen> createState() => _ElectionDetailScreenState();
}

class _ElectionDetailScreenState extends State<ElectionDetailScreen> {
  List<Map<String, dynamic>> _candidates = [];
  bool _isLoading = true;
  bool _hasVoted = false;
  String? _votedCandidateId;
  String? _castingVoteFor;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final userId = currentProfile.value.id;
      final results = await Future.wait([
        ElectionService.fetchCandidates(widget.electionId),
        ElectionService.hasUserVoted(widget.electionId, userId),
        ElectionService.getUserVote(widget.electionId, userId),
      ]);
      if (mounted) {
        setState(() {
          _candidates = results[0] as List<Map<String, dynamic>>;
          _hasVoted = results[1] as bool;
          _votedCandidateId = results[2] as String?;
        });
      }
    } catch (e) {
      debugPrint('Election detail load error: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _castVote(String candidateId, String candidateName) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Your Vote'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.how_to_vote_rounded, size: 48, color: Colors.green),
            const SizedBox(height: 16),
            Text(
              'You are voting for:\n$candidateName',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 12),
            Text(
              '⚠️ This action cannot be undone.',
              style: TextStyle(
                  color: Colors.orange.shade700,
                  fontSize: 12,
                  fontWeight: FontWeight.w500),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.check),
            label: const Text('Cast Vote'),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _castingVoteFor = candidateId);
    try {
      await ElectionService.castVote(
        electionId: widget.electionId,
        voterId: currentProfile.value.id,
        candidateId: candidateId,
      );
      if (!mounted) return;
      _showVoteSuccess(candidateName);
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Failed to cast vote: $e'),
        backgroundColor: Colors.red,
      ));
    } finally {
      if (mounted) setState(() => _castingVoteFor = null);
    }
  }

  void _showVoteSuccess(String candidateName) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Vote Cast! 🎉'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: const BoxDecoration(
                color: Colors.green,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check_rounded, color: Colors.white, size: 50),
            ),
            const SizedBox(height: 16),
            Text(
              'Your vote for $candidateName has been securely recorded.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  int get _totalVotes =>
      _candidates.fold(0, (sum, c) => sum + ((c['vote_count'] as int?) ?? 0));

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isActive = widget.status == 'active';
    final isClosed = widget.status == 'closed';

    return AmbientTimeBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          elevation: 0,
          title: Text(widget.electionTitle),
          actions: [
            if (!isActive && !isClosed && !_hasVoted)
              TextButton.icon(
                onPressed: _showDeclareCandidacyDialog,
                icon: const Icon(Icons.person_add_alt_1_rounded,
                    color: Colors.white),
                label: const Text('Declare',
                    style: TextStyle(color: Colors.white)),
              ),
          ],
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Status banner
                  _buildStatusBanner(colors, isActive, isClosed),
                  const SizedBox(height: 20),

                  // Results chart if voted or closed
                  if (_hasVoted || isClosed) ...[
                    _buildResultsChart(colors),
                    const SizedBox(height: 20),
                  ],

                  // Candidates header
                  Row(
                    children: [
                      Icon(Icons.people_rounded,
                          color: colors.primary, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        'Candidates (${_candidates.length})',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Candidates list
                  ..._candidates.asMap().entries.map((entry) {
                    final i = entry.key;
                    final c = entry.value;
                    return _buildCandidateCard(
                        context, colors, c, i, isActive, isClosed);
                  }),

                  if (_candidates.isEmpty)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          children: [
                            Icon(Icons.person_off_outlined,
                                size: 56,
                                color: colors.onSurface.withOpacity(0.2)),
                            const SizedBox(height: 12),
                            Text('No candidates yet.',
                                style: TextStyle(
                                    color: colors.onSurface.withOpacity(0.5))),
                          ],
                        ),
                      ),
                    ),

                  const SizedBox(height: 40),
                ],
              ),
      ),
    );
  }

  Widget _buildStatusBanner(
      ColorScheme colors, bool isActive, bool isClosed) {
    Color bannerColor;
    String bannerText;
    IconData bannerIcon;

    if (_hasVoted) {
      bannerColor = Colors.green;
      bannerText = '✅ You have voted in this election.';
      bannerIcon = Icons.how_to_vote_rounded;
    } else if (isActive) {
      bannerColor = colors.primary;
      bannerText = '🗳️ Voting is open! Cast your vote for one candidate.';
      bannerIcon = Icons.ballot_rounded;
    } else if (isClosed) {
      bannerColor = Colors.grey;
      bannerText = '🔒 Voting has closed. Here are the final results.';
      bannerIcon = Icons.lock_rounded;
    } else {
      bannerColor = Colors.orange;
      bannerText = '⏳ Voting has not started yet. Nominations are open.';
      bannerIcon = Icons.upcoming_rounded;
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bannerColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: bannerColor.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Icon(bannerIcon, color: bannerColor, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              bannerText,
              style: TextStyle(
                  color: bannerColor,
                  fontWeight: FontWeight.w600,
                  fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResultsChart(ColorScheme colors) {
    if (_candidates.isEmpty) return const SizedBox.shrink();
    final maxVotes = _candidates
        .map((c) => (c['vote_count'] as int?) ?? 0)
        .fold(1, (a, b) => a > b ? a : b);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface.withOpacity(0.85),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.outline.withOpacity(0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.bar_chart_rounded, color: colors.primary, size: 20),
              const SizedBox(width: 8),
              Text(
                'Results — $_totalVotes total votes',
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: colors.onSurface,
                    fontSize: 15),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ..._candidates.map((c) {
            final votes = (c['vote_count'] as int?) ?? 0;
            final profile = c['profiles'] as Map<String, dynamic>?;
            final name = profile?['full_name'] ?? 'Unknown';
            final pct = _totalVotes > 0 ? votes / _totalVotes : 0.0;
            final isLeading = votes == maxVotes && votes > 0;

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          name,
                          style: TextStyle(
                              fontWeight: isLeading
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              fontSize: 13),
                        ),
                      ),
                      if (isLeading)
                        const Text('👑 ', style: TextStyle(fontSize: 14)),
                      Text(
                        '$votes votes (${(pct * 100).toStringAsFixed(1)}%)',
                        style: TextStyle(
                            fontSize: 12,
                            color: colors.onSurface.withOpacity(0.6)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: pct.toDouble(),
                      minHeight: 8,
                      backgroundColor: colors.outline.withOpacity(0.15),
                      valueColor: AlwaysStoppedAnimation<Color>(
                          isLeading ? Colors.green : colors.primary),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildCandidateCard(
    BuildContext context,
    ColorScheme colors,
    Map<String, dynamic> candidate,
    int rank,
    bool isActive,
    bool isClosed,
  ) {
    final profile = candidate['profiles'] as Map<String, dynamic>?;
    final name = profile?['full_name'] ?? 'Unknown';
    final session = profile?['session'] ?? '';
    final avatarUrl = profile?['avatar_url'] as String?;
    final manifesto = candidate['manifesto'] as String?;
    final candidateId = candidate['id'] as String;
    final isMyVote = _votedCandidateId == candidateId;
    final isCasting = _castingVoteFor == candidateId;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isMyVote
            ? Colors.green.withOpacity(0.08)
            : colors.surface.withOpacity(0.85),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isMyVote
              ? Colors.green.withOpacity(0.4)
              : colors.outline.withOpacity(0.12),
          width: isMyVote ? 2 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: colors.primary.withOpacity(0.12),
                  backgroundImage:
                      avatarUrl != null ? NetworkImage(avatarUrl) : null,
                  child: avatarUrl == null
                      ? Text(
                          name.isNotEmpty ? name[0].toUpperCase() : '?',
                          style: TextStyle(
                              color: colors.primary,
                              fontWeight: FontWeight.bold),
                        )
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 15)),
                      if (session.isNotEmpty)
                        Text('Session: $session',
                            style: TextStyle(
                                color: colors.onSurface.withOpacity(0.55),
                                fontSize: 12)),
                    ],
                  ),
                ),
                if (isMyVote)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.green.withOpacity(0.3)),
                    ),
                    child: const Text(
                      'Your Vote ✓',
                      style: TextStyle(
                          color: Colors.green,
                          fontWeight: FontWeight.bold,
                          fontSize: 11),
                    ),
                  ),
              ],
            ),
            if (manifesto != null && manifesto.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colors.primary.withOpacity(0.04),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '"$manifesto"',
                  style: TextStyle(
                      fontStyle: FontStyle.italic,
                      color: colors.onSurface.withOpacity(0.7),
                      fontSize: 13),
                ),
              ),
            ],
            if (isActive && !_hasVoted) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: isCasting ? null : () => _castVote(candidateId, name),
                  icon: isCasting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.how_to_vote_rounded),
                  label: Text(isCasting ? 'Casting Vote...' : 'Vote for $name'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showDeclareCandidacyDialog() {
    final manifestoController = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final colors = Theme.of(context).colorScheme;
        return Container(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
            top: 12,
            left: 24,
            right: 24,
          ),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                    color: colors.outlineVariant,
                    borderRadius: BorderRadius.circular(2)),
              ),
              const Text('Declare Candidacy',
                  style:
                      TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text('For: ${widget.electionTitle}',
                  style: TextStyle(color: colors.onSurfaceVariant, fontSize: 13)),
              const SizedBox(height: 20),
              TextField(
                controller: manifestoController,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Your Manifesto / Statement',
                  hintText: 'Why should members vote for you?',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    try {
                      await ElectionService.declareCandidacy(
                        electionId: widget.electionId,
                        candidateId: currentProfile.value.id,
                        manifesto: manifestoController.text.trim(),
                      );
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                        content: Text(
                            'Candidacy declared! Pending admin approval.'),
                        backgroundColor: Colors.green,
                      ));
                    } catch (e) {
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text('Error: $e'),
                        backgroundColor: Colors.red,
                      ));
                    }
                  },
                  icon: const Icon(Icons.person_add_alt_1_rounded),
                  label: const Text('Submit Candidacy'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
