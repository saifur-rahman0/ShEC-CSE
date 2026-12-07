import 'package:flutter_test/flutter_test.dart';
import 'package:ShEC_CSE/features/permissions/models/committee_permission.dart';

void main() {
  group('CommitteePermission', () {
    test('fullAdmin enables all permissions', () {
      final admin = CommitteePermission.fullAdmin('user-1');
      final map = admin.toMap();

      expect(map['user_id'], 'user-1');
      for (final entry in map.entries) {
        if (entry.key != 'user_id') {
          expect(entry.value, isTrue, reason: '${entry.key} should be true');
        }
      }
    });

    test('viewOnly disables all management permissions', () {
      final viewer = CommitteePermission.viewOnly('user-2');
      final map = viewer.toMap();

      for (final entry in map.entries) {
        if (entry.key != 'user_id') {
          expect(entry.value, isFalse, reason: '${entry.key} should be false');
        }
      }
    });

    test('role factories grant scoped access', () {
      final treasurer = CommitteePermission.treasurer('t-1');
      expect(treasurer.canManageAccounting, isTrue);
      expect(treasurer.canManageNotices, isFalse);

      final pr = CommitteePermission.prOfficer('pr-1');
      expect(pr.canManageNotices, isTrue);
      expect(pr.canManageJobs, isTrue);
      expect(pr.canManageAccounting, isFalse);

      final academic = CommitteePermission.academicOfficer('ac-1');
      expect(academic.canManageResources, isTrue);
      expect(academic.canManageContests, isTrue);
      expect(academic.canApproveMembers, isFalse);

      final hr = CommitteePermission.hrManager('hr-1');
      expect(hr.canApproveMembers, isTrue);
      expect(hr.canManageGovernance, isFalse);
    });

    test('toMap and fromMap roundtrip preserves all flags', () {
      final original = CommitteePermission.viewOnly('u-99').copyWith(
        canManageGallery: true,
        canManageGovernance: true,
      );
      final restored = CommitteePermission.fromMap(original.toMap());

      expect(restored.userId, 'u-99');
      expect(restored.canManageGallery, isTrue);
      expect(restored.canManageGovernance, isTrue);
      expect(restored.canManageNotices, isFalse);
    });
  });
}
