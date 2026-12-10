// Turns dye density into watercolour on paper, in the portfolio's blue.
struct Params { texel: vec2f }
@group(0) @binding(0) var<uniform> params: Params;
@group(0) @binding(1) var dye: texture_2d<f32>;
@group(0) @binding(2) var samp: sampler;
fn d(uv: vec2f) -> f32 { return max(textureSampleLevel(dye, samp, uv, 0.0).x, 0.0); }
fn grain(p: vec2f) -> f32 { return fract(sin(dot(p, vec2f(12.9898, 78.233))) * 43758.5453); }
@fragment fn fs_main(@location(0) uv: vec2f) -> @location(0) vec4f {
  let t = params.texel * 1.5;
  let ink = 1.0 - exp(-max(d(uv) - 0.05, 0.0) * 1.6); // faint traces dry back to paper
  let slope = vec2f(d(uv + vec2f(t.x, 0.0)) - d(uv - vec2f(t.x, 0.0)), d(uv + vec2f(0.0, t.y)) - d(uv - vec2f(0.0, t.y)));
  let edge = clamp(length(slope) * 5.0, 0.0, 1.0) * smoothstep(0.02, 0.25, ink);

  let paper = vec3f(0.957, 0.969, 0.988);
  let wash = vec3f(0.62, 0.77, 1.0);
  let pigment = vec3f(0.10, 0.34, 0.90);
  let deep = vec3f(0.035, 0.10, 0.36);
  var col = mix(paper, wash, smoothstep(0.0, 0.2, ink));
  col = mix(col, pigment, smoothstep(0.15, 0.65, ink));
  col = mix(col, deep, smoothstep(0.6, 0.98, ink) * 0.85);
  col = mix(col, pigment * 0.8, edge * 0.45);   // pigment pools where the density changes fast
  col += (grain(uv * 1733.0) - 0.5) * 0.018;   // paper tooth
  return vec4f(col, 1.0);
}
