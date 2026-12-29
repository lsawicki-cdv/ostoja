import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const _licences = {
  'Inter': 'assets/fonts/Inter_LICENSE.txt',
  'Space Grotesk': 'assets/fonts/SpaceGrotesk_LICENSE.txt',
  'Roboto': 'assets/fonts/Roboto_LICENSE.txt',
};

/// Adds the bundled fonts to the licence page; Flutter lists only the packages
/// by itself.
void registerFontLicence() {
  LicenseRegistry.addLicense(() async* {
    for (final MapEntry(key: font, value: asset) in _licences.entries) {
      final text = await rootBundle.loadString(asset);
      // A file is bundled as released; the page cannot split CRLF paragraphs.
      yield LicenseEntryWithLineBreaks([font], text.replaceAll('\r\n', '\n'));
    }
  });
}
