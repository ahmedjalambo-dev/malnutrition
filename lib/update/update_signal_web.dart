// Web: index.html sets window.malnutritionUpdateReady and calls
// window.malnutritionOnUpdate() when a new version is ready.
// window.malnutritionApplyUpdate() switches to it and reloads.
import 'dart:js_interop';

@JS('malnutritionUpdateReady')
external JSBoolean? get _updateReady;

@JS('malnutritionOnUpdate')
external set _onUpdate(JSFunction callback);

@JS('malnutritionApplyUpdate')
external JSFunction? get _applyUpdate;

@JS('location.reload')
external void _reload();

void listenForUpdate(void Function() onReady) {
  _onUpdate = onReady.toJS;
  // The update may have arrived before the app started listening.
  if (_updateReady?.toDart ?? false) onReady();
}

void reloadApp() {
  final apply = _applyUpdate;
  if (apply == null) {
    _reload();
  } else {
    apply.callAsFunction();
  }
}
