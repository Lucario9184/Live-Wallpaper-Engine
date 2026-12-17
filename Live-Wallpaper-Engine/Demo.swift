//
//  Demo.swift
//  MyApp
//
//  Created by Shobhit Soam on 15/12/26.
//

import Foundation
let demoHTML = """
<!doctype html><html><body style="margin:0;background:#0b0b1a;overflow:hidden">
<canvas id="c"></canvas>
<script>
const c = document.getElementById('c'), g = c.getContext('2d');
function resize(){ c.width = innerWidth; c.height = innerHeight; }
resize(); addEventListener('resize', resize);
const dots = Array.from({length: 120}, () => ({
  x: Math.random()*innerWidth, y: Math.random()*innerHeight,
  vx: (Math.random()-.5)*0.6, vy: (Math.random()-.5)*0.6
}));
let running = true, raf;
function frame(){
    let last = 0;
    function frame(now){
      if (running) raf = requestAnimationFrame(frame);
      const cap = window.wallpaperMaxFPS || 30;
      if (now && now - last < 1000 / cap - 2) return;
      last = now || 0;
  // ...the existing drawing code stays below, unchanged
  g.fillStyle = 'rgba(11,11,26,0.2)'; g.fillRect(0,0,c.width,c.height);
  g.fillStyle = '#7c8cff';
  for (const d of dots){
    d.x = (d.x + d.vx + c.width) % c.width;
    d.y = (d.y + d.vy + c.height) % c.height;
    g.beginPath(); g.arc(d.x, d.y, 2, 0, 6.283); g.fill();
  }
  if (running) raf = requestAnimationFrame(frame);
}
addEventListener('wallpaper-pause', () => { running = false; cancelAnimationFrame(raf); });
addEventListener('wallpaper-play',  () => { if (!running){ running = true; frame(); } });
frame();
</script></body></html>
"""
