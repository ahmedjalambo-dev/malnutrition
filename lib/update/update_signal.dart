// Web only: tells the app when a new version has finished downloading in
// the background (see web/index.html), and reloads to show it.
// On Android this does nothing: updates come as a new APK.

export 'update_signal_stub.dart'
    if (dart.library.js_interop) 'update_signal_web.dart';
