// Remembers the language the user picked ("en" or "ar"). One setting on the
// device, no children's data. English is the default when nothing is saved.

export 'language_store_io.dart'
    if (dart.library.js_interop) 'language_store_web.dart';

abstract class LanguageStore {
  /// The saved language code, or null when nothing was saved yet.
  Future<String?> load();

  Future<void> save(String code);
}

/// Used in tests.
class MemoryLanguageStore implements LanguageStore {
  String? saved;
  MemoryLanguageStore([this.saved]);

  @override
  Future<String?> load() async => saved;

  @override
  Future<void> save(String code) async => saved = code;
}
