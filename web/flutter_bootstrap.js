{{flutter_js}}
{{flutter_build_config}}

// Fully offline:
// - no serviceWorkerSettings: offline support comes from our own sw.js
//   (registered in index.html), not from Flutter's service worker;
// - the rendering engine (CanvasKit) is loaded from this site, never a CDN;
// - fallback fonts point to a local path instead of fonts.gstatic.com, so a
//   missing character never triggers a request to Google (Inter and
//   Vazirmatn cover Latin and Arabic);
// - every browser uses the same engine file, the one sw.js saves. By default
//   Chrome loads a second one, which would not be on the device offline.
_flutter.loader.load({
  config: {
    canvasKitBaseUrl: 'canvaskit/',
    canvasKitVariant: 'full',
    fontFallbackBaseUrl: 'assets/no-font-fallback/',
  },
});
