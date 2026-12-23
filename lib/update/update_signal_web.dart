// Web: index.html sets window.malnutritionUpdateReady and calls
// window.malnutritionOnUpdate() when a new version is ready.
import 'dart:js_interop';

@JS('malnutritionUpdateReady')
external JSBoolean? get _updateReady;

@JS('malnutritionOnUpdate')
external set _onUpdate(JSFunction callback);

@JS('location.reload')
external void _reload();

void listenForUpdate(void Function() onReady) {
  _onUpdate = onReady.toJS;
  // The update may have arrived before the app started listening.
  if (_updateReady?.toDart ?? false) onReady();
}

void reloadApp() => _reload();
