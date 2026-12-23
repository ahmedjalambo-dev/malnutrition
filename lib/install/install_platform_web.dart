// Web: reads the browser through dart:js_interop (part of the SDK).
import 'dart:js_interop';

import 'install_info.dart';

@JS('navigator.userAgent')
external String get _userAgent;

@JS('navigator.maxTouchPoints')
external int? get _maxTouchPoints;

/// Safari on iPhone: true when opened from the Home Screen icon.
@JS('navigator.standalone')
external JSBoolean? get _iosStandalone;

@JS('window.matchMedia')
external _MediaQueryList _matchMedia(String query);

extension type _MediaQueryList(JSObject _) implements JSObject {
  external bool get matches;
}

@JS('window.localStorage')
external _Storage get _localStorage;

extension type _Storage(JSObject _) implements JSObject {
  external String? getItem(String key);
  external void setItem(String key, String value);
}

InstallInfo detectInstallInfo() {
  bool standalone;
  try {
    standalone = (_iosStandalone?.toDart ?? false) ||
        _matchMedia('(display-mode: standalone)').matches;
  } catch (_) {
    standalone = false;
  }
  return InstallInfo.fromBrowser(
    userAgent: _userAgent,
    standalone: standalone,
    maxTouchPoints: _maxTouchPoints ?? 0,
  );
}

InstallStore createInstallStore() => _LocalInstallStore();

/// The "guide seen" flag in localStorage. Private browsing can block
/// storage; then the guide simply shows again next time.
class _LocalInstallStore implements InstallStore {
  static const _key = 'malnutrition.installGuideSeen';
  bool _seen = false;

  _LocalInstallStore() {
    try {
      _seen = _localStorage.getItem(_key) == '1';
    } catch (_) {}
  }

  @override
  bool get guideSeen => _seen;

  @override
  void markGuideSeen() {
    _seen = true;
    try {
      _localStorage.setItem(_key, '1');
    } catch (_) {}
  }
}
