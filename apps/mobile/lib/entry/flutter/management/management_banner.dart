import 'package:flutter/material.dart';

import 'management_lock.dart';

/// Says that management is unlocked and offers "Lock"; empty while locked.
class ManagementBanner extends StatelessWidget {
  const ManagementBanner({super.key, required this.lock});

  final ManagementLock lock;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: lock,
    builder: (context, _) {
      if (lock.session == null) return const SizedBox.shrink();
      final colors = Theme.of(context).colorScheme;
      return Material(
        color: colors.secondaryContainer,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(
            children: [
              Icon(Icons.lock_open, color: colors.onSecondaryContainer),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Management unlocked',
                  style: TextStyle(color: colors.onSecondaryContainer),
                ),
              ),
              TextButton(
                onPressed: lock.lock,
                style: TextButton.styleFrom(
                  foregroundColor: colors.onSecondaryContainer,
                ),
                child: const Text('Lock'),
              ),
            ],
          ),
        ),
      );
    },
  );
}
