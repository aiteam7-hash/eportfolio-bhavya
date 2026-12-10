struct Params { texel: vec2f, dt: f32, dissipation: f32 }
@group(0) @binding(0) var<uniform> params: Params;
@group(0) @binding(1) var velocity: texture_2d<f32>;
@group(0) @binding(2) var src: texture_2d<f32>;
@group(0) @binding(3) var samp: sampler;
@fragment fn fs_main(@location(0) uv: vec2f) -> @location(0) vec4f {
  let back = uv - params.dt * textureSampleLevel(velocity, samp, uv, 0.0).xy * params.texel;
  let value = textureSampleLevel(src, samp, back, 0.0) / (1.0 + params.dissipation * params.dt);
  return vec4f(value.xy, 0.0, 1.0);
}
