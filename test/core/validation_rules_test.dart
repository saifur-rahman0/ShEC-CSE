import 'package:flutter_test/flutter_test.dart';
import 'package:ShEC_CSE/core/utils/validation_rules.dart';

void main() {
  group('ValidationRules', () {
    test('validateRequired rejects null/blank and trims valid input', () {
      expect(ValidationRules.validateRequired(null, 'Title'), 'Title is required');
      expect(ValidationRules.validateRequired('   ', 'Title'), 'Title is required');
      expect(ValidationRules.validateRequired('CPC Notice', 'Title'), isNull);
    });

    test('validateEmail validates standard email addresses', () {
      expect(ValidationRules.validateEmail(''), 'Email is required');
      expect(ValidationRules.validateEmail('not-an-email'), 'Enter a valid email address');
      expect(ValidationRules.validateEmail('student@shec.ac.bd'), isNull);
    });

    test('validatePassword enforces length and alphanumeric rules on signup', () {
      expect(ValidationRules.validatePassword(''), 'Password is required');
      expect(
        ValidationRules.validatePassword('abc12', isSignup: true),
        'Password must be at least 6 characters long',
      );
      expect(
        ValidationRules.validatePassword('abcdef', isSignup: true),
        'Password must contain both letters and numbers',
      );
      expect(ValidationRules.validatePassword('abc123', isSignup: true), isNull);
      expect(ValidationRules.validatePassword('1', isSignup: false), isNull);
    });

    test('validatePhone validates 11-digit Bangladeshi numbers', () {
      expect(ValidationRules.validatePhone(''), 'Phone number is required');
      expect(
        ValidationRules.validatePhone('12345'),
        'Enter a valid 11-digit Bangladeshi phone number',
      );
      expect(ValidationRules.validatePhone('01712345678'), isNull);
      expect(ValidationRules.validatePhone('+8801812345678'), isNull);
      expect(ValidationRules.validatePhone('8801912345678'), isNull);
    });

    test('validateUniversityId, validateDuReg, validateSession enforce formats', () {
      expect(ValidationRules.validateUniversityId('54/21'), isNull);
      expect(ValidationRules.validateUniversityId('5421'), isNotNull);

      expect(ValidationRules.validateDuReg('1234567890'), isNull);
      expect(ValidationRules.validateDuReg('12'), isNotNull);

      expect(ValidationRules.validateSession('2021-2022'), isNull);
      expect(ValidationRules.validateSession('2021-22'), isNotNull);
    });

    test('formatClassRoll normalizes digits and CSE prefix', () {
      expect(ValidationRules.formatClassRoll('10'), 'CSE-10');
      expect(ValidationRules.formatClassRoll('cse10'), 'CSE-10');
      expect(ValidationRules.formatClassRoll('cse-10'), 'CSE-10');
      expect(ValidationRules.formatClassRoll('  '), '');
    });

    test('validateUrl and validateOptionalUrl validate http/https links', () {
      expect(ValidationRules.validateUrl('', 'Contest'), 'Contest URL is required');
      expect(ValidationRules.validateUrl('ftp://example.com', 'Contest'), isNotNull);
      expect(ValidationRules.validateUrl('https://codeforces.com/contests', 'Contest'), isNull);
      expect(ValidationRules.validateOptionalUrl('', 'GitHub'), isNull);
      expect(ValidationRules.validateOptionalUrl('bad-url', 'GitHub'), isNotNull);
    });
  });
}
