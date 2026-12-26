(() => {
  "use strict";
  const db = window.TACOMA_SUPABASE;
  const track = document.getElementById("homeTickerTrack");
  const ticker = document.getElementById("homeTicker");
  if (!db) { console.error("Tacoma Nights ticker: Supabase client unavailable."); return; }
  const escapeText = value => String(value ?? "");
  const safeTickerUrl = value => {
    const candidate = String(value || "community.html").trim();
    try {
      const parsed = new URL(candidate, window.location.href);
      return ["http:", "https:"].includes(parsed.protocol) ? candidate : "community.html";
    } catch (_) {
      return "community.html";
    }
  };
  const createTickerNode = item => {
    const link = document.createElement("a");
    link.className = "ticker-item";
    link.href = safeTickerUrl(item.link_url);
    link.target = "_blank";
    link.rel = "noopener noreferrer";
    link.setAttribute("aria-label", "Open " + escapeText(item.message || item.label || "Tacoma Nights announcement"));
    const label = document.createElement("b");
    label.className = "ticker-label";
    label.textContent = "◆ " + escapeText(item.label || "TACOMA NIGHTS");
    const message = document.createElement("span");
    message.className = "ticker-message";
    message.textContent = escapeText(item.message);
    link.append(label, message);
    return link;
  };
  let tickerItems = [];
  let tickerResizeObserver = null;
  const reducedMotion = window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches;
  function renderTicker(items) {
    if (!track || !ticker) return;
    track.replaceChildren();
    items.forEach(item => track.append(createTickerNode(item)));
    if (!items.length) { ticker.hidden = true; return; }
    ticker.hidden = false;
    // Build a full-width sequence before duplicating it. This prevents blank gaps
    // on wide monitors when only a few announcements are active.
    if (!reducedMotion) {
      const originals = Array.from(track.children);
      let copies = 0;
      while (track.scrollWidth < ticker.clientWidth * 1.15 && copies < 10) {
        originals.forEach(node => track.append(node.cloneNode(true)));
        copies++;
      }
      const seamlessSet = Array.from(track.children);
      seamlessSet.forEach(node => {
        const clone = node.cloneNode(true);
        clone.setAttribute("aria-hidden", "true");
        clone.querySelectorAll("a,button,[tabindex]").forEach(el => el.setAttribute("tabindex", "-1"));
        track.append(clone);
      });
      const loopDistance = track.scrollWidth / 2;
      // A consistent pixel-per-second rate makes short and long tickers feel equally smooth.
      const duration = Math.max(22, loopDistance / 48);
      track.style.setProperty("--ticker-duration", duration.toFixed(2) + "s");
    } else {
      track.style.removeProperty("--ticker-duration");
    }
  }
  async function loadTicker() {
    if (!track) return;
    const now = new Date().toISOString();
    const { data, error } = await db.from("tn_home_ticker_items")
      .select("id,label,message,link_url,sort_order")
      .eq("is_active", true)
      .or("starts_at.is.null,starts_at.lte." + now)
      .or("ends_at.is.null,ends_at.gt." + now)
      .order("sort_order", { ascending: true })
      .limit(40);
    if (error) {
      console.error("Tacoma Nights ticker could not load:", error.message);
      if (ticker) ticker.hidden = true;
      return;
    }
    tickerItems = data || [];
    renderTicker(tickerItems);
    if (!tickerResizeObserver && "ResizeObserver" in window && ticker) {
      tickerResizeObserver = new ResizeObserver(() => {
        if (!ticker.hidden && tickerItems.length) renderTicker(tickerItems);
      });
      tickerResizeObserver.observe(ticker);
    }
    if (document.fonts && document.fonts.ready) {
      document.fonts.ready.then(() => {
        if (!ticker.hidden && tickerItems.length) renderTicker(tickerItems);
      }).catch(() => {});
    }
    if (ticker) ticker.dataset.managed = "true";
  }
  loadTicker();

  const sectionMap = {
    hero: { id: "hero", title: ".hero-copy h1", description: ".hero-copy>p:not(.eyebrow)", eyebrow: ".hero-copy>.eyebrow" },
    landmarks: { id: "landmarks", title: ".landmark-heading h2", description: ".landmark-heading>p:not(.eyebrow)", eyebrow: ".landmark-heading>.eyebrow" },
    intro: { id: "intro", title: ".intro-copy h2", description: ".intro-copy>p:not(.eyebrow)", eyebrow: ".intro-copy>.eyebrow" },
    shows: { id: "shows", title: ".section-head h2", description: ".section-head>p", eyebrow: ".section-head .eyebrow" },
    schedule: { id: "schedule", title: ".section-head h2", description: ".section-head>p", eyebrow: ".section-head .eyebrow" },
    segments: { id: "segments", title: ".section-head h2", description: ".section-head>p", eyebrow: ".section-head .eyebrow" },
    region: { id: "region", title: ".region-grid h2", description: ".region-grid>div>p:not(.eyebrow)", eyebrow: ".region-grid>.reveal>.eyebrow" },
    community: { id: "community", title: ".section-head h2", description: ".section-head>p", eyebrow: ".section-head .eyebrow" },
    partners: { id: "partners", title: ".partner-band h2", description: ".partner-band .wrap>p:not(.eyebrow)", eyebrow: ".partner-band .eyebrow" }
  };
  const addCustomSection = item => {
    if (item.layout === "holiday") {
      const section = document.createElement("section");
      section.id = item.section_key;
      section.className = "content managed-custom-section managed-holiday-section";
      section.dataset.homeSection = item.section_key;
      const style = document.createElement("style");
      style.textContent = ".managed-holiday-section{position:relative;isolation:isolate;overflow:hidden;padding:clamp(38px,5vw,68px) 0;background:radial-gradient(ellipse at 15% 50%,#a51f3938,transparent 42%),radial-gradient(ellipse at 85% 20%,#d3b27620,transparent 38%),linear-gradient(115deg,#10151e,#171018 52%,#0c1418);border-block:1px solid #d3b27675}.managed-holiday-section:before{content:'✦  ✧  ✦';position:absolute;right:5%;top:12%;color:#d3b27655;font-size:clamp(2rem,7vw,5rem);letter-spacing:.35em;pointer-events:none}.managed-holiday-inner{width:min(1120px,calc(100% - 48px));margin:auto;position:relative}.managed-holiday-section .eyebrow{color:#e7c98e}.managed-holiday-section h2{max-width:900px;margin:15px 0 17px;font:900 clamp(3.2rem,7vw,6.2rem)/.86 'Barlow Condensed',sans-serif;text-transform:uppercase;color:#fff}.managed-holiday-section .holiday-description{max-width:800px;color:#f5e8ce;font-size:clamp(1.05rem,1.9vw,1.4rem);line-height:1.55}.managed-holiday-section .holiday-body{max-width:820px;color:#d5dbe3;line-height:1.85;white-space:pre-line}.managed-holiday-section .holiday-ornament{position:absolute;right:0;top:50%;transform:translateY(-50%);width:116px;height:116px;display:grid;place-items:center;border:1px solid #d3b27680;border-radius:50%;background:radial-gradient(circle,#d3b27622,#a51f3918 65%,transparent 67%);color:#f0d49c;font-size:3rem;box-shadow:0 0 45px #d3b27618,inset 0 0 28px #d3b27612}@media(max-width:680px){.managed-holiday-section .holiday-ornament{display:none}.managed-holiday-inner{width:calc(100% - 32px)}}";
      const wrap = document.createElement("div"); wrap.className = "managed-holiday-inner";
      if (item.eyebrow) { const eyebrow = document.createElement("p"); eyebrow.className = "eyebrow"; eyebrow.textContent = item.eyebrow; wrap.append(eyebrow); }
      const title = document.createElement("h2"); title.textContent = item.title; wrap.append(title);
      if (item.description) { const desc = document.createElement("p"); desc.className = "holiday-description"; desc.textContent = item.description; wrap.append(desc); }
      if (item.body) { const body = document.createElement("p"); body.className = "holiday-body"; body.textContent = item.body; wrap.append(body); }
      const ornament = document.createElement("div"); ornament.className = "holiday-ornament"; ornament.setAttribute("aria-hidden","true"); ornament.textContent = "253"; wrap.append(ornament);
      section.append(style,wrap);
      return section;
    }

    let section = document.getElementById(item.section_key);
    if (section) return section;
    section = document.createElement("section");
    section.id = item.section_key;
    section.className = "content managed-custom-section";
    section.dataset.homeSection = item.section_key;
    const wrap = document.createElement("div"); wrap.className = "wrap";
    if (item.eyebrow) { const eyebrow = document.createElement("p"); eyebrow.className = "eyebrow"; eyebrow.textContent = item.eyebrow; wrap.append(eyebrow); }
    const title = document.createElement("h2"); title.textContent = item.title; wrap.append(title);
    if (item.description) { const desc = document.createElement("p"); desc.textContent = item.description; desc.style.color = "var(--muted)"; wrap.append(desc); }
    if (item.body) { const body = document.createElement("p"); body.textContent = item.body; body.style.color = "var(--muted)"; wrap.append(body); }
    if (item.link_url) { const link = document.createElement("a"); link.className = "btn ghost"; link.href = item.link_url; link.textContent = "Explore ↗"; wrap.append(link); }
    section.append(wrap);
    return section;
  };
  function addSeasonTwoTrailer(section) {
    if (!section || section.querySelector("#seasonTwoTrailer")) return;
    const block = document.createElement("div");
    block.id = "seasonTwoTrailer";
    block.className = "season-two-trailer";
    block.style.cssText = "width:min(100%,1200px);margin:clamp(28px,5vw,56px) auto 0;padding:clamp(16px,3vw,30px);border:1px solid rgba(207,166,91,.28);border-radius:22px;background:linear-gradient(145deg,rgba(255,255,255,.055),rgba(255,255,255,.018));box-shadow:0 24px 70px rgba(0,0,0,.28);";
    const sectionHeading = section.querySelector(".section-head");
    if (sectionHeading) sectionHeading.remove();
    const grid = document.createElement("div");
    grid.style.cssText = "display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:clamp(16px,2.5vw,28px);";
    const videos = [
      { id:"add-OiseFWg", name:"TACOMA NIGHTS", label:"Tacoma Nights · Season 2 Official Trailer", url:"https://www.youtube.com/watch?v=add-OiseFWg" },
      { id:"w_b2MVoik6A", name:"BACK DECK LIVE", label:"Back Deck Live · Season 2 Official Trailer", url:"https://youtu.be/w_b2MVoik6A" }
    ];
    videos.forEach(item => {
      const card = document.createElement("article");
      card.style.cssText = "min-width:0;padding:clamp(12px,2vw,20px);border:1px solid rgba(255,255,255,.1);border-radius:16px;background:rgba(0,0,0,.22);";
      const name = document.createElement("h4");
      name.textContent = item.name;
      name.style.cssText = "margin:0 0 14px;text-align:center;font-size:clamp(.95rem,1.7vw,1.2rem);letter-spacing:.1em;color:var(--gold,#d5b16d);";
      const frame = document.createElement("div");
      frame.style.cssText = "position:relative;width:100%;aspect-ratio:16/9;overflow:hidden;border-radius:12px;background:#050609;box-shadow:0 16px 42px rgba(0,0,0,.4);";
      const video = document.createElement("iframe");
      video.src = "https://www.youtube-nocookie.com/embed/" + item.id;
      video.title = item.label;
      video.loading = "lazy";
      video.referrerPolicy = "strict-origin-when-cross-origin";
      video.allow = "accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share";
      video.allowFullscreen = true;
      video.style.cssText = "position:absolute;inset:0;width:100%;height:100%;border:0;";
      frame.append(video);
      const link = document.createElement("a");
      link.href = item.url;
      link.target = "_blank";
      link.rel = "noopener noreferrer";
      link.textContent = "Watch on YouTube ↗";
      link.style.cssText = "display:table;margin:16px auto 0;color:var(--gold,#d5b16d);font-weight:800;letter-spacing:.08em;text-transform:uppercase;text-decoration:none;font-size:.78rem;";
      card.append(name,frame,link);
      grid.append(card);
    });
    const responsive = document.createElement("style");
    responsive.textContent = "@media(max-width:700px){#seasonTwoTrailer>div:last-child{grid-template-columns:1fr!important}}";
    block.append(grid,responsive);
    section.append(block);
  }
  async function loadSections() {
    const { data, error } = await db.from("tn_homepage_sections")
      .select("section_key,title,eyebrow,description,body,layout,image_url,link_url,sort_order,is_enabled")
      .order("sort_order", { ascending: true });
    if (error || !data || !data.length) return;
    const main = document.querySelector("main");
    if (!main) return;
    const tickerEl = document.getElementById("homeTicker");
    const sections = [];
    data.forEach(item => {
      let section = document.getElementById(item.section_key) || addCustomSection(item);
      if (!section || section === tickerEl) return;
      section.hidden = !item.is_enabled;
      section.dataset.layout = item.layout || "standard";
      section.classList.add("managed-layout-" + (item.layout || "standard"));
      if (item.image_url) {
        const safeImage = item.image_url.replace(/["\\]/g, "");
        section.style.backgroundImage = 'linear-gradient(145deg,rgba(8,9,13,.92),rgba(8,9,13,.72)),url("' + safeImage + '")';
        section.style.backgroundSize = "cover";
        section.style.backgroundPosition = "center";
      }
      section.querySelectorAll(".managed-extra-copy").forEach(node => node.remove());
      if (item.body) {
        const extra = document.createElement("p");
        extra.className = "managed-extra-copy";
        extra.textContent = item.body;
        extra.style.color = "var(--muted)";
        extra.style.lineHeight = "1.8";
        section.append(extra);
      }
      if (item.section_key === "shows") addSeasonTwoTrailer(section);
      const config = sectionMap[item.section_key];
      if (config) {
        const title = section.querySelector(config.title);
        const desc = section.querySelector(config.description);
        const eyebrow = section.querySelector(config.eyebrow);
        if (title && item.title) title.textContent = item.title;
        if (desc && item.description) desc.textContent = item.description;
        if (eyebrow && item.eyebrow) eyebrow.textContent = item.eyebrow;
        const cta = section.querySelector("a.btn,a.tag,a:not(.brand)");
        if (cta && item.link_url) cta.href = item.link_url;
      }
      sections.push({ element: section, order: Number(item.sort_order) || 0 });
    });
    sections.sort((a,b)=>a.order-b.order);
    if (sections.length) {
      main.insertBefore(sections[0].element, main.firstChild);
      let anchor = sections[0].element;
      if (tickerEl && tickerEl.parentElement === main) {
        main.insertBefore(tickerEl, anchor.nextSibling);
        anchor = tickerEl;
      }
      sections.slice(1).forEach(entry => { main.insertBefore(entry.element, anchor.nextSibling); anchor = entry.element; });
    }
  }
  loadSections();
})();