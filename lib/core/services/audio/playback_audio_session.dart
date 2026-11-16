import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Configures the native audio session so sermon playback stays active when
/// leaving the app or locking the screen (including after WebView video loads).
class PlaybackAudioSession {
  PlaybackAudioSession._();

  static const MethodChannel _channel = MethodChannel(
    'com.hofchurch.app/audio_session',
  );

  /// Re-applies background playback audio session settings on iOS.
  static Future<void> ensurePlaybackSession() async {
    if (kIsWeb || !Platform.isIOS) return;
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;
    try {
      await _channel.invokeMethod<void>('ensurePlaybackSession');
    } on MissingPluginException {
      // Safe no-op in environments where the native handler is not registered.
    } catch (e) {
      debugPrint('PlaybackAudioSession setup warning: $e');
    }
  }
}
