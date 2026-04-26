// Custom bootstrap to optionally load Google Maps JS based on the bundled .env asset.
// This keeps web/index.html unchanged during development.

async function loadEnv() {
  try {
    const res = await fetch('assets/.env', { cache: 'no-cache' });
    if (!res.ok) return {};
    const text = await res.text();
    const env = {};
    for (const rawLine of text.split(/\r?\n/)) {
      const line = rawLine.trim();
      if (!line || line.startsWith('#')) continue;
      const idx = line.indexOf('=');
      if (idx === -1) continue;
      const key = line.slice(0, idx).trim();
      const value = line.slice(idx + 1).trim();
      env[key] = value;
    }
    return env;
  } catch (_) {
    return {};
  }
}

function loadScript(src, attrs) {
  return new Promise((resolve, reject) => {
    const existing = document.querySelector(`script[src="${src}"]`);
    if (existing) {
      resolve();
      return;
    }
    const s = document.createElement('script');
    s.src = src;
    s.async = true;
    s.defer = true;
    if (attrs) {
      for (const [k, v] of Object.entries(attrs)) {
        s.setAttribute(k, v);
      }
    }
    s.onload = () => resolve();
    s.onerror = () => reject(new Error(`Failed to load script: ${src}`));
    document.head.appendChild(s);
  });
}

(async () => {
  const env = await loadEnv();
  const mapProvider = (env.MAP_PROVIDER || 'osm').trim();
  const gmapsKey = (env.GOOGLE_MAPS_API_KEY || '').trim();

  // On web, google_maps_flutter uses a platform view. With CanvasKit the platform
  // view can steal pointer events and break Flutter overlays (sheets, lists).
  // Force the HTML renderer when Google Maps is enabled.
  const renderer = mapProvider === 'google' ? 'html' : 'canvaskit';
  window.flutterWebRenderer = renderer;
  window.flutterConfiguration = window.flutterConfiguration || {};
  window.flutterConfiguration.renderer = renderer;

  // google_maps_flutter for web requires the Google Maps JavaScript API to be
  // loaded on the page. Load it once before Flutter boots.
  if (mapProvider === 'google' && gmapsKey) {
    await loadScript(
      `https://maps.googleapis.com/maps/api/js?key=${encodeURIComponent(gmapsKey)}&v=weekly&loading=async`,
      {
        'data-snackymap-gmaps': '1',
      },
    ).catch((e) => {
      console.warn(e);
    });
  }

  await loadScript('flutter.js');

  if (!window._flutter) {
    window._flutter = {};
  }

  // Minimal buildConfig for dart2js builds.
  window._flutter.buildConfig = {
    engineRevision: '',
    builds: [
      {
        compileTarget: 'dart2js',
        renderer,
        mainJsPath: 'main.dart.js',
      },
    ],
  };

  if (!window._flutter.loader || !window._flutter.loader.load) {
    throw new Error('Flutter loader not available');
  }

  await window._flutter.loader.load({});
})();
