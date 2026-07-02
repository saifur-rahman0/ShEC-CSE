import 'package:flutter/foundation.dart';

class IssuedCertificate {
  final String id;
  final String templateId;
  final String recipientUserId;
  final String recipientName;
  final String certificateNumber;
  final DateTime issuedAt;
  final String pdfUrl;

  IssuedCertificate({
    required this.id,
    required this.templateId,
    required this.recipientUserId,
    required this.recipientName,
    required this.certificateNumber,
    required this.issuedAt,
    required this.pdfUrl,
  });

  factory IssuedCertificate.fromJson(Map<String, dynamic> json) {
    return IssuedCertificate(
      id: json['id'] as String,
      templateId: json['template_id'] as String,
      recipientUserId: json['recipient_user_id'] as String,
      recipientName: json['recipient_name'] as String,
      certificateNumber: json['certificate_number'] as String,
      issuedAt: json['issued_at'] != null 
          ? DateTime.parse(json['issued_at'] as String) 
          : DateTime.now(),
      pdfUrl: json['pdf_url'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'template_id': templateId,
      'recipient_user_id': recipientUserId,
      'recipient_name': recipientName,
      'certificate_number': certificateNumber,
      'pdf_url': pdfUrl,
    };
  }
}
