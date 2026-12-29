import 'package:flutter/material.dart';

/// The banner both channel screens show when a load or refresh fails.
class ErrorBanner extends StatelessWidget {
  const ErrorBanner({
    super.key = const Key('error-banner'),
    required this.message,
  });

  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return MaterialBanner(
      backgroundColor: scheme.errorContainer,
      // This replaces the ambient style, so it must carry the font.
      contentTextStyle: Theme.of(context).textTheme.bodyMedium!
          .copyWith(color: scheme.onErrorContainer),
      content: Text(message),
      actions: const [SizedBox.shrink()],
    );
  }
}

/// Body before the first load: a spinner, or nothing when the banner explains.
class LoadingUnlessBanner extends StatelessWidget {
  const LoadingUnlessBanner({super.key, required this.hasBanner});

  final bool hasBanner;

  @override
  Widget build(BuildContext context) => hasBanner
      ? const SizedBox.shrink()
      : const Center(child: CircularProgressIndicator());
}
