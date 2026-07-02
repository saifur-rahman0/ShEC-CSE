import 'package:flutter/material.dart';
import 'package:ShEC_CSE/features/certificates/models/certificate_template_model.dart';
import 'package:ShEC_CSE/features/certificates/services/certificate_template_service.dart';
import 'package:ShEC_CSE/features/profile/models/profile_state.dart';
import 'package:ShEC_CSE/backend/services/auth_service.dart';
import 'package:ShEC_CSE/core/utils/snackbar_utils.dart';
import 'package:ShEC_CSE/features/dashboard/presentation/widgets/ambient_background.dart';
import 'dart:typed_data';

class BatchIssueScreen extends StatefulWidget {
  final CertificateTemplate template;

  const BatchIssueScreen({super.key, required this.template});

  @override
  State<BatchIssueScreen> createState() => _BatchIssueScreenState();
}

class _BatchIssueScreenState extends State<BatchIssueScreen> {
  List<ProfileData> _allMembers = [];
  List<ProfileData> _filteredMembers = [];
  Set<String> _selectedMemberIds = {};
  
  bool _isLoading = true;
  bool _isIssuing = false;
  int _issuedCount = 0;
  int _totalToIssue = 0;

  final _batchFilterController = TextEditingController();
  final _sessionFilterController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadMembers();
  }

  Future<void> _loadMembers() async {
    setState(() => _isLoading = true);
    try {
      final members = await AuthService.fetchAllMembers(); // Fetch all active members
      if (mounted) {
        setState(() {
          _allMembers = members.where((m) => m.isApproved).toList();
          _filteredMembers = _allMembers;
        });
      }
    } catch (e) {
      if (mounted) SnackBarUtils.showError(context, 'Failed to load members: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _applyFilters() {
    final batchQuery = _batchFilterController.text.trim().toLowerCase();
    final sessionQuery = _sessionFilterController.text.trim().toLowerCase();
    
    setState(() {
      _filteredMembers = _allMembers.where((m) {
        final matchBatch = batchQuery.isEmpty || m.batch.toLowerCase().contains(batchQuery);
        final matchSession = sessionQuery.isEmpty || m.session.toLowerCase().contains(sessionQuery);
        return matchBatch && matchSession;
      }).toList();
    });
  }

  void _toggleSelectAll() {
    setState(() {
      if (_selectedMemberIds.length == _filteredMembers.length) {
        _selectedMemberIds.clear();
      } else {
        _selectedMemberIds = _filteredMembers.map((m) => m.id).toSet();
      }
    });
  }

  Future<void> _startBatchIssue() async {
    if (_selectedMemberIds.isEmpty) {
      SnackBarUtils.showError(context, 'Select at least one member.');
      return;
    }

    final selectedMembers = _allMembers.where((m) => _selectedMemberIds.contains(m.id)).toList();
    
    setState(() {
      _isIssuing = true;
      _issuedCount = 0;
      _totalToIssue = selectedMembers.length;
    });

    try {
      await CertificateTemplateService.issueBatchCertificates(
        context: context,
        template: widget.template,
        members: selectedMembers,
        onProgress: (completed, total) {
          if (mounted) {
            setState(() {
              _issuedCount = completed;
            });
          }
        },
      );
      
      if (mounted) {
        SnackBarUtils.showSuccess(context, 'Successfully issued $_issuedCount certificates!');
        Navigator.pop(context); // Go back to templates list
      }
    } catch (e) {
      if (mounted) {
        SnackBarUtils.showError(context, 'Batch issue failed: $e');
        setState(() => _isIssuing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return AmbientTimeBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text('Batch Issue: ${widget.template.eventName}'),
          backgroundColor: Colors.transparent,
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _isIssuing
                ? _buildProgressOverlay(colors)
                : Column(
                    children: [
                      _buildFilters(colors),
                      _buildSelectionHeader(colors),
                      Expanded(
                        child: ListView.builder(
                          itemCount: _filteredMembers.length,
                          itemBuilder: (context, index) {
                            final member = _filteredMembers[index];
                            final isSelected = _selectedMemberIds.contains(member.id);
                            return CheckboxListTile(
                              value: isSelected,
                              onChanged: (val) {
                                setState(() {
                                  if (val == true) {
                                    _selectedMemberIds.add(member.id);
                                  } else {
                                    _selectedMemberIds.remove(member.id);
                                  }
                                });
                              },
                              title: Text(member.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                              subtitle: Text('${member.designation} | Batch: ${member.batch} | Session: ${member.session}'),
                              secondary: CircleAvatar(
                                backgroundImage: (member.imagePath != null && member.imagePath!.isNotEmpty) ? NetworkImage(member.imagePath!) : null,
                                child: (member.imagePath == null || member.imagePath!.isEmpty) ? Text(member.name[0]) : null,
                              ),
                            );
                          },
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.all(16),
                        color: colors.surfaceContainer,
                        child: SafeArea(
                          child: Row(
                            children: [
                              Text('${_selectedMemberIds.length} Selected', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                              const Spacer(),
                              ElevatedButton.icon(
                                onPressed: _selectedMemberIds.isEmpty ? null : _startBatchIssue,
                                icon: const Icon(Icons.rocket_launch),
                                label: const Text('Generate Certificates'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: colors.primary,
                                  foregroundColor: colors.onPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }

  Widget _buildFilters(ColorScheme colors) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _batchFilterController,
              decoration: const InputDecoration(labelText: 'Filter by Batch', border: OutlineInputBorder()),
              onChanged: (_) => _applyFilters(),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: TextField(
              controller: _sessionFilterController,
              decoration: const InputDecoration(labelText: 'Filter by Session', border: OutlineInputBorder()),
              onChanged: (_) => _applyFilters(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectionHeader(ColorScheme colors) {
    final allSelected = _filteredMembers.isNotEmpty && _selectedMemberIds.length == _filteredMembers.length;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      child: Row(
        children: [
          Text('Found ${_filteredMembers.length} members', style: TextStyle(color: colors.primary, fontWeight: FontWeight.bold)),
          const Spacer(),
          TextButton.icon(
            onPressed: _toggleSelectAll,
            icon: Icon(allSelected ? Icons.deselect : Icons.select_all),
            label: Text(allSelected ? 'Deselect All' : 'Select All'),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressOverlay(ColorScheme colors) {
    final progress = _totalToIssue == 0 ? 0.0 : _issuedCount / _totalToIssue;
    return Center(
      child: Card(
        margin: const EdgeInsets.all(32),
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(value: progress),
              const SizedBox(height: 24),
              Text('Generating Certificates...', style: TextStyle(fontSize: 18, color: colors.primary, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text('$_issuedCount of $_totalToIssue completed', style: const TextStyle(fontSize: 16)),
              const SizedBox(height: 16),
              const Text('Please do not close the app.', style: TextStyle(color: Colors.red)),
            ],
          ),
        ),
      ),
    );
  }
}
