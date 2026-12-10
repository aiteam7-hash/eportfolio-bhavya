import "./style.css";
import { startFluid } from "./fluid.js";

const hero = document.querySelector(".hero");
const still = matchMedia("(prefers-reduced-motion: reduce)").matches;

// No WebGPU, or the visitor asked for less motion: a still CSS watercolour stands in.
if (still) hero.classList.add("ink-static");
else startFluid(hero, hero.querySelector("canvas")).catch((err) => {
  console.warn("Fluid hero unavailable:", err);
  hero.classList.add("ink-static");
});

document.querySelector("[data-year]").textContent = new Date().getFullYear();
