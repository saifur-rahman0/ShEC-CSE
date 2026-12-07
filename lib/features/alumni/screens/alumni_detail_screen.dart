import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:ShEC_CSE/features/alumni/models/alumni_state.dart';
import 'package:ShEC_CSE/features/dashboard/presentation/widgets/ambient_background.dart';
import 'package:ShEC_CSE/backend/services/alumni_service.dart';

class AlumniDetailScreen extends StatelessWidget {
  final AlumniItem alumni;
  const AlumniDetailScreen({super.key, required this.alumni});

  Future<void> _launch(String url) async {
    final uri = Uri.parse(url);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      debugPrint('Could not launch $url');
    }
  }

  void _showMentorshipDialog(BuildContext context, ColorScheme colors) {
    final TextEditingController messageController = TextEditingController();
    bool isSubmitting = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            backgroundColor: colors.surface,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Text('Request Mentorship', style: TextStyle(color: colors.primary, fontWeight: FontWeight.bold)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Send a message to ${alumni.name} requesting mentorship or guidance.'),
                const SizedBox(height: 16),
                TextField(
                  controller: messageController,
                  maxLines: 4,
                  decoration: InputDecoration(
                    hintText: 'E.g., Hi, I am currently studying... and would love some career advice on...',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              isSubmitting
                  ? const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: CircularProgressIndicator())
                  : ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: colors.primary,
                        foregroundColor: colors.onPrimary,
                      ),
                      onPressed: () async {
                        if (messageController.text.trim().isEmpty) return;
                        setState(() => isSubmitting = true);
                        try {
                          await AlumniService.requestMentorship(alumni.id, messageController.text.trim());
                          if (ctx.mounted) {
                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Mentorship request sent!')));
                          }
                        } catch (e) {
                          if (ctx.mounted) {
                            ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text('Error: $e')));
                            setState(() => isSubmitting = false);
                          }
                        }
                      },
                      child: const Text('Send Request'),
                    ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return AmbientTimeBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        floatingActionButton: alumni.isOpenToMentor
            ? FloatingActionButton.extended(
                onPressed: () => _showMentorshipDialog(context, colors),
                icon: const Icon(Icons.handshake_rounded),
                label: const Text('Request Mentorship'),
                backgroundColor: colors.primaryContainer,
                foregroundColor: colors.onPrimaryContainer,
              )
            : null,
        body: CustomScrollView(
          slivers: [
            SliverAppBar(
              expandedHeight: 300,
              pinned: true,
              automaticallyImplyLeading: false,
              backgroundColor: colors.primary,
              flexibleSpace: FlexibleSpaceBar(
                background: Stack(
                  fit: StackFit.expand,
                  children: [
                  // 1. Full Image Background
                  alumni.imagePath.isNotEmpty
                      ? Image.network(
                          alumni.imagePath,
                          width: double.infinity,
                          height: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [colors.primary, colors.secondary],
                              ),
                            ),
                            child: Center(
                              child: Text(
                                alumni.name[0].toUpperCase(),
                                style: const TextStyle(fontSize: 80, fontWeight: FontWeight.bold, color: Colors.white),
                              ),
                            ),
                          ),
                        )
                      : Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [colors.primary, colors.secondary],
                            ),
                          ),
                          child: Center(
                            child: Text(
                              alumni.name[0].toUpperCase(),
                              style: const TextStyle(fontSize: 80, fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                          ),
                        ),

                  // 2. Gradient Overlay
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withOpacity(0.1),
                          Colors.black.withOpacity(0.7),
                        ],
                      ),
                    ),
                  ),

                  // 3. Name and Designation
                  Positioned(
                    bottom: 20,
                    left: 20,
                    right: 20,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          alumni.name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            shadows: [Shadow(color: Colors.black45, blurRadius: 10)],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${alumni.currentPosition} at ${alumni.company}'.toUpperCase(),
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.9),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.1,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // 4. Back Button
                  Positioned(
                    top: MediaQuery.of(context).padding.top + 10,
                    left: 10,
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                      onPressed: () => Navigator.pop(context),
                      style: IconButton.styleFrom(backgroundColor: Colors.black26),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverList(
            delegate: SliverChildListDelegate([
              Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sectionTitle(colors, 'Professional Info'),
                    const SizedBox(height: 16),
                    _infoTile(colors, Icons.badge_outlined, 'Current Position', alumni.currentPosition),
                    _infoTile(colors, Icons.business_outlined, 'Company', alumni.company),
                    if (alumni.city.isNotEmpty)
                      _infoTile(colors, Icons.location_on_outlined, 'Location', alumni.city),
                    _infoTile(colors, Icons.psychology_outlined, 'Expertise', alumni.areasOfExpertise.join(', ')),
                    if (alumni.mentorshipBio.isNotEmpty)
                      _infoTile(colors, Icons.volunteer_activism_outlined, 'Mentorship Focus', alumni.mentorshipBio),

                    const SizedBox(height: 32),
                    _sectionTitle(colors, 'Academic Background'),
                    const SizedBox(height: 16),
                    _infoTile(colors, Icons.school_outlined, 'Batch', 'Batch ${alumni.batch}'),
                    _infoTile(colors, Icons.date_range_outlined, 'Session', alumni.session),
                    _infoTile(colors, Icons.history_edu_outlined, 'Graduation Year', alumni.passingYear),

                    const SizedBox(height: 32),
                    _sectionTitle(colors, 'Contact Channels'),
                    const SizedBox(height: 16),
                    if (alumni.email.isNotEmpty)
                      _contactCard(
                        context,
                        colors,
                        Icons.email_outlined,
                        'Email Address',
                        alumni.email,
                        () => _launch('mailto:${alumni.email}'),
                      ),
                    if (alumni.phone.isNotEmpty)
                      _contactCard(
                        context,
                        colors,
                        Icons.phone_outlined,
                        'Phone Number',
                        alumni.phone,
                        () => _launch('tel:${alumni.phone}'),
                      ),
                    if (alumni.linkedinUrl.isNotEmpty)
                      _contactCard(
                        context,
                        colors,
                        Icons.work_outline,
                        'LinkedIn',
                        alumni.linkedinUrl,
                        () => _launch(alumni.linkedinUrl),
                      ),
                    if (alumni.githubUrl.isNotEmpty)
                      _contactCard(
                        context,
                        colors,
                        Icons.code_rounded,
                        'GitHub',
                        alumni.githubUrl,
                        () => _launch(alumni.githubUrl),
                      ),
                  ],
                ),
              ),
            ]),
          ),
        ],
      ),
      )
    );
  }

  Widget _sectionTitle(ColorScheme colors, String title) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.bold,
        color: colors.primary,
        letterSpacing: 0.5,
      ),
    );
  }

  Widget _contactCard(BuildContext context, ColorScheme colors, IconData icon, String label, String value, VoidCallback onTap) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withOpacity(0.3),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.outlineVariant.withOpacity(0.5)),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colors.primary.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: colors.primary, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant)),
                    const SizedBox(height: 2),
                    Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(Icons.copy_rounded, size: 20, color: colors.primary.withOpacity(0.7)),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: value));
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('$label copied to clipboard'), duration: const Duration(seconds: 1)),
                  );
                },
                tooltip: 'Copy',
              ),
              Icon(Icons.open_in_new, size: 18, color: colors.onSurfaceVariant.withOpacity(0.5)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoTile(ColorScheme colors, IconData icon, String label, String value) {
    if (value.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 20, color: colors.onSurfaceVariant),
          const SizedBox(width: 12),
          Text('$label: ', style: TextStyle(color: colors.onSurfaceVariant)),
          Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600))),
        ],
      ),
    );
  }
}
