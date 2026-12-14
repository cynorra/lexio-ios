import 'dart:io' show Directory, File;

/// Store screenshot mode: only in simulator builds made with SHOTS=true.
const screenshotMode = bool.fromEnvironment('SHOTS');

/// Dart cannot read environment variables on iOS, so the workflow writes the
/// screen and the language to a file in the app's temporary folder.
String _setting(int line) {
  if (!screenshotMode) return '';
  try {
    final lines = File('${Directory.systemTemp.path}/shot').readAsLinesSync();
    return line < lines.length ? lines[line].trim() : '';
  } catch (_) {
    return '';
  }
}

final shot = _setting(0);
final shotLanguage = _setting(1);
