/// The only error type a ViewModel ever sees.
///
/// Repositories (data layer) catch Firebase / platform exceptions and rethrow
/// them as an [AppFailure] with a short, readable [message]. This keeps
/// Firebase out of the presentation layer (FR9) and guarantees that every
/// error reaches the UI as a clear sentence, never a crash (NFR3).
class AppFailure implements Exception {
  const AppFailure(this.message);

  final String message;

  @override
  String toString() => message;
}
