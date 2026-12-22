import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// IBM Plex is under the SIL Open Font License 1.1, which asks that the
/// licence ships with the font. It appears in the app's licence page.
void registerFontLicenses() {
  LicenseRegistry.addLicense(() async* {
    for (final (name, path) in const [
      ('IBM Plex Sans', 'assets/fonts/IBM_Plex_Sans/OFL.txt'),
      ('IBM Plex Sans Arabic', 'assets/fonts/IBM_Plex_Sans_Arabic/OFL.txt'),
    ]) {
      yield LicenseEntryWithLineBreaks([name], await rootBundle.loadString(path));
    }
  });
}
