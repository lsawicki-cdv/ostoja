{{flutter_js}}
{{flutter_build_config}}

// No service worker; missing fallback fonts stay on this origin (the proxy answers 404).
_flutter.loader.load({config: {fontFallbackBaseUrl: '/font-fallback/'}});
