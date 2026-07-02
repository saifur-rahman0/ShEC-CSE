import 'package:flutter/material.dart';
import 'package:ShEC_CSE/backend/services/election_service.dart';
import 'package:ShEC_CSE/features/dashboard/presentation/widgets/ambient_background.dart';
import 'election_detail_screen.dart';

class ElectionsListScreen extends StatefulWidget {
  const ElectionsListScreen({super.key});

  @override
  State<ElectionsListScreen> createState() => _ElectionsListScreenState();
}

class _ElectionsListScreenState extends State<ElectionsListScreen> {
  List<Map<String, dynamic>> _elections = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchElections();
  }

  Future<void> _fetchElections() async {
    try {
      setState(() {
        _isLoading = true;
        _error = null;
      });
      final data = await ElectionService.fetchElections();
      if (mounted) setState(() => _elections = data);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'active':
        return Colors.green;
      case 'upcoming':
        return Colors.orange;
      case 'closed':
        return Colors.grey;
      default:
        return Colors.grey;
    }
  }

  IconData _statusIcon(String status) {
    switch (status) {
      case 'active':
        return Icons.how_to_vote_rounded;
      case 'upcoming':
        return Icons.upcoming_rounded;
      case 'closed':
        return Icons.lock_rounded;
      default:
        return Icons.ballot_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return AmbientTimeBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          elevation: 0,
          title: const Text('Club Elections'),
        ),
        body: RefreshIndicator(
          onRefresh: _fetchElections,
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.error_outline,
                                size: 48, color: colors.error),
                            const SizedBox(height: 12),
                            Text(_error!,
                                textAlign: TextAlign.center,
                                style:
                                    TextStyle(color: colors.onSurface.withOpacity(0.6))),
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              onPressed: _fetchElections,
                              icon: const Icon(Icons.refresh),
                              label: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : _elections.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.ballot_outlined,
                                  size: 72,
                                  color: colors.onSurface.withOpacity(0.2)),
                              const SizedBox(height: 16),
                              Text('No Elections Yet',
                                  style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                      color: colors.onSurface.withOpacity(0.5))),
                              const SizedBox(height: 8),
                              Text('Active and upcoming elections will appear here.',
                                  style: TextStyle(
                                      color: colors.onSurface.withOpacity(0.4),
                                      fontSize: 13),
                                  textAlign: TextAlign.center),
                            ],
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: _elections.length,
                          itemBuilder: (context, index) {
                            final e = _elections[index];
                            final status = e['status'] as String? ?? 'upcoming';
                            return _ElectionCard(
                              election: e,
                              statusColor: _statusColor(status),
                              statusIcon: _statusIcon(status),
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => ElectionDetailScreen(
                                    electionId: e['id'] as String,
                                    electionTitle: e['title'] as String,
                                    status: status,
                                  ),
                                ),
                              ).then((_) => _fetchElections()),
                            );
                          },
                        ),
        ),
      ),
    );
  }
}

class _ElectionCard extends StatelessWidget {
  final Map<String, dynamic> election;
  final Color statusColor;
  final IconData statusIcon;
  final VoidCallback onTap;

  const _ElectionCard({
    required this.election,
    required this.statusColor,
    required this.statusIcon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final status = election['status'] as String? ?? 'upcoming';

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: statusColor.withOpacity(0.2), width: 1.5),
      ),
      color: colors.surface.withOpacity(0.85),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(statusIcon, color: statusColor, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            election['title'] as String? ?? 'Election',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 16),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: statusColor.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            status.toUpperCase(),
                            style: TextStyle(
                                color: statusColor,
                                fontSize: 10,
                                fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Position: ${election['position'] ?? ''}',
                      style: TextStyle(
                          color: colors.onSurface.withOpacity(0.6),
                          fontSize: 13),
                    ),
                    if (election['voting_start'] != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Voting: ${_formatDate(election['voting_start'])} → ${_formatDate(election['voting_end'])}',
                        style: TextStyle(
                            color: colors.onSurface.withOpacity(0.5),
                            fontSize: 11),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_ios_rounded,
                  size: 14, color: colors.onSurface.withOpacity(0.3)),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(dynamic raw) {
    if (raw == null) return '?';
    try {
      final dt = DateTime.parse(raw as String).toLocal();
      return '${dt.day}/${dt.month}/${dt.year}';
    } catch (_) {
      return raw.toString();
    }
  }
}
