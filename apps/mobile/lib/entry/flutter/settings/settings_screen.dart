import 'package:flutter/material.dart';

import '../../../domain/entities/theme_choice.dart';
import '../error_banner.dart';
import '../ui/layout.dart';
import 'theme_controller.dart';

/// The device's settings. The caller owns [controller].
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.controller});

  final ThemeController controller;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: WideCap(
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) => ListView(
            children: [
              if (controller.error case final error?)
                ErrorBanner(message: error),
              Padding(
                padding: const EdgeInsets.all(sidePadding),
                child: Semantics(
                  header: true,
                  child: Text(
                    'Theme',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ),
              RadioGroup<ThemeChoice>(
                groupValue: controller.choice,
                onChanged: (choice) => controller.choose(choice!),
                child: const Column(
                  children: [
                    RadioListTile(
                      value: ThemeChoice.system,
                      title: Text('Follow the system'),
                    ),
                    RadioListTile(
                      value: ThemeChoice.light,
                      title: Text('Light'),
                    ),
                    RadioListTile(value: ThemeChoice.dark, title: Text('Dark')),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
