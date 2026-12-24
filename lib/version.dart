// The app version shown in the footer. Keep it equal to the version in
// pubspec.yaml (without the +build part); a test checks that they match.
const String appVersion = '1.2.1';

/// True in the test version (dev branch), built with
/// --dart-define=APP_CHANNEL=dev. Nurses' builds never set it.
const bool isDevBuild = String.fromEnvironment('APP_CHANNEL') == 'dev';

/// Footer text: "v1.2.1", or "v1.2.1 DEV" in the test version.
String versionLabel({bool dev = isDevBuild}) =>
    dev ? 'v$appVersion DEV' : 'v$appVersion';
