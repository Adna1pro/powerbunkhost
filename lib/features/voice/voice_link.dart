import 'package:flutter/services.dart';

/// Messages from the phone's own side of the app (MainActivity.kt).
class VoiceLink {
  VoiceLink._();

  static const MethodChannel channel = MethodChannel('powerbunk/voice');

  /// True once, when the app was opened with "Voice search" on its icon.
  static Future<bool> take() async {
    try {
      return await channel.invokeMethod<bool>('take') ?? false;
    } on MissingPluginException {
      return false; // iPhone: comes with Siri
    } on PlatformException {
      return false;
    }
  }
}
