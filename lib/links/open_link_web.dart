// Web: opens the link in a new tab (on an installed iPhone app, in Safari).
import 'dart:js_interop';

@JS('window.open')
external JSObject? _windowOpen(String url, String target, String features);

Future<bool> openLinkOnPlatform(Uri url) async {
  try {
    _windowOpen(url.toString(), '_blank', 'noopener,noreferrer');
    return true;
  } catch (_) {
    return false;
  }
}
