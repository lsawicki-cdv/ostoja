import 'package:alchemist/alchemist.dart';
import 'package:ostoja_mobile/entry/flutter/error_banner.dart';

import 'themed.dart';

void main() {
  goldenTest(
    'error banner',
    fileName: 'error_banner',
    builder: () => GoldenTestGroup(
      children: [
        for (final MapEntry(:key, :value) in inBothThemes(
          const ErrorBanner(message: 'Could not reach the server.'),
        ).entries)
          GoldenTestScenario(name: 'message, $key', child: value),
      ],
    ),
  );
}
