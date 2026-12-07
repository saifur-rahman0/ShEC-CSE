import 'package:flutter_test/flutter_test.dart';
import 'package:ShEC_CSE/features/jobs/models/job_state.dart';

void main() {
  test('JobItem preserves alumni referral flags across serialization and copyWith', () {
    final job = JobItem.fromJson({
      'id': 'j1',
      'company': 'Pathao',
      'role': 'Junior Flutter Engineer',
      'location': 'Dhaka',
      'salary': '50k BDT',
      'deadline': '30/12/2026',
      'job_type': 'Full Time',
      'is_referral': true,
      'referred_by': 'Saifur Rahman',
    });

    expect(job.isReferral, isTrue);
    expect(job.referredBy, 'Saifur Rahman');

    final jsonMap = job.toJson();
    expect(jsonMap['is_referral'], isTrue);
    expect(jsonMap['referred_by'], 'Saifur Rahman');

    final updated = job.copyWith(isReferral: false, referredBy: '');
    expect(updated.isReferral, isFalse);
    expect(updated.referredBy, '');
  });
}
