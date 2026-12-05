/// Why a username was rejected before it reached the server.
enum UsernameError { tooShort, tooLong, invalidCharacters }

/// Username rules, matching the `users.username` check constraint:
/// 3–20 characters, lowercase letters, digits and underscores.
abstract final class Username {
  static const int minLength = 3;
  static const int maxLength = 20;
  static final RegExp _allowed = RegExp(r'^[a-z0-9_]+$');

  /// Lowercases and trims user input the same way the server does.
  static String normalize(String input) => input.trim().toLowerCase();

  /// Returns `null` when [input] is valid after [normalize].
  static UsernameError? validate(String input) {
    final value = normalize(input);
    if (value.length < minLength) return UsernameError.tooShort;
    if (value.length > maxLength) return UsernameError.tooLong;
    if (!_allowed.hasMatch(value)) return UsernameError.invalidCharacters;
    return null;
  }
}
