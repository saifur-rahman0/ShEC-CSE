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
}
