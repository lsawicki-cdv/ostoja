import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Adds the bundled Roboto font to the licence page; Flutter lists only the
/// packages by itself.
void registerFontLicence() {
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Roboto',
    ], await rootBundle.loadString('assets/fonts/Roboto_LICENSE.txt'));
  });
}
