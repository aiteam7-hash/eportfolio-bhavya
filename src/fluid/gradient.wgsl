struct Params { texel: vec2f }
@group(0) @binding(0) var<uniform> params: Params;
@group(0) @binding(1) var pressure: texture_2d<f32>;
@group(0) @binding(2) var velocity: texture_2d<f32>;
@group(0) @binding(3) var samp: sampler;
fn p(uv: vec2f) -> f32 { return textureSampleLevel(pressure, samp, uv, 0.0).x; }
@fragment fn fs_main(@location(0) uv: vec2f) -> @location(0) vec4f {
  let t = params.texel;
  let g = vec2f(p(uv + vec2f(t.x, 0.0)) - p(uv - vec2f(t.x, 0.0)), p(uv + vec2f(0.0, t.y)) - p(uv - vec2f(0.0, t.y)));
  return vec4f(textureSampleLevel(velocity, samp, uv, 0.0).xy - g, 0.0, 1.0);
}
