/* Ensure every page using the shared platform shell receives the global navigation. */
(() => {
  "use strict";
  if (!window.__TN_SITE_NAV_INIT && !document.querySelector("#primaryNav,#primary-nav")) {
    const script = document.createElement("script");
    script.src = new URL("site-navigation.js", new URL("./", document.currentScript.src)).href;
    document.head.append(script);
  }
})();
/* Shared Tacoma Nights behavior: accessible nav, active links, footer year. */
(() => {
  "use strict";
  const nav = document.querySelector("#primaryNav,#primary-nav");
  const menu = document.querySelector("#menuToggle,#menu-toggle");
  if (nav) {
    nav.addEventListener("click", e => {
      if (e.target.closest("a")) {
        nav.classList.remove("open");
        if (menu) menu.setAttribute("aria-expanded", "false");
        document.body.style.overflow = "";
      }
    });
    document.addEventListener("keydown", e => {
      if (e.key === "Escape") {
        nav.classList.remove("open");
        if (menu) menu.setAttribute("aria-expanded", "false");
        document.body.style.overflow = "";
        nav.querySelectorAll("details[open]").forEach(d => d.open = false);
      }
    });
  }
  document.querySelectorAll("[data-year],#year").forEach(el => el.textContent = new Date().getFullYear());
  const main = document.querySelector("main");
  if (main && !main.id) main.id = "main-content";

})();
