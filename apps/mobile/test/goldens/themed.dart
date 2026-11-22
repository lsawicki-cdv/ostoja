import 'package:flutter/material.dart';
import 'package:ostoja_mobile/entry/flutter/ui/theme.dart';

/// Scenario children in the Ostoja theme, light and dark.
Map<String, Widget> inBothThemes(Widget child) => {
  'light': _in(Brightness.light, child),
  'dark': _in(Brightness.dark, child),
};

Widget _in(Brightness brightness, Widget child) {
  final theme = ostojaTheme(brightness);
  return Theme(
    data: theme,
    child: ColoredBox(
      color: theme.colorScheme.surface,
      child: Material(type: MaterialType.transparency, child: child),
    ),
  );
}
