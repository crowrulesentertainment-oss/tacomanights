/* Tacoma Nights v10.0 — shared experience and accessibility enhancements */
(()=>{"use strict";
const VERSION="10.0.0";
const start=()=>{
 document.documentElement.dataset.tnVersion=VERSION;
 const main=document.querySelector("main")||document.querySelector("[role=main]");
 if(main&&!main.id)main.id="main-content";
 if(main&&!document.getElementById("tn-v10-skip")){
  const skip=document.createElement("a");skip.id="tn-v10-skip";skip.href="#"+main.id;skip.textContent="Skip to main content";document.body.prepend(skip);
 }
 const header=document.querySelector("#site-header .site-header")||document.querySelector(".site-header");
 if(header&&!document.querySelector(".tn-v10-version")){
  const brand=header.querySelector(".brand-copy");
  if(brand){const badge=document.createElement("span");badge.className="tn-v10-version";badge.textContent="V10.0";badge.setAttribute("aria-label","Tacoma Nights version 10.0");brand.append(badge)}
 }
 const headerHost=document.getElementById("site-header");
 if(headerHost&&!document.getElementById("tn-v10-ribbon")){
  const ribbon=document.createElement("div");ribbon.id="tn-v10-ribbon";ribbon.className="tn-v10-ribbon";
  ribbon.innerHTML='<span><strong>2027 · THE YEAR OF TACOMA NIGHTS</strong></span><span>Season 2 planned return · January 15, 2027</span><a href="'+(document.body.dataset.root||"./")+'production-updates/">Production updates ↗</a>';
  headerHost.append(ribbon);
 }
 document.querySelectorAll('a[target="_blank"]').forEach(a=>{const rel=new Set((a.getAttribute("rel")||"").split(/\s+/).filter(Boolean));rel.add("noopener");rel.add("noreferrer");a.setAttribute("rel",[...rel].join(" "))});
 document.querySelectorAll("img:not([loading])").forEach(img=>{if(!img.closest(".tn2-hero,.hero,[data-hero-slide]"))img.loading="lazy";img.decoding="async"});
 if(!document.getElementById("tn-v10-top")){
  const top=document.createElement("button");top.id="tn-v10-top";top.className="tn-v10-top";top.type="button";top.textContent="↑";top.setAttribute("aria-label","Back to top");top.addEventListener("click",()=>window.scrollTo({top:0,behavior:matchMedia("(prefers-reduced-motion: reduce)").matches?"auto":"smooth"}));document.body.append(top);
  const update=()=>top.classList.toggle("is-visible",window.scrollY>650);
  window.addEventListener("scroll",update,{passive:true});update();
 }
 document.querySelectorAll("form").forEach(form=>{if(!form.hasAttribute("novalidate"))form.setAttribute("aria-live","off")});
 const meta=document.querySelector('meta[name="tn-version"]')||document.createElement("meta");meta.name="tn-version";meta.content=VERSION;if(!meta.parentNode)document.head.append(meta);
};
if(document.readyState==="loading")document.addEventListener("DOMContentLoaded",start,{once:true});else start();
})();