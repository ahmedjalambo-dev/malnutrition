// Where the app runs, for the web "Add to Home Screen" guide.
// UI only; no clinical logic.

export 'install_platform_stub.dart'
    if (dart.library.js_interop) 'install_platform_web.dart';

/// What the guide needs to know about the device and browser.
class InstallInfo {
  final bool isWeb;
  final bool isIos;
  final bool isSafari;

  /// Opened from the Home Screen icon (already installed).
  final bool isStandalone;

  const InstallInfo({
    required this.isWeb,
    required this.isIos,
    required this.isSafari,
    required this.isStandalone,
  });

  /// Android app, tests, or anything that is not a browser.
  static const none =
      InstallInfo(isWeb: false, isIos: false, isSafari: false, isStandalone: false);

  /// Reads the browser. iPadOS 13+ presents itself as a Mac, so a "Mac"
  /// with a touch screen is treated as an iPad.
  factory InstallInfo.fromBrowser({
    required String userAgent,
    required bool standalone,
    required int maxTouchPoints,
  }) {
    final ua = userAgent;
    final ios = RegExp('iPhone|iPad|iPod').hasMatch(ua) ||
        (ua.contains('Macintosh') && maxTouchPoints > 1);
    // Other browsers and in-app browsers on iPhone: Chrome, Firefox, Edge,
    // Opera, Google app, DuckDuckGo, and app webviews (no "Safari" in UA).
    final otherBrowser =
        RegExp('CriOS|FxiOS|EdgiOS|OPiOS|OPT/|GSA/|DuckDuckGo|YaBrowser')
            .hasMatch(ua);
    return InstallInfo(
      isWeb: true,
      isIos: ios,
      isSafari: ios && ua.contains('Safari') && !otherBrowser,
      isStandalone: standalone,
    );
  }

  /// iPhone/iPad in a browser, not installed yet: the guide applies.
  bool get showIosGuide => isWeb && isIos && !isStandalone;
}

/// Remembers that the guide was seen (one flag, no children's data).
abstract class InstallStore {
  bool get guideSeen;
  void markGuideSeen();
}

/// Used on Android and in tests.
class MemoryInstallStore implements InstallStore {
  @override
  bool guideSeen;
  MemoryInstallStore({this.guideSeen = false});

  @override
  void markGuideSeen() => guideSeen = true;
}
