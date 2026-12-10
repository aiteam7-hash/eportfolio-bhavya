import "./style.css";
import { startFluid } from "./fluid.js";
import { holoCard, foilBand, caustics } from "./gfx/index.js";

const hero = document.querySelector(".hero");
const still = matchMedia("(prefers-reduced-motion: reduce)").matches;

// No WebGPU, or the visitor asked for less motion: a still CSS watercolour stands in.
if (still) hero.classList.add("ink-static");
else startFluid(hero, hero.querySelector("canvas")).catch((err) => {
  console.warn("Fluid hero unavailable:", err);
  hero.classList.add("ink-static");
});

// Smaller vgpu graphics; each leaves its CSS look in place if WebGPU is missing.
if (navigator.gpu) {
  const quiet = (err) => console.warn("Graphic unavailable:", err);
  holoCard(document.querySelector(".portrait")).catch(quiet);
  caustics(document.querySelector(".values")).catch(quiet);
  foilBand(document.querySelector(".connect")).catch(quiet);
}

document.querySelector("[data-year]").textContent = new Date().getFullYear();
