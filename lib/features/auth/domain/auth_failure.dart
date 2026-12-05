/// Auth errors the UI can show a specific message for.
/// Message copy lives in ARB files, keyed by the failure type.
sealed class AuthFailure implements Exception {
  const AuthFailure();
}

/// The email address was rejected.
final class InvalidEmail extends AuthFailure {
  const InvalidEmail();
}

/// The one-time code was wrong or expired.
final class InvalidCode extends AuthFailure {
  const InvalidCode();
}

/// Too many attempts; try again later.
final class RateLimited extends AuthFailure {
  const RateLimited();
}

/// Someone already has this username.
final class UsernameTaken extends AuthFailure {
  const UsernameTaken();
}

/// The username breaks the format rules.
final class UsernameInvalid extends AuthFailure {
  const UsernameInvalid();
}

/// The device is offline or the server could not be reached.
final class NetworkFailure extends AuthFailure {
  const NetworkFailure();
}

/// Anything else. [cause] is kept for logging, never shown to users.
final class UnknownAuthFailure extends AuthFailure {
  const UnknownAuthFailure(this.cause);

  final Object cause;
}
