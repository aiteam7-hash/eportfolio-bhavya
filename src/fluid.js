// Interactive ink-in-water hero: a small Stable Fluids solver (Stam 1999) on WebGPU via vgpu.
import { effect, frameLoop, pingPong, sampler, surface, target } from "vgpu";
import { getGpu } from "./gfx/index.js";
import curlShader from "./fluid/curl.wgsl";
import vorticityShader from "./fluid/vorticity.wgsl";
import splatShader from "./fluid/splat.wgsl";
import divergenceShader from "./fluid/divergence.wgsl";
import fadeShader from "./fluid/fade.wgsl";
import pressureShader from "./fluid/pressure.wgsl";
import gradientShader from "./fluid/gradient.wgsl";
import advectShader from "./fluid/advect.wgsl";
import displayShader from "./fluid/display.wgsl";

const SIM = 128;            // velocity grid height in cells
const DYE = 640;            // ink texture height in texels
const PRESSURE_STEPS = 20;
const DT = 1 / 60;
const MAX_STEPS = 4;
const FMT = { format: "rgba16float" };

export async function startFluid(hero, canvas) {
  const gpu = await getGpu();
  const screen = surface(gpu, canvas, { dpr: [1, 1.5] });
  const samp = sampler(gpu, { minFilter: "linear", magFilter: "linear" });
  const aspect = () => canvas.clientWidth / Math.max(1, canvas.clientHeight);

  const sizes = () => {
    const a = aspect();
    return {
      sim: [Math.max(16, Math.round(SIM * a)), SIM],
      dye: [Math.max(16, Math.round(DYE * a)), DYE],
    };
  };
  let size = sizes();
  const velocity = pingPong(gpu, ...size.sim, FMT);
  const pressure = pingPong(gpu, ...size.sim, FMT);
  const dye = pingPong(gpu, ...size.dye, FMT);
  const curl = target(gpu, { size: size.sim, ...FMT });
  const divergence = target(gpu, { size: size.sim, ...FMT });

  const fx = (shader, params) => effect(gpu, shader, { set: { params, samp } });
  const simTexel = () => [1 / size.sim[0], 1 / size.sim[1]];
  const noSplats = { aspect: aspect(), radius: 0.003, count: 0, pad: 0, pts: [[0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]] };
  const curlFx = fx(curlShader, { texel: simTexel() });
  const vortFx = fx(vorticityShader, { texel: simTexel(), strength: 22, dt: DT });
  const splatVel = fx(splatShader, { ...noSplats, radius: 0.0025 });
  const splatDye = fx(splatShader, { ...noSplats, radius: 0.0024 });
  const divFx = fx(divergenceShader, { texel: simTexel() });
  const fadeFx = fx(fadeShader, { value: 0.8 });
  const pressureFx = fx(pressureShader, { texel: simTexel() });
  const gradFx = fx(gradientShader, { texel: simTexel() });
  const advectVel = fx(advectShader, { texel: simTexel(), dt: DT, dissipation: 1.2 });
  const advectDye = fx(advectShader, { texel: simTexel(), dt: DT, dissipation: 0.55 });
  const displayFx = fx(displayShader, { texel: [1 / size.dye[0], 1 / size.dye[1]] });

  screen.onResize(() => {
    const next = sizes();
    if (Math.abs(next.sim[0] - size.sim[0]) < 4) return; // ignore tiny changes so the ink survives
    size = next;
    for (const t of [velocity.read, velocity.write, pressure.read, pressure.write, curl, divergence]) t.resize(size.sim);
    for (const t of [dye.read, dye.write]) t.resize(size.dye);
    for (const f of [curlFx, vortFx, divFx, pressureFx, gradFx, advectVel, advectDye]) f.set({ params: { texel: simTexel() } });
    displayFx.set({ params: { texel: [1 / size.dye[0], 1 / size.dye[1]] } });
    bloomUntil = simTime + 1.2; // resizing clears the textures, so drop the ink again
  });

  // Where the ink pools: right of the name on wide screens, above it on tall ones.
  const home = () => (aspect() > 1 ? [0.68, 0.42] : [0.5, 0.3]);

  // Pointer: one splat per frame from the movement since the last frame.
  const pointer = { x: 0, y: 0, dx: 0, dy: 0, moved: false, seen: false };
  hero.addEventListener("pointermove", (e) => {
    const r = canvas.getBoundingClientRect();
    const x = (e.clientX - r.left) / r.width;
    const y = (e.clientY - r.top) / r.height;
    if (pointer.seen) { pointer.dx += x - pointer.x; pointer.dy += y - pointer.y; pointer.moved = true; }
    Object.assign(pointer, { x, y, seen: true });
  });
  hero.addEventListener("pointerleave", () => { pointer.seen = false; });

  let last = performance.now();
  let simTime = 0;
  let owed = 0;
  let bloomUntil = 1.4;
  let nextDrop = 0;

  const splatPass = (f, fxSplat, field, pts) => {
    if (!pts.length) return;
    const padded = [...pts, [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]].slice(0, 4);
    fxSplat.set({ params: { aspect: aspect(), count: pts.length, pts: padded }, src: field.read });
    f.pass(field.write, fxSplat);
    field.swap();
  };

  // Splats are gathered once per frame: a uniform written twice in one frame keeps only its last value.
  const addSplats = (f, steps) => {
    const vel = [];
    const ink = [];
    const [hx, hy] = home();
    const rand = (s) => (Math.random() - 0.5) * s;

    if (simTime < bloomUntil) {
      // Opening: a drop of ink hits the water and spreads out from one point.
      const a = Math.random() * Math.PI * 2;
      const x = hx + rand(0.04), y = hy + rand(0.04);
      vel.push([x, y, Math.cos(a) * 140, Math.sin(a) * 140]);
      ink.push([x, y, 0.1 * steps, 0]);
    } else if (simTime > nextDrop) {
      // Ambient: small drops keep the cloud alive when nobody is touching it.
      nextDrop = simTime + 0.25 + Math.random() * 0.3;
      const a = Math.random() * Math.PI * 2;
      const x = hx + rand(0.26), y = hy + rand(0.32);
      vel.push([x, y, Math.cos(a) * 45, Math.sin(a) * 45]);
      ink.push([x, y, 0.55, 0]);
    }
    if (pointer.moved) {
      vel.push([pointer.x, pointer.y, pointer.dx * 5200, pointer.dy * 5200]);
      ink.push([pointer.x, pointer.y, Math.min(0.18, Math.hypot(pointer.dx, pointer.dy) * 4), 0]);
      pointer.dx = pointer.dy = 0;
      pointer.moved = false;
    }
    splatPass(f, splatVel, velocity, vel);
    splatPass(f, splatDye, dye, ink);
  };

  const simulate = (f) => {
    curlFx.set({ velocity: velocity.read });
    f.pass(curl, curlFx);

    vortFx.set({ velocity: velocity.read, curl });
    f.pass(velocity.write, vortFx);
    velocity.swap();

    divFx.set({ velocity: velocity.read });
    f.pass(divergence, divFx);

    fadeFx.set({ src: pressure.read });
    f.pass(pressure.write, fadeFx);
    pressure.swap();
    for (let i = 0; i < PRESSURE_STEPS; i++) {
      pressureFx.set({ pressure: pressure.read, divergence });
      f.pass(pressure.write, pressureFx);
      pressure.swap();
    }

    gradFx.set({ pressure: pressure.read, velocity: velocity.read });
    f.pass(velocity.write, gradFx);
    velocity.swap();

    advectVel.set({ velocity: velocity.read, src: velocity.read });
    f.pass(velocity.write, advectVel);
    velocity.swap();

    advectDye.set({ velocity: velocity.read, src: dye.read });
    f.pass(dye.write, advectDye);
    dye.swap();
    simTime += DT;
  };

  // Fixed time step with catch-up, so the ink behaves the same at 30, 60 or 120 Hz.
  const step = (f) => {
    const now = performance.now();
    owed = Math.min(owed + (now - last) / 1000, MAX_STEPS * DT); // own clock: several loops share this gpu
    last = now;
    const steps = Math.max(1, Math.floor(owed / DT));
    owed -= steps * DT;
    addSplats(f, steps);
    for (let i = 0; i < steps; i++) simulate(f);
    displayFx.set({ dye: dye.read });
    f.pass(screen, displayFx);
  };

  hero.classList.add("ink-live");

  // Only simulate while the hero is on screen.
  let loop = null;
  new IntersectionObserver(([entry]) => {
    if (entry.isIntersecting && !loop) { last = performance.now(); loop = frameLoop(gpu, step); }
    else if (!entry.isIntersecting && loop) { loop.stop(); loop = null; }
  }).observe(hero);
}
