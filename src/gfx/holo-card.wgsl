// The portrait as a tilting holographic card: photo under a pearlescent foil that the pointer lights.
import { roundedBox, stroke, diffraction, pearlColor, grain, etchedPhase, grooveAcross } from "./foil.wgsl";

struct Params {
  resolution: vec2f,
  tilt: vec2f,
  pointer: vec2f,  // light position in card units
  hover: f32,
  time: f32,
}
@group(0) @binding(0) var<uniform> params: Params;
@group(0) @binding(1) var photo: texture_2d<f32>;
@group(0) @binding(2) var linear: sampler;

const HALF = vec2f(0.72, 0.9);   // card half size; the canvas is 1/0.9 of the card
const FRAME = 0.06;             // foil border width

@fragment fn fs_main(@location(0) uv: vec2f) -> @location(0) vec4f {
  let res = max(params.resolution, vec2f(1));
  let screen = (uv - 0.5) * vec2f(res.x / res.y, 1.0) * 2.0;

  // Ray-plane hit on the tilted card (perspective from the example).
  let sx = sin(params.tilt.y); let cx = cos(params.tilt.y);
  let sy = sin(params.tilt.x); let cy = cos(params.tilt.x);
  let right = vec3f(cy, 0, -sy);
  let down = vec3f(sy * sx, cx, cy * sx);
  let normal = cross(right, down);
  let eye = vec3f(0, 0, 4.5);
  let ray = normalize(vec3f(screen, -4.5));
  let hit = eye - ray * (dot(eye, normal) / dot(ray, normal));
  let p = vec2f(dot(hit, right), dot(hit, down));
  let aa = max(length(fwidth(p)), 0.0006);

  let edge = roundedBox(p, HALF, 0.035);
  let silhouette = 1.0 - smoothstep(-aa, aa, edge);

  // Paper background with a soft navy shadow that shifts against the tilt.
  let paper = vec3f(0.957, 0.969, 0.988);
  let shadowBox = roundedBox(screen - vec2f(0.03, 0.07) + params.tilt * 0.25, HALF * 0.97, 0.06);
  let fade = smoothstep(0.0, 0.08, uv.x) * smoothstep(0.0, 0.08, 1.0 - uv.x) * smoothstep(0.0, 0.08, uv.y) * smoothstep(0.0, 0.08, 1.0 - uv.y);
  let shadow = exp(-max(shadowBox, 0.0) * 16.0) * 0.2 * fade; // fades out before the canvas edge
  let background = mix(paper, vec3f(0.05, 0.1, 0.3), shadow);

  let hover = clamp(params.hover, 0.0, 1.0);
  let delta = p - params.pointer;
  let sweep = delta.x * 0.72 + delta.y * 0.52 + sin(p.y * 4.0 + p.x * 3.0) * 0.08;
  let band = exp(-pow(sweep / 0.36, 2.0));
  let glint = exp(-pow(sweep / 0.08, 2.0));
  let spot = exp(-dot(delta * vec2f(1.05, 0.72), delta * vec2f(1.05, 0.72)) * 2.2);
  let light = band * spot * hover;

  let lightDir = normalize(vec3f(params.pointer, 1.2) - hit);
  let viewDir = normalize(eye - hit);
  let lv = vec2f(dot(lightDir + viewDir, right), dot(lightDir + viewDir, down));
  let illum = max(dot(normal, lightDir), 0.0) * max(dot(normal, viewDir), 0.0);

  let contour = etchedPhase(p, 120.0);
  let across = grooveAcross(p, contour);
  let lines = stroke(sin(contour), 0.06, min(fwidth(contour), 1.0));
  let pearl = pearlColor(dot(lv, vec2f(0.48, -0.32)) + p.y * 0.32 + contour * 0.003);
  let spectral = diffraction(across, lv, 1.65) * illum;
  let noise = grain(p + vec2f(2.0));

  // Photo inside the frame.
  let inner = roundedBox(p, HALF - FRAME, 0.02);
  let inPhoto = 1.0 - smoothstep(-aa, aa, inner);
  let photoUv = clamp(p / (2.0 * (HALF - FRAME)) + 0.5, vec2f(0), vec2f(1));
  var col = textureSampleLevel(photo, linear, photoUv, 0.0).rgb;
  // Foil laminate over the photo: faint engraved lines, a pearl wash and a silver glint.
  col += (lines * 0.2 * (pearl + spectral * 0.35)) * (0.3 + light * 1.6) * hover;
  col = mix(col, col * 0.55 + pearl * 0.6, light * 0.45);
  col += vec3f(1.0) * glint * spot * hover * 0.22;
  col += pearl * pow(max(noise + 0.5, 0.0), 24.0) * glint * spot * hover * 0.4;

  // Foil frame: brushed metal that turns iridescent in the light.
  var frame = vec3f(0.78, 0.81, 0.88) + noise * 0.05 + pearl * (0.18 + light * 0.6) + spectral * 0.25;
  frame += lines * pearl * (0.1 + light * 0.5);
  col = mix(frame, col, inPhoto);
  col = mix(col, col * 0.7, stroke(inner, 0.0012, aa)); // inner bevel line

  let rim = stroke(edge + 0.002, 0.001, aa * 0.7);
  col = mix(col, vec3f(1.0) * (0.85 + 0.3 * spot * hover), rim * 0.6);

  return vec4f(mix(background, col, silhouette), 1.0);
}
