import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:ShEC_CSE/backend/services/activity_service.dart';
import 'package:ShEC_CSE/core/services/image_processing_service.dart';
import 'package:ShEC_CSE/core/utils/csv_export_utils.dart';
import 'package:image_cropper/image_cropper.dart';
import '../../../backend/services/alumni_service.dart';
import '../../../backend/services/auth_service.dart';
import '../../profile/models/profile_state.dart';
import '../models/alumni_state.dart';
import '../presentation/bloc/alumni_bloc.dart';
import '../presentation/bloc/alumni_event.dart';
import '../presentation/bloc/alumni_state.dart';
import 'alumni_detail_screen.dart';
import 'package:ShEC_CSE/features/dashboard/presentation/widgets/ambient_background.dart';
import 'package:ShEC_CSE/features/permissions/services/permissions_service.dart';

class AlumniScreen extends StatefulWidget {
  const AlumniScreen({super.key});

  @override
  State<AlumniScreen> createState() => _AlumniScreenState();
}

class _AlumniScreenState extends State<AlumniScreen> {
  List<String> _sessions = [];
  final List<String> _batches = List.generate(20, (index) => (index + 1).toString());
  final List<String> _years = List.generate(30, (index) => (DateTime.now().year - index).toString());
  final TextEditingController _searchCtrl = TextEditingController();
  String _selectedBatchFilter = 'All';
  String _selectedExpertiseFilter = 'All';
  bool _mentorsOnly = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    context.read<AlumniBloc>().add(const FetchAlumniRequested(forceRefresh: true));
    _loadSessions();
  }

  Future<void> _loadSessions() async {
    final sessionsData = await AuthService.fetchSessions();
    setState(() {
      _sessions = sessionsData.map((e) => e['session'] as String).toList();
    });
  }

  bool get _isSuperUser {
    final p = currentProfile.value;
    return p.designation == 'President' || p.designation == 'Vice President';
  }

  void _showAlumniForm({AlumniItem? existing}) {
    final alumniBloc = context.read<AlumniBloc>();
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final emailCtrl = TextEditingController(text: existing?.email ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '');
    final positionCtrl = TextEditingController(text: existing?.currentPosition ?? '');
    final companyCtrl = TextEditingController(text: existing?.company ?? '');
    final linkedinCtrl = TextEditingController(text: existing?.linkedinUrl ?? '');
    final githubCtrl = TextEditingController(text: existing?.githubUrl ?? '');
    final cityCtrl = TextEditingController(text: existing?.city ?? '');
    final mentorshipBioCtrl = TextEditingController(text: existing?.mentorshipBio ?? '');
    final expertiseCtrl = TextEditingController();

    String? selectedBatch = existing?.batch.isNotEmpty == true ? existing?.batch : null;
    String? selectedSession = existing?.session.isNotEmpty == true ? existing?.session : null;
    String? selectedYear = existing?.passingYear.isNotEmpty == true ? existing?.passingYear : null;

    List<String> expertiseList = List.from(existing?.areasOfExpertise ?? []);
    bool isVisible = existing?.isVisible ?? true;
    bool isOpenToMentor = existing?.isOpenToMentor ?? false;
    File? selectedImage;
    String? currentImageUrl = existing?.imagePath;
    bool isUploading = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (modalContext) {
        return StatefulBuilder(builder: (context, setModalState) {

          Future<void> pickImage() async {
            final picker = ImagePicker();
            final picked = await picker.pickImage(source: ImageSource.gallery);
            if (picked != null) {
              if (!context.mounted) return;
              
              // 1. Crop Image (Square for alumni)
              final cropped = await ImageProcessingService.cropImage(
                context, 
                File(picked.path),
                aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
              );
              
              if (cropped != null) {
                // 2. Compress and Convert to WebP
                final processed = await ImageProcessingService.processAndConvert(cropped);
                if (processed != null) {
                  setModalState(() => selectedImage = processed);
                }
              }
            }
          }

          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(modalContext).viewInsets.bottom,
              left: 24, right: 24, top: 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(existing == null ? 'Add Alumni' : 'Edit Alumni',
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  Center(
                    child: GestureDetector(
                      onTap: pickImage,
                      child: CircleAvatar(
                        radius: 50,
                        backgroundColor: Colors.grey.shade200,
                        backgroundImage: selectedImage != null
                            ? FileImage(selectedImage!)
                            : (currentImageUrl != null && currentImageUrl.isNotEmpty
                                ? NetworkImage(currentImageUrl) as ImageProvider
                                : null),
                        child: (selectedImage == null && (currentImageUrl == null || currentImageUrl.isEmpty))
                            ? const Icon(Icons.add_a_photo, size: 30, color: Colors.grey)
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _f(nameCtrl, 'Full Name *'),
                  const SizedBox(height: 12),
                  
                  Row(children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: selectedBatch,
                        decoration: const InputDecoration(labelText: 'Batch', border: OutlineInputBorder(), isDense: true),
                        items: _batches.map((b) => DropdownMenuItem(value: b, child: Text('Batch $b'))).toList(),
                        onChanged: (v) => setModalState(() => selectedBatch = v),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: selectedSession,
                        decoration: const InputDecoration(labelText: 'Session', border: OutlineInputBorder(), isDense: true),
                        items: _sessions.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                        onChanged: (v) => setModalState(() => selectedSession = v),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  
                  DropdownButtonFormField<String>(
                    value: selectedYear,
                    decoration: const InputDecoration(labelText: 'Passing Year', border: OutlineInputBorder(), isDense: true),
                    items: _years.map((y) => DropdownMenuItem(value: y, child: Text(y))).toList(),
                    onChanged: (v) => setModalState(() => selectedYear = v),
                  ),
                  const SizedBox(height: 12),
                  
                  _f(positionCtrl, 'Current Position'),
                  const SizedBox(height: 12),
                  _f(companyCtrl, 'Company / Organization'),
                  const SizedBox(height: 12),
                  _f(emailCtrl, 'Email', keyboardType: TextInputType.emailAddress),
                  const SizedBox(height: 12),
                  _f(phoneCtrl, 'Phone', keyboardType: TextInputType.phone),
                  const SizedBox(height: 12),
                  _f(linkedinCtrl, 'LinkedIn Profile URL'),
                  const SizedBox(height: 12),
                  _f(githubCtrl, 'GitHub Profile URL'),
                  const SizedBox(height: 12),
                  _f(cityCtrl, 'City / Location (e.g. Dhaka, Berlin)'),
                  const SizedBox(height: 12),
                  _f(mentorshipBioCtrl, 'Mentorship Bio / Availability'),
                  const SizedBox(height: 16),
                  
                  const Text('Areas of Expertise', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    children: expertiseList.map((e) => Chip(
                      label: Text(e, style: const TextStyle(fontSize: 12)),
                      onDeleted: () => setModalState(() => expertiseList.remove(e)),
                    )).toList(),
                  ),
                  Row(children: [
                    Expanded(
                      child: TextField(
                        controller: expertiseCtrl,
                        decoration: const InputDecoration(hintText: 'Add area', border: OutlineInputBorder(), isDense: true),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.add_circle),
                      onPressed: () {
                        if (expertiseCtrl.text.isNotEmpty) {
                          setModalState(() {
                            expertiseList.add(expertiseCtrl.text.trim());
                            expertiseCtrl.clear();
                          });
                        }
                      },
                    ),
                  ]),
                  SwitchListTile(
                    title: const Text('Open to Mentoring'),
                    value: isOpenToMentor,
                    onChanged: (val) => setModalState(() => isOpenToMentor = val),
                    contentPadding: EdgeInsets.zero,
                  ),
                  SwitchListTile(
                    title: const Text('Visible to Members'),
                    value: isVisible,
                    onChanged: (val) => setModalState(() => isVisible = val),
                    contentPadding: EdgeInsets.zero,
                  ),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () async {
                        if (nameCtrl.text.isEmpty) return;
                        setModalState(() => isUploading = true);
                        String? finalImageUrl = currentImageUrl;
                        if (selectedImage != null) {
                          finalImageUrl = await AlumniService.uploadImage(selectedImage!);
                        }
                        final item = AlumniItem(
                          id: existing?.id ?? '',
                          userId: existing?.userId,
                          name: nameCtrl.text.trim(),
                          email: emailCtrl.text.trim(),
                          phone: phoneCtrl.text.trim(),
                          imagePath: finalImageUrl ?? '',
                          batch: selectedBatch ?? '',
                          session: selectedSession ?? '',
                          passingYear: selectedYear ?? '',
                          currentPosition: positionCtrl.text.trim(),
                          company: companyCtrl.text.trim(),
                          areasOfExpertise: expertiseList,
                          linkedinUrl: linkedinCtrl.text.trim(),
                          githubUrl: githubCtrl.text.trim(),
                          city: cityCtrl.text.trim(),
                          mentorshipBio: mentorshipBioCtrl.text.trim(),
                          isOpenToMentor: isOpenToMentor,
                          isVisible: isVisible,
                          createdByName: existing?.createdByName ?? currentProfile.value.name,
                        );
                        if (mounted) {
                          Navigator.pop(modalContext);
                          if (existing == null) {
                            alumniBloc.add(AddAlumniRequested(item: item));
                          } else {
                            alumniBloc.add(UpdateAlumniRequested(item: item));
                          }
                        }
                      },
                      style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                      child: isUploading
                          ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : Text(existing == null ? 'Save Alumni' : 'Update'),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          );
        });
      },
    );
  }

  void _showBulkCsvImportDialog() {
    final csvCtrl = TextEditingController();
    bool isImporting = false;
    int previewCount = 0;

    const sampleCsv =
        'name,batch,session,passing_year,company,current_position,email,phone,city,open_to_mentor\n'
        'Tariq Hasan,3,2018-2019,2023,Delivery Hero,Backend Engineer,tariq@example.com,01700000000,Berlin,true';

    showDialog(
      context: context,
      barrierDismissible: !isImporting,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: const Text('Bulk Import Alumni (CSV)'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Paste CSV rows below. Columns:\nname, batch, session, passing_year, company, current_position, email, phone, city, open_to_mentor',
                    style: TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: () {
                      Clipboard.setData(const ClipboardData(text: sampleCsv));
                      _showToast('Sample CSV copied to clipboard!', isError: false);
                    },
                    icon: const Icon(Icons.copy, size: 16),
                    label: const Text('Copy Sample CSV'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: csvCtrl,
                    maxLines: 7,
                    onChanged: (val) {
                      final parsed = CsvExportUtils.parseAlumniCsv(val);
                      setDialogState(() => previewCount = parsed.length);
                    },
                    decoration: const InputDecoration(
                      hintText: 'Paste CSV rows here...',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Detected $previewCount alumni record${previewCount == 1 ? '' : 's'}',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: isImporting ? null : () => Navigator.pop(dialogCtx),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: isImporting || previewCount == 0
                    ? null
                    : () async {
                        setDialogState(() => isImporting = true);
                        final items = CsvExportUtils.parseAlumniCsv(csvCtrl.text);
                        int imported = 0;
                        for (final item in items) {
                          try {
                            await AlumniService.addAlumni(item);
                            imported++;
                          } catch (e) {
                            debugPrint('Bulk alumni import failed for ${item.name}: $e');
                          }
                        }
                        await ActivityService.log(
                          action: 'created',
                          module: 'alumni',
                          entityTitle: 'Bulk CSV Import ($imported alumni)',
                        );
                        if (dialogCtx.mounted) {
                          Navigator.pop(dialogCtx);
                        }
                        if (!mounted) return;
                        context.read<AlumniBloc>().add(const FetchAlumniRequested(forceRefresh: true));
                        _showToast('Imported $imported of ${items.length} alumni!', isError: imported == 0);
                      },
                child: isImporting
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text('Import ($previewCount)'),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _f(TextEditingController ctrl, String label, {TextInputType? keyboardType}) {
    return TextField(
      controller: ctrl,
      keyboardType: keyboardType,
      decoration: InputDecoration(labelText: label, border: const OutlineInputBorder(), isDense: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return AmbientTimeBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: const Text('Alumni'),
          actions: [
            ValueListenableBuilder<ProfileData>(
              valueListenable: currentProfile,
              builder: (context, profile, _) {
                final canImport = profile.role == UserRole.superUser ||
                    (profile.role == UserRole.committeeMember &&
                        (PermissionsService.currentPermissions.value?.canManageAlumni ?? false));
                if (!canImport) return const SizedBox.shrink();
                return IconButton(
                  icon: const Icon(Icons.upload_file_rounded),
                  tooltip: 'Bulk Import CSV',
                  onPressed: _showBulkCsvImportDialog,
                );
              },
            ),
          ],
        ),
      body: BlocBuilder<AlumniBloc, AlumniState>(
        builder: (context, state) {
          final profile = currentProfile.value;
          final isAdmin = profile.role == UserRole.superUser || 
              (profile.role == UserRole.committeeMember && (PermissionsService.currentPermissions.value?.canManageAlumni ?? false));
          List<AlumniItem> visible = [];
          if (state is AlumniLoading || state is AlumniInitial) {
            return const Center(child: CircularProgressIndicator());
          } else if (state is AlumniError) {
            return Center(child: Text(state.message));
          } else if (state is AlumniLoaded) {
            final alumni = state.items;
            final baseVisible = isAdmin ? alumni : alumni.where((a) => a.isApproved && a.isVisible).toList();
            final batchOptions = <String>{
              'All',
              ...baseVisible.map((a) => a.batch).where((b) => b.isNotEmpty),
            }.toList()
              ..sort((a, b) {
                if (a == 'All') return -1;
                if (b == 'All') return 1;
                return (int.tryParse(a) ?? 999).compareTo(int.tryParse(b) ?? 999);
              });
            final expertiseOptions = <String>{
              'All',
              for (final a in baseVisible) ...a.areasOfExpertise.where((e) => e.trim().isNotEmpty),
            }.toList();

            visible = baseVisible
                .where((a) => a.matchesFilter(
                      query: _searchCtrl.text,
                      batchFilter: _selectedBatchFilter,
                      mentorsOnly: _mentorsOnly,
                      expertiseFilter: _selectedExpertiseFilter,
                    ))
                .toList();

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Search alumni by name, company, skill, city...',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      suffixIcon: _searchCtrl.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed: () => setState(() => _searchCtrl.clear()),
                            )
                          : null,
                      isDense: true,
                      filled: true,
                      fillColor: colors.surfaceContainerLow,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  height: 44,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    children: [
                      FilterChip(
                        avatar: Icon(
                          Icons.volunteer_activism_outlined,
                          size: 16,
                          color: _mentorsOnly ? Colors.white : Colors.green,
                        ),
                        label: const Text('Open to Mentor'),
                        selected: _mentorsOnly,
                        onSelected: (val) => setState(() => _mentorsOnly = val),
                      ),
                      const SizedBox(width: 8),
                      PopupMenuButton<String>(
                        onSelected: (val) => setState(() => _selectedBatchFilter = val),
                        itemBuilder: (_) => batchOptions
                            .map((b) => PopupMenuItem(
                                  value: b,
                                  child: Text(b == 'All' ? 'All Batches' : 'Batch $b'),
                                ))
                            .toList(),
                        child: Chip(
                          avatar: const Icon(Icons.groups_outlined, size: 16),
                          label: Text(_selectedBatchFilter == 'All' ? 'Batch: All' : 'Batch $_selectedBatchFilter'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (expertiseOptions.length > 1)
                        PopupMenuButton<String>(
                          onSelected: (val) => setState(() => _selectedExpertiseFilter = val),
                          itemBuilder: (_) => expertiseOptions
                              .map((e) => PopupMenuItem(value: e, child: Text(e)))
                              .toList(),
                          child: Chip(
                            avatar: const Icon(Icons.psychology_outlined, size: 16),
                            label: Text(_selectedExpertiseFilter == 'All' ? 'Domain: All' : _selectedExpertiseFilter),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: visible.isEmpty
                      ? RefreshIndicator(
                          onRefresh: () async {
                            context.read<AlumniBloc>().add(const FetchAlumniRequested(forceRefresh: true));
                          },
                          child: ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              SizedBox(
                                height: MediaQuery.of(context).size.height * 0.45,
                                child: Center(
                                  child: Text(
                                    'No alumni match your filters.',
                                    style: TextStyle(color: colors.onSurface.withValues(alpha: 0.55)),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: () async {
                            context.read<AlumniBloc>().add(const FetchAlumniRequested(forceRefresh: true));
                          },
                          child: ListView.builder(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.all(16),
                            itemCount: visible.length,
                            itemBuilder: (context, index) => _buildCard(visible[index]),
                          ),
                        ),
                ),
              ],
            );
          }

          if (visible.isEmpty) {
            return RefreshIndicator(
              onRefresh: () async {
                context.read<AlumniBloc>().add(const FetchAlumniRequested(forceRefresh: true));
              },
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: Container(
                  height: MediaQuery.of(context).size.height * 0.6,
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.school_outlined, size: 64, color: colors.onSurface.withValues(alpha: 0.3)),
                      const SizedBox(height: 16),
                      Text('No alumni listed yet.', style: TextStyle(color: colors.onSurface.withValues(alpha: 0.5))),
                    ],
                  ),
                ),
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async {
              context.read<AlumniBloc>().add(const FetchAlumniRequested(forceRefresh: true));
            },
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: visible.length,
              itemBuilder: (context, index) => _buildCard(visible[index]),
            ),
          );
        },
      ),
      floatingActionButton: ValueListenableBuilder<ProfileData>(
        valueListenable: currentProfile,
        builder: (context, profile, _) {
          final isAdmin = profile.role == UserRole.superUser || 
              (profile.role == UserRole.committeeMember && (PermissionsService.currentPermissions.value?.canManageAlumni ?? false));
          if (isAdmin) {
            return FloatingActionButton(
              onPressed: () => _showAlumniForm(),
              child: const Icon(Icons.add),
            );
          }
          return const SizedBox.shrink();
        },
      ),
    ),
  );
}

  Widget _buildCard(AlumniItem alumni) {
    final colors = Theme.of(context).colorScheme;
    final profile = currentProfile.value;
    final isAdmin = profile.role == UserRole.superUser || 
        (profile.role == UserRole.committeeMember && (PermissionsService.currentPermissions.value?.canManageAlumni ?? false));

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shadowColor: Colors.black12,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => AlumniDetailScreen(alumni: alumni)),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                radius: 32,
                backgroundColor: colors.secondaryContainer,
                backgroundImage: alumni.imagePath.isNotEmpty ? NetworkImage(alumni.imagePath) : null,
                child: alumni.imagePath.isEmpty
                    ? Text(alumni.name[0].toUpperCase(),
                        style: TextStyle(fontSize: 26, color: colors.onSecondaryContainer, fontWeight: FontWeight.bold))
                    : null,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(alumni.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
                        if (alumni.isOpenToMentor)
                          Container(
                            margin: const EdgeInsets.only(right: 6),
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.green.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: Colors.green.withValues(alpha: 0.4)),
                            ),
                            child: const Text(
                              'MENTOR',
                              style: TextStyle(color: Colors.green, fontSize: 9, fontWeight: FontWeight.bold),
                            ),
                          ),
                        if (!alumni.isApproved)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(color: Colors.red.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(4)),
                            child: const Text('PENDING', style: TextStyle(color: Colors.red, fontSize: 9, fontWeight: FontWeight.bold)),
                          ),
                        if (isAdmin) ...[
                          // Removed PopupMenuButton from the header row
                        ],
                      ],
                    ),
                    if (alumni.currentPosition.isNotEmpty || alumni.company.isNotEmpty)
                      Text(
                        '${alumni.currentPosition}${alumni.company.isNotEmpty ? ' at ${alumni.company}' : ''}',
                        style: TextStyle(color: colors.primary, fontSize: 13, fontWeight: FontWeight.w500),
                      ),
                    if (alumni.session.isNotEmpty || alumni.passingYear.isNotEmpty || alumni.city.isNotEmpty)
                      Text(
                        [
                          if (alumni.session.isNotEmpty) 'Session: ${alumni.session}',
                          if (alumni.passingYear.isNotEmpty) 'Passed: ${alumni.passingYear}',
                          if (alumni.city.isNotEmpty) alumni.city,
                        ].join(' • '),
                        style: TextStyle(color: colors.onSurface.withValues(alpha: 0.5), fontSize: 12),
                      ),
                    if (alumni.areasOfExpertise.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: alumni.areasOfExpertise.take(3).map((e) {
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: colors.primary.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              e,
                              style: TextStyle(fontSize: 10.5, color: colors.primary, fontWeight: FontWeight.w600),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                    if (isAdmin) ...[
                      const Divider(height: 16, thickness: 0.5),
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
                          _buildCardAdminMenu(alumni),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCardAdminMenu(AlumniItem alumni) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!alumni.isApproved && _isSuperUser) ...[
          IconButton(
            icon: const Icon(Icons.check_circle, color: Colors.green, size: 20),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            tooltip: 'Approve Alumni',
            onPressed: () {
              context.read<AlumniBloc>().add(ApproveAlumniRequested(itemId: alumni.id));
              _showToast('Alumni approved successfully!', isError: false);
            },
          ),
          const SizedBox(width: 12),
        ],
        IconButton(
          icon: Icon(alumni.isVisible ? Icons.visibility : Icons.visibility_off, color: Colors.orange, size: 20),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
          tooltip: alumni.isVisible ? 'Hide Alumni' : 'Show Alumni',
          onPressed: () {
            context.read<AlumniBloc>().add(ToggleAlumniVisibilityRequested(itemId: alumni.id, isVisible: !alumni.isVisible));
            _showToast(alumni.isVisible ? 'Alumni profile hidden!' : 'Alumni profile is now visible!', isError: false);
          },
        ),
        const SizedBox(width: 12),
        IconButton(
          icon: const Icon(Icons.edit_outlined, color: Colors.blueAccent, size: 20),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
          tooltip: 'Edit Alumni',
          onPressed: () => _showAlumniForm(existing: alumni),
        ),
        const SizedBox(width: 12),
        IconButton(
          icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
          tooltip: 'Delete Alumni',
          onPressed: () {
            context.read<AlumniBloc>().add(DeleteAlumniRequested(item: alumni));
            _showToast('Alumni deleted successfully!', isError: false);
          },
        ),
      ],
    );
  }

  void _showToast(String message, {required bool isError}) {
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
