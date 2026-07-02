import 'package:flutter/material.dart';
import 'package:ShEC_CSE/features/certificates/models/certificate_template_model.dart';
import 'package:ShEC_CSE/features/certificates/services/certificate_template_service.dart';
import 'package:ShEC_CSE/features/certificates/services/certificate_service.dart';
import 'package:ShEC_CSE/features/profile/models/profile_state.dart';
import 'package:ShEC_CSE/core/utils/snackbar_utils.dart';
import 'package:ShEC_CSE/features/certificates/screens/batch_issue_screen.dart';

class CertificateTemplatesScreen extends StatefulWidget {
  const CertificateTemplatesScreen({super.key});

  @override
  State<CertificateTemplatesScreen> createState() => _CertificateTemplatesScreenState();
}

class _CertificateTemplatesScreenState extends State<CertificateTemplatesScreen> {
  List<CertificateTemplate> _templates = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTemplates();
  }

  Future<void> _loadTemplates() async {
    setState(() => _isLoading = true);
    try {
      final templates = await CertificateTemplateService.fetchTemplates();
      if (mounted) setState(() => _templates = templates);
    } catch (e) {
      if (mounted) SnackBarUtils.showError(context, 'Failed to load templates: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showCreateTemplateDialog() {
    final nameController = TextEditingController();
    String selectedType = CertificateService.certificateTypes.first;
    DateTime? selectedDate;
    final signatoryController = TextEditingController(text: 'Club President');
    final titleController = TextEditingController(text: 'President, ShEC Computer Club');
    
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            title: const Text('Create New Template'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(labelText: 'Event Name (e.g. CodeFest 2024)', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    value: selectedType,
                    decoration: const InputDecoration(labelText: 'Certificate Type', border: OutlineInputBorder()),
                    items: CertificateService.certificateTypes
                        .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                        .toList(),
                    onChanged: (v) => setState(() => selectedType = v!),
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.calendar_month),
                    label: Text(selectedDate == null ? 'Select Event Date' : selectedDate!.toLocal().toString().split(' ')[0]),
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: DateTime.now(),
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100),
                      );
                      if (picked != null) {
                        setState(() => selectedDate = picked);
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: signatoryController,
                    decoration: const InputDecoration(labelText: 'Signatory Name (Default)', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: titleController,
                    decoration: const InputDecoration(labelText: 'Signatory Title (Default)', border: OutlineInputBorder()),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
              ElevatedButton(
                onPressed: () async {
                  if (nameController.text.trim().isEmpty) return;
                  try {
                    final template = CertificateTemplate(
                      id: '',
                      eventName: nameController.text.trim(),
                      eventDate: selectedDate,
                      certificateType: selectedType,
                      signatoryName: signatoryController.text.trim(),
                      signatoryTitle: titleController.text.trim(),
                      createdAt: DateTime.now(),
                    );
                    await CertificateTemplateService.createTemplate(template, currentProfile.value.id);
                    if (ctx.mounted) {
                      Navigator.pop(ctx);
                      _loadTemplates();
                      SnackBarUtils.showSuccess(ctx, 'Template created successfully');
                    }
                  } catch (e) {
                    if (ctx.mounted) SnackBarUtils.showError(ctx, 'Error creating template: $e');
                  }
                },
                child: const Text('Create'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _deleteTemplate(CertificateTemplate template) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Template'),
        content: Text('Are you sure you want to delete "${template.eventName}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true), 
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      try {
        await CertificateTemplateService.deleteTemplate(template.id);
        _loadTemplates();
      } catch (e) {
        if (mounted) SnackBarUtils.showError(context, 'Failed to delete: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    if (_templates.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.description_outlined, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            const Text('No certificate templates found.'),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _showCreateTemplateDialog,
              icon: const Icon(Icons.add),
              label: const Text('Create First Template'),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showCreateTemplateDialog,
        icon: const Icon(Icons.add),
        label: const Text('New Template'),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _templates.length,
        itemBuilder: (context, index) {
          final template = _templates[index];
          final colors = Theme.of(context).colorScheme;
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              contentPadding: const EdgeInsets.all(16),
              title: Text(template.eventName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 8),
                  Text('Type: ${template.certificateType}'),
                  if (template.eventDate != null)
                    Text('Date: ${template.eventDate!.toLocal().toString().split(' ')[0]}'),
                  const SizedBox(height: 8),
                  Text('Certificates Issued: ${template.issuedCount}', style: TextStyle(color: colors.primary, fontWeight: FontWeight.bold)),
                ],
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                    onPressed: () => _deleteTemplate(template),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.push(context, MaterialPageRoute(
                        builder: (_) => BatchIssueScreen(template: template),
                      )).then((_) => _loadTemplates());
                    },
                    icon: const Icon(Icons.batch_prediction),
                    label: const Text('Batch Issue'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
