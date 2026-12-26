import 'dart:convert';
import 'dart:isolate';

/// Decodes JSON strings on a background isolate when large enough to justify
/// isolate handoff, preventing main-thread jank during storage or API parsing.
Future<dynamic> decodeJsonAsync(String source) {
  if (source.length > 2048) {
    return Isolate.run<dynamic>(() => jsonDecode(source));
  }
  return Future<dynamic>.value(jsonDecode(source));
}
