// Android: the system's SharedPreferences through MainActivity.kt
// (channel "malnutrition/settings"). No extra library.
import 'package:flutter/services.dart';

import 'language_store.dart';

const _channel = MethodChannel('malnutrition/settings');

LanguageStore createLanguageStore() => _ChannelLanguageStore();

class _ChannelLanguageStore implements LanguageStore {
  @override
  Future<String?> load() async {
    try {
      return await _channel.invokeMethod<String>('getLanguage');
    } catch (_) {
      return null; // e.g. desktop runs without the Android side
    }
  }

  @override
  Future<void> save(String code) async {
    try {
      await _channel.invokeMethod<bool>('setLanguage', {'code': code});
    } catch (_) {}
  }
}
