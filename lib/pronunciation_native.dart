import 'package:flutter/services.dart';

class Pronunciation {
  static const _channel = MethodChannel('little_lingo/pronunciation');

  Future<void> play(String asset) => _channel.invokeMethod<void>('play', asset);

  Future<void> dispose() => _channel.invokeMethod<void>('stop');
}
