import 'package:bakas/features/auth/domain/username.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Username', () {
    test('normalize trims and lowercases', () {
      expect(Username.normalize('  Sainty_03 '), 'sainty_03');
    });

    test('accepts 3–20 lowercase letters, digits and underscores', () {
      expect(Username.validate('abc'), isNull);
      expect(Username.validate('sainty_03'), isNull);
      expect(Username.validate('a' * 20), isNull);
    });

    test('accepts mixed case because it is normalized first', () {
      expect(Username.validate('Sainty'), isNull);
    });

    test('rejects names that are too short or too long', () {
      expect(Username.validate('ab'), UsernameError.tooShort);
      expect(Username.validate('   '), UsernameError.tooShort);
      expect(Username.validate('a' * 21), UsernameError.tooLong);
    });

    test('rejects spaces, dots, dashes and accents', () {
      for (final name in [
        'sain ty',
        'sain.ty',
        'sain-ty',
        'señor',
        '@sainty',
      ]) {
        expect(
          Username.validate(name),
          UsernameError.invalidCharacters,
          reason: name,
        );
      }
    });
  });
}
