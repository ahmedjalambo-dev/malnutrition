// Web: localStorage via dart:js_interop. Private browsing can block storage;
// then the app simply opens in English.
import 'dart:js_interop';

import 'language_store.dart';

@JS('window.localStorage')
external _Storage get _localStorage;

extension type _Storage(JSObject _) implements JSObject {
  external String? getItem(String key);
  external void setItem(String key, String value);
}

const _key = 'malnutrition.language';

LanguageStore createLanguageStore() => _WebLanguageStore();

class _WebLanguageStore implements LanguageStore {
  @override
  Future<String?> load() async {
    try {
      return _localStorage.getItem(_key);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> save(String code) async {
    try {
      _localStorage.setItem(_key, code);
    } catch (_) {}
  }
}
