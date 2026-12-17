//
//  Demo.swift
//  Live-Wallpaper-Engine
//

/// Built-in demo wallpaper: drifting dots on a dark canvas.
///
/// Shown when no wallpaper is selected in the library. It also works as a small
/// example of a well-behaved web wallpaper, because it:
/// - stops its animation loop on the `wallpaper-pause` event and resumes on `wallpaper-play`
/// - reads `window.wallpaperMaxFPS` (set by `WebRenderer.setMaxFPS`) and limits its own frame rate
let demoHTML = """
<!doctype html>
<html>
<head>
<meta charset="utf-8">
<style>
  html, body { margin: 0; height: 100%; background: #0b0b1a; overflow: hidden; }
  canvas { display: block; }
</style>
</head>
<body>
<canvas id="c"></canvas>
<script>
const canvas = document.getElementById('c');
const g = canvas.getContext('2d');

function resize() {
  canvas.width = window.innerWidth;
  canvas.height = window.innerHeight;
}
resize();
window.addEventListener('resize', resize);

// Dots drift slowly and wrap around the screen edges.
const dots = Array.from({ length: 120 }, () => ({
  x: Math.random() * window.innerWidth,
  y: Math.random() * window.innerHeight,
  vx: (Math.random() - 0.5) * 0.6,
  vy: (Math.random() - 0.5) * 0.6
}));

let running = true;
let raf = 0;
let last = 0;

function frame(now) {
  if (!running) return;
  raf = requestAnimationFrame(frame);

  // Honor the frame-rate cap from the app (defaults to 30 fps).
  const cap = window.wallpaperMaxFPS || 30;
  if (now - last < 1000 / cap - 2) return;
  last = now;

  // Translucent fill leaves short trails behind the dots.
  g.fillStyle = 'rgba(11, 11, 26, 0.2)';
  g.fillRect(0, 0, canvas.width, canvas.height);

  g.fillStyle = '#7c8cff';
  for (const d of dots) {
    d.x = (d.x + d.vx + canvas.width) % canvas.width;
    d.y = (d.y + d.vy + canvas.height) % canvas.height;
    g.beginPath();
    g.arc(d.x, d.y, 2, 0, Math.PI * 2);
    g.fill();
  }
}

// The app sends these events when the desktop is covered, the screen sleeps,
// or power settings pause playback.
window.addEventListener('wallpaper-pause', () => {
  running = false;
  cancelAnimationFrame(raf);
});

window.addEventListener('wallpaper-play', () => {
  if (running) return;
  running = true;
  raf = requestAnimationFrame(frame);
});

raf = requestAnimationFrame(frame);
</script>
</body>
</html>
"""
