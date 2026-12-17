/// Why someone reports a post (PROJECT_PLAN §6.2). Each [name] is the
/// value the server's `reports.reason` takes.
enum ReportReason {
  spam,

  /// Nudity or sexual content.
  sexual,

  /// Harassment or hate.
  harassment,

  /// Violence or self-harm.
  violence,

  /// Something else.
  other,
}
