struct Params { texel: vec2f }
@group(0) @binding(0) var<uniform> params: Params;
@group(0) @binding(1) var velocity: texture_2d<f32>;
@group(0) @binding(2) var samp: sampler;
fn v(uv: vec2f) -> vec2f { return textureSampleLevel(velocity, samp, uv, 0.0).xy; }
@fragment fn fs_main(@location(0) uv: vec2f) -> @location(0) vec4f {
  let t = params.texel;
  let l = v(uv - vec2f(t.x, 0.0)).y; let r = v(uv + vec2f(t.x, 0.0)).y;
  let b = v(uv - vec2f(0.0, t.y)).x; let tp = v(uv + vec2f(0.0, t.y)).x;
  return vec4f(0.5 * (r - l - tp + b), 0.0, 0.0, 1.0);
}
