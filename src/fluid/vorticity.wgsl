struct Params { texel: vec2f, strength: f32, dt: f32 }
@group(0) @binding(0) var<uniform> params: Params;
@group(0) @binding(1) var velocity: texture_2d<f32>;
@group(0) @binding(2) var curl: texture_2d<f32>;
@group(0) @binding(3) var samp: sampler;
fn c(uv: vec2f) -> f32 { return textureSampleLevel(curl, samp, uv, 0.0).x; }
@fragment fn fs_main(@location(0) uv: vec2f) -> @location(0) vec4f {
  let t = params.texel;
  let l = c(uv - vec2f(t.x, 0.0)); let r = c(uv + vec2f(t.x, 0.0));
  let b = c(uv - vec2f(0.0, t.y)); let tp = c(uv + vec2f(0.0, t.y));
  var force = 0.5 * vec2f(abs(tp) - abs(b), abs(r) - abs(l));
  force = force / (length(force) + 0.0001) * params.strength * c(uv) * vec2f(1.0, -1.0);
  let vel = textureSampleLevel(velocity, samp, uv, 0.0).xy + force * params.dt;
  return vec4f(clamp(vel, vec2f(-1000.0), vec2f(1000.0)), 0.0, 1.0);
}
