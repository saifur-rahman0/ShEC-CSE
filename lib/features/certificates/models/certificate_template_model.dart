import 'package:flutter/foundation.dart';

class CertificateTemplate {
  final String id;
  final String eventName;
  final DateTime? eventDate;
  final String certificateType;
  final String signatoryName;
  final String signatoryTitle;
  final String signatureStyle; // 'stylized' | 'scanned'
  final int issuedCount;
  final String? createdBy;
  final DateTime createdAt;

  CertificateTemplate({
    required this.id,
    required this.eventName,
    this.eventDate,
    this.certificateType = 'Participation',
    this.signatoryName = 'Club President',
    this.signatoryTitle = 'President, ShEC Computer Club',
    this.signatureStyle = 'stylized',
    this.issuedCount = 0,
    this.createdBy,
    required this.createdAt,
  });

  factory CertificateTemplate.fromJson(Map<String, dynamic> json) {
    return CertificateTemplate(
      id: json['id'] as String,
      eventName: json['event_name'] as String,
      eventDate: json['event_date'] != null ? DateTime.tryParse(json['event_date'] as String) : null,
      certificateType: json['certificate_type'] as String? ?? 'Participation',
      signatoryName: json['signatory_name'] as String? ?? 'Club President',
      signatoryTitle: json['signatory_title'] as String? ?? 'President, ShEC Computer Club',
      signatureStyle: json['signature_style'] as String? ?? 'stylized',
      issuedCount: (json['issued_count'] as num?)?.toInt() ?? 0,
      createdBy: json['created_by'] as String?,
      createdAt: json['created_at'] != null 
          ? DateTime.parse(json['created_at'] as String) 
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'event_name': eventName,
      'event_date': eventDate?.toIso8601String().substring(0, 10),
      'certificate_type': certificateType,
      'signatory_name': signatoryName,
      'signatory_title': signatoryTitle,
      'signature_style': signatureStyle,
      'issued_count': issuedCount,
      'created_by': createdBy,
    };
  }
}
