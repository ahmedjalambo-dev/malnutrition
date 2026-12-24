import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Inter and Vazirmatn are under the SIL Open Font License 1.1, which asks
/// that the licence ships with the font. It appears in the app's licence page.
void registerFontLicenses() {
  LicenseRegistry.addLicense(() async* {
    for (final (name, path) in const [
      ('Inter', 'assets/fonts/Inter/OFL.txt'),
      ('Vazirmatn', 'assets/fonts/Vazirmatn/OFL.txt'),
    ]) {
      yield LicenseEntryWithLineBreaks([name], await rootBundle.loadString(path));
    }
  });
}
