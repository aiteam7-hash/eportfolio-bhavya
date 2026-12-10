// Shared WebGPU context and the page's smaller vgpu graphics.
import { effect, frameLoop, init, sampler, surface, texture } from "vgpu";
import holoShader from "./holo-card.wgsl";
import foilShader from "./foil-band.wgsl";
import causticsShader from "./caustics.wgsl";

let gpuReady;
export const getGpu = () => (gpuReady ??= init());

const still = matchMedia("(prefers-reduced-motion: reduce)").matches;
const ease = (from, to, dt, rate = 10) => from + (to - from) * (1 - Math.exp(-rate * dt));

// One canvas, one fullscreen effect, a loop that only runs while the canvas is on screen.
async function mount(canvas, shader, set, tick) {
  const gpu = await getGpu();
  const out = surface(gpu, canvas, { dpr: [1, 2] });
  const fx = effect(gpu, shader, { set: { ...set, params: { ...set.params, resolution: out.size } } });
  out.onResize(() => fx.set({ params: { resolution: out.size } }));
  let last = performance.now();
  let loop = null;
  const run = (f) => {
    const now = performance.now();
    tick(fx, Math.min((now - last) / 1000, 0.1), now / 1000);
    last = now;
    f.pass(out, fx);
  };
  new IntersectionObserver(([e]) => {
    if (e.isIntersecting && !loop) { last = performance.now(); loop = frameLoop(gpu, run, still ? { fps: 2 } : undefined); }
    else if (!e.isIntersecting && loop) { loop.stop(); loop = null; }
  }).observe(canvas);
  canvas.classList.add("live");
  return gpu;
}

// Portrait as a holographic card that tilts toward the pointer.
export async function holoCard(figure) {
  const img = figure.querySelector("img");
  const canvas = figure.querySelector("canvas");
  await img.decode();
  const bitmap = await createImageBitmap(img);
  const gpu = await getGpu();
  const photo = texture(gpu, {
    kind: "2d", size: [bitmap.width, bitmap.height], format: "rgba8unorm",
    usage: ["texture_binding", "copy_dst", "render_attachment"], label: "portrait",
  });
  gpu.gpu.queue.copyExternalImageToTexture({ source: bitmap }, { texture: photo.gpu }, [bitmap.width, bitmap.height]);

  const goal = { x: 0, y: 0, hover: 0 };
  const now = { tx: 0, ty: 0, x: 0.3, y: -0.4, hover: 0 };
  addEventListener("pointermove", (e) => {
    const r = canvas.getBoundingClientRect();
    const half = r.height / 2;
    goal.x = (e.clientX - r.left - r.width / 2) / half;
    goal.y = (e.clientY - r.top - r.height / 2) / half;
    // Foil wakes up as the pointer approaches the card, fully lit on top of it.
    const out = Math.hypot(Math.max(0, Math.abs(goal.x) - 0.72), Math.max(0, Math.abs(goal.y) - 0.9));
    const k = Math.max(0, 1 - out / 0.8);
    goal.hover = k * k * (3 - 2 * k);
  }, { passive: true });

  await mount(canvas, holoShader, {
    params: { tilt: [0, 0], pointer: [0.3, -0.4], hover: 0, time: 0 },
    photo,
    linear: sampler(gpu, { minFilter: "linear", magFilter: "linear" }),
  }, (fx, dt, t) => {
    // Idle: a slow light drifts across so the foil is visible on touch screens too.
    const idle = still ? 0 : 0.35;
    const lit = Math.max(goal.hover, idle);
    const lx = goal.hover > 0.05 ? goal.x : Math.cos(t * 0.5) * 0.7;
    const ly = goal.hover > 0.05 ? goal.y : Math.sin(t * 0.37) * 0.8;
    const tilt = still ? 0 : goal.hover;
    now.tx = ease(now.tx, Math.max(-1, Math.min(1, goal.x)) * 0.22 * tilt, dt);
    now.ty = ease(now.ty, -Math.max(-1, Math.min(1, goal.y)) * 0.16 * tilt, dt);
    now.x = ease(now.x, lx, dt, 6);
    now.y = ease(now.y, ly, dt, 6);
    now.hover = ease(now.hover, lit, dt, 6);
    fx.set({ params: { tilt: [now.tx, now.ty], pointer: [now.x, now.y], hover: now.hover, time: t } });
  });
  figure.classList.add("holo-live");
}

// Navy foil behind the LinkedIn section.
export async function foilBand(section) {
  const canvas = section.querySelector("canvas");
  const goal = { x: 0, y: 0, hover: 0 };
  const now = { x: 0, y: 0, hover: 0 };
  section.addEventListener("pointermove", (e) => {
    const r = canvas.getBoundingClientRect();
    goal.x = ((e.clientX - r.left) / r.width - 0.72) * (r.width / r.height) * 1.3;
    goal.y = ((e.clientY - r.top) / r.height - 0.5) * 1.3;
    goal.hover = 1;
  });
  section.addEventListener("pointerleave", () => { goal.hover = 0; });

  await mount(canvas, foilShader, { params: { pointer: [0, 0], hover: 0, time: 0 } }, (fx, dt, t) => {
    const lx = goal.hover ? goal.x : Math.cos(t * 0.3) * 0.6;
    const ly = goal.hover ? goal.y : Math.sin(t * 0.23) * 0.35;
    now.x = ease(now.x, lx, dt, 5);
    now.y = ease(now.y, ly, dt, 5);
    now.hover = ease(now.hover, goal.hover, dt, 4);
    fx.set({ params: { pointer: [now.x, now.y], hover: now.hover, time: still ? 0 : t } });
  });
}

// Water light moving across the values band.
export async function caustics(section) {
  const canvas = section.querySelector("canvas");
  const goal = [-10, -10];
  const now = [-10, -10];
  section.addEventListener("pointermove", (e) => {
    const r = canvas.getBoundingClientRect();
    goal[0] = (e.clientX - r.left) / r.width;
    goal[1] = (e.clientY - r.top) / r.height;
    if (now[0] < -5) now.splice(0, 2, ...goal);
  });
  section.addEventListener("pointerleave", () => { goal[0] = goal[1] = now[0] = now[1] = -10; });

  await mount(canvas, causticsShader, { params: { pointer: [-10, -10], time: 0 } }, (fx, dt, t) => {
    if (now[0] > -5) { now[0] = ease(now[0], goal[0], dt, 4); now[1] = ease(now[1], goal[1], dt, 4); }
    fx.set({ params: { pointer: now, time: still ? 20 : t } });
  });
}
