import 'package:flutter/material.dart';

import '../../config/app_version.dart';
import '../ui/layout.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('About')),
      body: WideCap(
        child: ListView(
          padding: const EdgeInsets.all(sidePadding),
          children: [
            Text('Ostoja', style: Theme.of(context).textTheme.headlineSmall),
            const Text('Version $appVersion'),
            const SizedBox(height: sidePadding),
            const Text('Licence: GPL-3.0-or-later'),
            const SizedBox(height: sidePadding),
            const Text(
              'Credits to Supla (AC SOFTWARE SP. Z O.O.): the protocol '
              'definitions for live updates are ported from supla-core, and '
              "Supla's CA certificate comes from supla-android.",
            ),
            const SizedBox(height: sidePadding),
            // Not SelectableText: that is a tap target lower than 48 dp.
            const SelectionArea(
              child: Text('https://github.com/lsawicki-cdv/ostoja'),
            ),
            const SizedBox(height: sidePadding),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton(
                onPressed: () => showLicensePage(
                  context: context,
                  applicationName: 'Ostoja',
                  applicationVersion: appVersion,
                ),
                child: const Text('Open-source licences'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
