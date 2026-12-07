import 'package:flutter_test/flutter_test.dart';
import 'package:ShEC_CSE/features/certificates/utils/certificate_pdf_generator.dart';

void main() {
  test('buildVerificationPayload formats deterministic QR payload', () {
    final payload = CertificatePdfGenerator.buildVerificationPayload(
      serialNumber: 'ShEC-CPC-2026-0007',
      memberName: '  Saifur Rahman  ',
      issuedDate: '07 December, 2026',
    );

    expect(payload, 'ShEC-CPC|CERT|ShEC-CPC-2026-0007|Saifur Rahman|07 December, 2026');
  });
}
