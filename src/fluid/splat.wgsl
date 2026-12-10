// Adds up to four gaussian splats. Velocity uses zw as the push; dye uses z as the amount.
struct Params { aspect: f32, radius: f32, count: f32, pad: f32, pts: array<vec4f, 4> }
@group(0) @binding(0) var<uniform> params: Params;
@group(0) @binding(1) var src: texture_2d<f32>;
@group(0) @binding(2) var samp: sampler;
@fragment fn fs_main(@location(0) uv: vec2f) -> @location(0) vec4f {
  var add = vec2f(0.0);
  for (var i = 0u; i < 4u; i++) {
    if (f32(i) >= params.count) { break; }
    let s = params.pts[i];
    var d = uv - s.xy;
    d.x *= params.aspect;
    add += exp(-dot(d, d) / params.radius) * s.zw;
  }
  return vec4f(textureSampleLevel(src, samp, uv, 0.0).xy + add, 0.0, 1.0);
}
