// Navy holographic foil behind the LinkedIn invitation: engraved contours lit by the pointer.
import { stroke, diffraction, pearlColor, grain, etchedPhase, grooveAcross } from "./foil.wgsl";

struct Params {
  resolution: vec2f,
  pointer: vec2f,  // light position in the same units as p
  hover: f32,
  time: f32,
}
@group(0) @binding(0) var<uniform> params: Params;

@fragment fn fs_main(@location(0) uv: vec2f) -> @location(0) vec4f {
  let res = max(params.resolution, vec2f(1));
  let p = (uv - vec2f(0.72, 0.5)) * vec2f(res.x / res.y, 1.0) * 1.3;
  let aa = max(length(fwidth(p)), 0.0006);

  let delta = p - params.pointer;
  let sweep = delta.x * 0.7 + delta.y * 0.5 + sin(p.y * 3.0 + p.x * 2.0 + params.time * 0.2) * 0.1;
  let band = exp(-pow(sweep / 0.5, 2.0));
  let spot = exp(-dot(delta, delta) * 1.6);
  let light = band * spot * (0.35 + 0.65 * params.hover);

  let lv = normalize(vec2f(params.pointer - p) + vec2f(0.0001)) * 0.9;
  let contour = etchedPhase(p * 0.8, 90.0);
  let across = grooveAcross(p, contour);
  let lines = stroke(sin(contour), 0.08, min(fwidth(contour), 1.0));
  let pearl = pearlColor(dot(lv, vec2f(0.48, -0.32)) + p.y * 0.3 + contour * 0.003 + params.time * 0.02);
  let spectral = diffraction(across, lv, 1.65);

  var col = vec3f(0.051, 0.102, 0.227) + grain(p + 3.0) * 0.012;      // #0d1a3a
  col += lines * (vec3f(0.035, 0.05, 0.1) + (pearl * 0.35 + spectral * 0.25) * light);
  col += pearl * light * 0.12;
  // Fade the engraving out behind the text on the left.
  let textSide = smoothstep(0.15, 0.6, uv.x);
  col = mix(vec3f(0.051, 0.102, 0.227), col, 0.35 + 0.65 * textSide);
  return vec4f(col, 1.0);
}
