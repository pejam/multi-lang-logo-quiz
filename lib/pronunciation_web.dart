// This implementation is selected only when dart.library.html is available.
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;

class Pronunciation {
  html.AudioElement? _audio;

  Future<void> play(String asset) async {
    _audio?.pause();
    final audio = html.AudioElement('assets/$asset');
    _audio = audio;
    await audio.play();
  }

  Future<void> dispose() async {
    _audio?.pause();
    _audio = null;
  }
}
