/* Shared Tacoma Nights behavior: accessible nav, active links, footer year. */
(() => {
  "use strict";
  const nav = document.querySelector("#primaryNav,#primary-nav");
  const menu = document.querySelector("#menuToggle,#menu-toggle");
  if (nav && menu) {
    menu.addEventListener("click", () => {
      const open = nav.classList.toggle("open");
      menu.setAttribute("aria-expanded", String(open));
      document.body.style.overflow = open ? "hidden" : "";
    });
    nav.addEventListener("click", e => {
      if (e.target.closest("a")) {
        nav.classList.remove("open");
        menu.setAttribute("aria-expanded", "false");
        document.body.style.overflow = "";
      }
    });
    document.addEventListener("keydown", e => {
      if (e.key === "Escape") {
        nav.classList.remove("open");
        menu.setAttribute("aria-expanded", "false");
        document.body.style.overflow = "";
        nav.querySelectorAll("details[open]").forEach(d => d.open = false);
      }
    });
  }
  document.querySelectorAll("[data-year],#year").forEach(el => el.textContent = new Date().getFullYear());
  const main = document.querySelector("main");
  if (main && !main.id) main.id = "main-content";
  if (!document.querySelector(".tn-skip-link")) {
    const skip = document.createElement("a");
    skip.className = "tn-skip-link"; skip.href = "#main-content"; skip.textContent = "Skip to main content";
    document.body.prepend(skip);
  }
})();
