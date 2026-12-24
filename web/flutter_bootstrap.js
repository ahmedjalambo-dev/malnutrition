{{flutter_js}}
{{flutter_build_config}}

// Fully offline:
// - no serviceWorkerSettings: offline support comes from our own sw.js
//   (registered in index.html), not from Flutter's service worker;
// - the rendering engine (CanvasKit) is loaded from this site, never a CDN;
// - fallback fonts point to a local path instead of fonts.gstatic.com, so a
//   missing character never triggers a request to Google (Inter and
//   Vazirmatn cover Latin and Arabic).
_flutter.loader.load({
  config: {
    canvasKitBaseUrl: 'canvaskit/',
    fontFallbackBaseUrl: 'assets/no-font-fallback/',
  },
});
