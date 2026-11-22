import 'package:alchemist/alchemist.dart';
import 'package:ostoja_mobile/entry/flutter/error_banner.dart';

void main() {
  goldenTest(
    'error banner',
    fileName: 'error_banner',
    builder: () => GoldenTestGroup(
      children: [
        GoldenTestScenario(
          name: 'message',
          child: const ErrorBanner(message: 'Could not reach the server.'),
        ),
      ],
    ),
  );
}
