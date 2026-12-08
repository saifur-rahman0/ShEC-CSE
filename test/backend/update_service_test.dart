import 'package:flutter_test/flutter_test.dart';
import 'package:ShEC_CSE/backend/services/update_service.dart';

void main() {
  group('UpdateService.isNewerVersion', () {
    test('detects newer major, minor, and patch versions', () {
      expect(UpdateService.isNewerVersion('0.9.6', '1.0.0'), isTrue);
      expect(UpdateService.isNewerVersion('0.9.6', '0.10.0'), isTrue);
      expect(UpdateService.isNewerVersion('0.9.6', '0.9.7'), isTrue);
    });

    test('returns false for equal or older versions', () {
      expect(UpdateService.isNewerVersion('1.0.0', '1.0.0'), isFalse);
      expect(UpdateService.isNewerVersion('1.0.0', '0.9.9'), isFalse);
      expect(UpdateService.isNewerVersion('1.2.3', '1.2.2'), isFalse);
    });

    test('handles v-prefix, build suffixes, and two-part versions', () {
      expect(UpdateService.isNewerVersion('0.9.6', 'v1.0.0'), isTrue);
      expect(UpdateService.isNewerVersion('1.0.0', '1.0.1+42'), isTrue);
      expect(UpdateService.isNewerVersion('1.2', '1.2.0'), isFalse);
      expect(UpdateService.isNewerVersion('1.2', '1.2.1'), isTrue);
    });

    test('returns false safely on malformed version strings', () {
      expect(UpdateService.isNewerVersion('0.9.6', 'invalid'), isFalse);
      expect(UpdateService.isNewerVersion('invalid', '1.0.0'), isFalse);
    });
  });

  group('UpdateService.evaluateUpdate', () {
    test('returns false when installed version matches remote version with equal or higher build', () {
      expect(
        UpdateService.evaluateUpdate(
          localVersion: '1.0.0',
          localBuildNumber: 5,
          remoteVersion: 'v1.0.0',
          remoteBuildNumber: 5,
        ),
        isFalse,
      );
      expect(
        UpdateService.evaluateUpdate(
          localVersion: '1.0.0',
          localBuildNumber: 12,
          remoteVersion: '1.0.0',
          remoteBuildNumber: 4,
        ),
        isFalse,
      );
      expect(
        UpdateService.evaluateUpdate(
          localVersion: '1.1.0',
          localBuildNumber: 2,
          remoteVersion: '1.0.5',
          remoteBuildNumber: 99,
        ),
        isFalse,
      );
    });

    test('returns true when remote version is higher or same version with higher build', () {
      expect(
        UpdateService.evaluateUpdate(
          localVersion: '1.0.0',
          localBuildNumber: 5,
          remoteVersion: '1.0.0',
          remoteBuildNumber: 6,
        ),
        isTrue,
      );
      expect(
        UpdateService.evaluateUpdate(
          localVersion: '1.0.0',
          localBuildNumber: 99,
          remoteVersion: '1.0.1',
          remoteBuildNumber: 1,
        ),
        isTrue,
      );
    });
  });
}
