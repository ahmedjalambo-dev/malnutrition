// Web: opens a link in a new tab (on an installed iPhone app, in Safari).
// Email (mailto:) goes through the current window, so a computer does not
// open an empty tab before the mail app.
import 'dart:js_interop';

@JS('window.open')
external JSObject? _windowOpen(String url, String target, String features);

@JS('window.location')
external _Location get _location;

extension type _Location(JSObject _) implements JSObject {
  external set href(String value);
}

Future<bool> openLinkOnPlatform(Uri url) async {
  try {
    if (url.scheme == 'mailto') {
      _location.href = url.toString();
    } else {
      _windowOpen(url.toString(), '_blank', 'noopener,noreferrer');
    }
    return true;
  } catch (_) {
    return false;
  }
}
