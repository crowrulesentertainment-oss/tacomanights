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
    track.replaceChildren();
    if (error) {
      console.error("Tacoma Nights ticker could not load:", error.message);
      if (ticker) ticker.hidden = true;
      return;
    }
    if (!data || !data.length) {
      if (ticker) ticker.hidden = true;
      return;
    }
    data.forEach(item => track.append(createTickerNode(item)));
    // Repeat the same aligned items to create a seamless continuous marquee.
    Array.from(track.children).forEach(node => {
      const clone = node.cloneNode(true);
      clone.setAttribute("aria-hidden", "true");
      track.append(clone);
    });
    if (ticker) {
      ticker.dataset.managed = "true";
      ticker.hidden = false;
    }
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