import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:ShEC_CSE/features/profile/models/profile_state.dart';
import 'package:ShEC_CSE/features/certificates/models/certificate_template_model.dart';
import 'package:ShEC_CSE/features/certificates/models/issued_certificate_model.dart';
import 'package:ShEC_CSE/features/certificates/utils/certificate_pdf_generator.dart';
import 'package:ShEC_CSE/core/services/storage_service.dart';

class CertificateTemplateService {
  static final SupabaseClient _client = Supabase.instance.client;

  /// Fetch all templates
  static Future<List<CertificateTemplate>> fetchTemplates() async {
    try {
      final List<dynamic> response = await _client
          .from('certificate_templates')
          .select()
          .order('created_at', ascending: false);

      return response.map((json) => CertificateTemplate.fromJson(json)).toList();
    } catch (e) {
      debugPrint('Error fetching certificate templates: $e');
      rethrow;
    }
  }

  /// Create a new template
  static Future<CertificateTemplate> createTemplate(
      CertificateTemplate template, String userId) async {
    try {
      final data = template.toJson();
      data['created_by'] = userId;
      
      final response = await _client
          .from('certificate_templates')
          .insert(data)
          .select()
          .single();

      return CertificateTemplate.fromJson(response);
    } catch (e) {
      debugPrint('Error creating template: $e');
      rethrow;
    }
  }

  /// Delete template
  static Future<void> deleteTemplate(String templateId) async {
    try {
      await _client.from('certificate_templates').delete().eq('id', templateId);
    } catch (e) {
      debugPrint('Error deleting template: $e');
      rethrow;
    }
  }

  /// Batch issue certificates sequentially on the client
  static Future<void> issueBatchCertificates({
    required BuildContext context,
    required CertificateTemplate template,
    required List<ProfileData> members,
    required Function(int completed, int total) onProgress,
    Uint8List? signature1Bytes,
    Uint8List? signature2Bytes,
  }) async {
    int completed = 0;
    
    // 1. Determine session prefix for serial numbers
    String sessionStartYear = 'YYYY';
    if (template.eventDate != null) {
      sessionStartYear = template.eventDate!.year.toString();
    }
    
    // 2. Get current maximum serial_index from one-off certificates table
    // (We will use the same serial format and increment)
    final response = await _client
        .from('certificates')
        .select('serial_index')
        .order('serial_index', ascending: false)
        .limit(1)
        .maybeSingle();
    
    int nextIndex = (response != null ? (response['serial_index'] as int) : 0) + 1;

    for (final member in members) {
      try {
        final serialIndex = nextIndex++;
        final serialNumber = 'ShEC-CPC-$sessionStartYear-${serialIndex.toString().padLeft(4, '0')}';

        final Uint8List pdfBytes = await CertificatePdfGenerator.generate(
          memberName: member.name,
          memberDesignation: member.designation,
          memberSession: member.session,
          memberBatch: member.batch,
          serialNumber: serialNumber,
          issuedDate: template.eventDate ?? DateTime.now(),
          certificateType: template.certificateType,
          notes: template.eventName, // Use event name as the reason/note
          isAlumni: false,
          signature1Bytes: signature1Bytes,
          signature2Bytes: signature2Bytes,
          signature1Name: template.signatoryName,
          signature1Subtitle: template.signatoryTitle,
          useStylizedSignature1: signature1Bytes == null,
          useStylizedSignature2: signature2Bytes == null,
        );

        final tempDir = await getTemporaryDirectory();
        final tempFile = File('${tempDir.path}/$serialNumber-${DateTime.now().millisecondsSinceEpoch}.pdf');
        await tempFile.writeAsBytes(pdfBytes);

        final String? uploadedUrl = await StorageService.uploadFile(tempFile, 'certificates');

        if (await tempFile.exists()) {
          await tempFile.delete();
        }

        if (uploadedUrl == null) {
          throw Exception('Failed to upload certificate.');
        }

        // Insert into issued_certificates table
        await _client.from('issued_certificates').insert({
          'template_id': template.id,
          'recipient_user_id': member.id,
          'recipient_name': member.name,
          'certificate_number': serialNumber,
          'pdf_url': uploadedUrl,
        });
        
        // Also increment template issue count manually
        final templateData = await _client.from('certificate_templates').select('issued_count').eq('id', template.id).single();
        final int currentCount = templateData['issued_count'] as int? ?? 0;
        await _client.from('certificate_templates').update({'issued_count': currentCount + 1}).eq('id', template.id);
        
      } catch (e) {
        debugPrint('Error generating batch certificate for ${member.name}: $e');
        // Continue to the next member instead of failing the whole batch
      }

      completed++;
      onProgress(completed, members.length);
    }
  }
}
