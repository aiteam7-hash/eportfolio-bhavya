// Sunlight through moving water, cast on the values band. Iterated-warp caustic pattern.
struct Params {
  resolution: vec2f,
  pointer: vec2f,  // uv, far away when absent
  time: f32,
}
@group(0) @binding(0) var<uniform> params: Params;

@fragment fn fs_main(@location(0) uv: vec2f) -> @location(0) vec4f {
  let res = max(params.resolution, vec2f(1));
  let aspect = res.x / res.y;
  // The pattern is tuned for coordinates far from the origin.
  var p = uv * vec2f(aspect, 1.0) * 5.0 - 250.0;
  // A touch of the pointer bends the light like a finger in the water.
  let pp = params.pointer * vec2f(aspect, 1.0) * 5.0 - 250.0;
  let d = p - pp;
  p += d * 0.5 * exp(-dot(d, d) * 0.4);

  let t = params.time * 0.25;
  var i = p;
  var c = 1.0;
  let inten = 0.005;
  for (var n = 0; n < 5; n++) {
    let tn = t * (1.0 - 3.5 / f32(n + 1));
    i = p + vec2f(cos(tn - i.x) + sin(tn + i.y), sin(tn - i.y) + cos(tn + i.x));
    c += 1.0 / length(vec2f(p.x / (sin(i.x + tn) / inten), p.y / (cos(i.y + tn) / inten)));
  }
  c /= 5.0;
  c = 1.17 - pow(c, 1.4);
  let caustic = pow(abs(c), 8.0);

  let base = vec3f(0.902, 0.925, 0.965);  // #e6ecf6
  let col = base + vec3f(0.55, 0.72, 1.0) * clamp(caustic, 0.0, 1.0) * 0.28 - vec3f(0.02, 0.015, 0.0) * (1.0 - uv.y);
  return vec4f(col, 1.0);
}
