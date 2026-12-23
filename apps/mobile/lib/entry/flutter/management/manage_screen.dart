import 'package:flutter/material.dart';

import '../ui/layout.dart';

/// The rows of the Manage tab, in their order.
enum ManageEntry {
  devices(Icons.developer_board, 'Devices'),
  locations(Icons.place_outlined, 'Locations'),
  clientApps(Icons.smartphone, 'Client apps'),
  accessIds(Icons.key, 'Access identifiers'),
  notifications(Icons.notifications_outlined, 'Notifications'),
  account(Icons.account_circle_outlined, 'Account'),
  settings(Icons.settings_outlined, 'Settings'),
  about(Icons.info_outline, 'About');

  const ManageEntry(this.icon, this.title);

  final IconData icon;
  final String title;
}

/// The Manage tab: the management views, settings and about. It loads nothing.
class ManageScreen extends StatelessWidget {
  const ManageScreen({
    super.key,
    required this.onOpen,
    required this.onSignOut,
  });

  final void Function(ManageEntry entry) onOpen;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Sign out',
            onPressed: onSignOut,
          ),
        ],
      ),
      body: WideCap(
        child: ListView(
          children: [
            for (final entry in ManageEntry.values)
              ListTile(
                leading: Icon(entry.icon),
                title: Text(entry.title),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => onOpen(entry),
              ),
          ],
        ),
      ),
    );
  }
}
