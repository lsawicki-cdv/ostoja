import 'package:flutter/widgets.dart';

/// Window width (dp) from which the wide layout applies.
const wideWindow = 840.0;

/// Width (dp) below which a narrow list has two columns, not three.
const narrowListBreakpoint = 600.0;

/// Narrowest card column in the wide layout.
const minColumn = 240.0;

/// Side padding of a card grid.
const sidePadding = 16.0;

/// Gap between cards.
const gap = 8.0;

/// Widest content of a single-column screen in the wide layout.
const maxContent = 720.0;

bool isWide(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= wideWindow;

/// Card columns for a list of [width] dp (the list's own width, not the window's).
int gridColumns({required bool wide, required double width}) {
  if (!wide) return width < narrowListBreakpoint ? 2 : 3;
  return ((width - 2 * sidePadding + gap) / (minColumn + gap)).floor().clamp(
    3,
    6,
  );
}

/// In a wide window centres [child] at most [maxContent] wide; otherwise [child].
class WideCap extends StatelessWidget {
  const WideCap({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!isWide(context)) return child;
    return Align(
      alignment: Alignment.topCenter,
      child: SizedBox(width: maxContent, child: child),
    );
  }
}
