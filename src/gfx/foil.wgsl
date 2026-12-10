// Holographic foil building blocks, adapted from the vgpu.sh "Holographic Card" example.

export fn roundedBox(p: vec2f, halfSize: vec2f, radius: f32) -> f32 {
  let q = abs(p) - halfSize + radius;
  return length(max(q, vec2f(0))) + min(max(q.x, q.y), 0.0) - radius;
}

export fn stroke(distance: f32, width: f32, aa: f32) -> f32 {
  return 1.0 - smoothstep(width, width + aa, abs(distance));
}

// Visible wavelengths (micrometres) to smooth display RGB.
fn wavelengthColor(wavelength: f32) -> vec3f {
  let response = (vec3f(wavelength) - vec3f(0.610, 0.545, 0.460)) / vec3f(0.045, 0.038, 0.032);
  let visible = smoothstep(0.380, 0.410, wavelength) * (1.0 - smoothstep(0.700, 0.780, wavelength));
  return exp(-0.5 * response * response) * visible;
}

// Reflection grating: m * wavelength = d * dot(L + V, across) (Stam, GPU Gems ch. 8).
export fn diffraction(across: vec2f, lightAndView: vec2f, spacing: f32) -> vec3f {
  let pathDifference = spacing * abs(dot(lightAndView, across));
  let along = dot(lightAndView, vec2f(-across.y, across.x));
  let envelope = exp(-along * along / 0.36);
  var reflected = vec3f(0);
  for (var order = 1; order <= 3; order++) {
    let m = f32(order);
    reflected += wavelengthColor(pathDifference / m) / (m * m);
  }
  return reflected * envelope;
}

// Pearlescent wash, leaning toward the portfolio's blues and violets.
export fn pearlColor(phase: f32) -> vec3f {
  return vec3f(0.56, 0.6, 0.78) + vec3f(0.4, 0.36, 0.26) * cos(6.2831853 * (phase + vec3f(0.05, 0.38, 0.63)));
}

export fn grain(point: vec2f) -> f32 {
  let p = vec2u(abs(point) * 2400.0);
  var n = (p.x * 1597334677u) ^ (p.y * 3812015801u);
  n = (n ^ (n >> 16u)) * 2246822519u;
  return f32(n & 1023u) / 1023.0 - 0.5;
}

// Wavy engraved contours: phase whose sine traces the foil lines.
export fn etchedPhase(p: vec2f, density: f32) -> f32 {
  let warp = vec2f(sin(p.y * 7.0 + sin(p.x * 4.0)) * 0.085, sin(p.x * 6.0 - p.y * 3.0) * 0.07);
  let q = p + warp - vec2f(0.13, 0.08);
  let radius = length(q * vec2f(1.0, 0.76));
  return radius * density + sin(atan2(q.y, q.x) * 3.0 + radius * 8.0) * 1.7;
}

// Unit vector across the contour grooves, in the plane, from screen derivatives.
export fn grooveAcross(p: vec2f, contour: f32) -> vec2f {
  let dx = dpdx(p);
  let dy = dpdy(p);
  let g = vec2f(dpdx(contour) * dy.y - dpdy(contour) * dx.y, dpdy(contour) * dx.x - dpdx(contour) * dy.x);
  return g / max(length(g), 0.00000001);
}
