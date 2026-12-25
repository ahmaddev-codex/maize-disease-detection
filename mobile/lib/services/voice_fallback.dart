import 'dart:async';
import 'dart:io';

import '../providers/app_provider.dart' show DisplayLanguage, DisplayLanguageX;

/// Picks the best locale the device's own text-to-speech can actually speak for
/// [lang], or null when it has none.
///
/// A YarnGPT failure used to end the attempt for every language but English,
/// even on a phone with a Hausa voice installed (T27).
String? pickTtsLocale(DisplayLanguage lang, Iterable<String> installedLocales) {
  final installed = installedLocales.toList();
  for (final wanted in lang.ttsLocaleFallbacks) {
    for (final candidate in installed) {
      if (candidate.toLowerCase() == wanted.toLowerCase()) return candidate;
    }
  }
  return null;
}

/// Turns any failure into something a farmer can act on. The message used to
/// carry the raw exception, class name and host included.
String friendlyVoiceError(Object error) {
  if (error is SocketException) {
    return 'No internet, so the voice cannot play. The steps are all written here.';
  }
  if (error is TimeoutException) {
    return 'The voice is taking too long. Try again, or read the steps here.';
  }
  return 'The voice cannot play on this phone. The steps are all written here.';
}

/// Warns that [lang] may stay silent, or null when it can be spoken. Few phones
/// have a Yoruba, Igbo or Hausa voice of their own; the server ([online]) does.
String? voiceGap(DisplayLanguage lang, {required bool online}) =>
    online || lang.isEnglish ? null : 'The voice may not work in ${lang.nativeName} yet.';
