import 'dart:io';

import 'package:flutter/services.dart';

/// Loads the bundled families; a test file keeps them once loaded.
Future<void> loadAppFonts() async {
  const families = {
    'Inter': ['Inter-Regular', 'Inter-Medium'],
    'SpaceGrotesk': ['SpaceGrotesk-Medium', 'SpaceGrotesk-Bold'],
    'Roboto': ['Roboto-Regular'],
  };
  for (final MapEntry(key: family, value: files) in families.entries) {
    final loader = FontLoader(family);
    for (final file in files) {
      final font = File('assets/fonts/$file.ttf').readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(font)));
    }
    await loader.load();
  }
}
