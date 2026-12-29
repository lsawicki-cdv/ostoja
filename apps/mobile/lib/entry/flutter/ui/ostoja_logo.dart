import 'package:flutter/material.dart';

import 'theme.dart';

/// The mark with the wordmark, stacked or in one row.
class OstojaLogo extends StatelessWidget {
  const OstojaLogo({super.key}) : _row = false;
  const OstojaLogo.row({super.key}) : _row = true;

  final bool _row;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final width = _row ? 40.0 : 72.0;
    final style = _row
        ? theme.textTheme.headlineSmall
        : theme.textTheme.headlineMedium;
    return Semantics(
      container: true,
      label: 'Ostoja',
      excludeSemantics: true,
      child: Flex(
        direction: _row ? Axis.horizontal : Axis.vertical,
        mainAxisSize: MainAxisSize.min,
        children: [
          // The brand kit's clear space.
          Padding(
            padding: EdgeInsets.all(width / 4),
            child: Image.asset(
              dark
                  ? 'assets/branding/mark_reversed.png'
                  : 'assets/branding/mark.png',
              width: width,
              // The house is 288 by 308; the place is kept while it loads.
              height: width * 308 / 288,
            ),
          ),
          Text(
            'ostoja',
            style: style!.copyWith(
              fontWeight: FontWeight.w700,
              color: dark ? Colors.white : ostojaGreen,
            ),
          ),
        ],
      ),
    );
  }
}
