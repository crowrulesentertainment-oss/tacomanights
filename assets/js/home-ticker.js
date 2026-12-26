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
      const season = String(item.section_key || "seasonal").replace(/-greeting$/, "");
      const themes = {
        "new-year": { label:"NEW YEAR IN THE 253", icon:"✦", effect:"fireworks", tint:"#173b55", scene:"night" },
        "valentines": { label:"LOVE IN THE 253", icon:"♥", effect:"petals", tint:"#6f263e", scene:"sunset" },
        "spring": { label:"SPRING IN THE SOUTH SOUND", icon:"✿", effect:"blossoms", tint:"#365b46", scene:"morning" },
        "memorial-day": { label:"REMEMBERING IN TACOMA", icon:"✧", effect:"embers", tint:"#26384b", scene:"dawn" },
        "summer": { label:"SUMMER ON THE SOUND", icon:"☀", effect:"sunlight", tint:"#84602c", scene:"golden" },
        "independence-day": { label:"INDEPENDENCE DAY · TACOMA", icon:"✦", effect:"fireworks", tint:"#253c66", scene:"night" },
        "back-to-school": { label:"BACK TO SCHOOL · 253", icon:"✎", effect:"confetti", tint:"#34506b", scene:"morning" },
        "halloween": { label:"HALLOWEEN IN THE 253", icon:"☾", effect:"embers", tint:"#56331f", scene:"twilight" },
        "thanksgiving": { label:"THANKSGIVING IN TACOMA", icon:"🍂", effect:"leaves", tint:"#704329", scene:"autumn" },
        "mlk-day": { label:"SERVICE & COMMUNITY", icon:"✦", effect:"glow", tint:"#293f55", scene:"dawn" },
        "black-history-month": { label:"BLACK HISTORY · THE 253", icon:"✦", effect:"glow", tint:"#563d27", scene:"golden" },
        "womens-history-month": { label:"WOMEN SHAPING OUR COMMUNITY", icon:"✿", effect:"petals", tint:"#70405c", scene:"spring" },
        "253-day": { label:"253 DAY · TACOMA", icon:"253", effect:"confetti", tint:"#8a4c2e", scene:"golden" },
        "earth-day": { label:"EARTH DAY · SOUTH SOUND", icon:"✿", effect:"blossoms", tint:"#315a43", scene:"spring" },
        "mothers-day": { label:"WITH LOVE & GRATITUDE", icon:"♥", effect:"petals", tint:"#74465b", scene:"sunset" },
        "aapi-heritage-month": { label:"AAPI HERITAGE · MANY STORIES", icon:"✦", effect:"petals", tint:"#66503a", scene:"golden" },
        "pride-month": { label:"BELONGING IN THE 253", icon:"✦", effect:"confetti", tint:"#68405e", scene:"golden" },
        "juneteenth": { label:"FREEDOM · REFLECTION · PROGRESS", icon:"✦", effect:"embers", tint:"#633d28", scene:"golden" },
        "fathers-day": { label:"CELEBRATING CARE & GUIDANCE", icon:"✦", effect:"glow", tint:"#35536c", scene:"summer" },
        "labor-day": { label:"THE PEOPLE WHO KEEP TACOMA MOVING", icon:"✦", effect:"glow", tint:"#78532d", scene:"golden" },
        "hispanic-heritage-month": { label:"HISPANIC HERITAGE · SOUTH SOUND", icon:"✿", effect:"confetti", tint:"#8a4c2e", scene:"golden" },
        "indigenous-peoples-day": { label:"HONORING INDIGENOUS PEOPLES", icon:"✦", effect:"leaves", tint:"#3d5947", scene:"autumn" },
        "small-business-saturday": { label:"SHOP LOCAL · SUPPORT THE 253", icon:"✦", effect:"confetti", tint:"#73502c", scene:"golden" },
        "world-kindness-day": { label:"KINDNESS STARTS CLOSE TO HOME", icon:"♥", effect:"petals", tint:"#6a4852", scene:"golden" },
        "veterans-day": { label:"WITH RESPECT & GRATITUDE", icon:"✦", effect:"glow", tint:"#34465c", scene:"dawn" },
        "international-volunteer-day": { label:"CELEBRATING COMMUNITY SERVICE", icon:"✦", effect:"glow", tint:"#31594b", scene:"winter" },
        "christmas": { label:"CHRISTMAS IN THE 253", icon:"❄", effect:"snow", tint:"#203d51", scene:"winter" }
      };
      const theme = themes[season] || { label:"TACOMA · THROUGH EVERY SEASON", icon:"✦", effect:"glow", tint:"#263747", scene:"golden" };
      const section = document.createElement("section");
      section.id = item.section_key;
      section.className = "content managed-custom-section managed-holiday-section season-" + season;
      section.dataset.homeSection = item.section_key;
      section.dataset.season = season;
      section.dataset.effect = theme.effect;
      section.style.setProperty("--season-tint", theme.tint);
      section.style.setProperty("--season-scene", theme.scene);
      const style = document.createElement("style");
      style.textContent = `
        .managed-holiday-section[hidden],.managed-custom-section[hidden]{display:none!important;visibility:hidden!important;pointer-events:none!important}.managed-holiday-section{position:relative;isolation:isolate;overflow:hidden;min-height:clamp(430px,48vw,610px);display:flex;align-items:center;padding:clamp(58px,8vw,100px) 0;background:#09121b;border-block:1px solid #d3b27665}
        .managed-holiday-section:before{content:"";position:absolute;inset:0;z-index:-3;background-image:linear-gradient(90deg,rgba(4,8,14,.93) 0%,rgba(5,11,18,.76) 42%,rgba(5,10,17,.27) 100%),linear-gradient(0deg,rgba(4,8,14,.72),transparent 55%),url("https://thumb.wikimedia.org/wikipedia/commons/thumb/e/ec/Mount_Rainier_at_the_Tacoma_Narrows_Bridge_%2818402622459%29.jpg/1280px-Mount_Rainier_at_the_Tacoma_Narrows_Bridge_%2818402622459%29.jpg");background-size:cover;background-position:center 48%;transform:scale(1.025);animation:seasonal-scenic-drift 28s ease-in-out infinite alternate;filter:saturate(.92) contrast(1.08)}
        .managed-holiday-section:after{content:"";position:absolute;inset:0;z-index:-2;pointer-events:none;background:radial-gradient(ellipse at 78% 36%,color-mix(in srgb,var(--season-tint) 55%,transparent),transparent 52%),linear-gradient(110deg,transparent 40%,rgba(255,255,255,.07) 72%,transparent 100%);mix-blend-mode:screen}
        .managed-holiday-inner{width:min(1120px,calc(100% - 48px));margin:auto;position:relative;z-index:2;padding:clamp(25px,4vw,48px) 0}
        .managed-holiday-section .season-kicker{display:inline-flex;align-items:center;gap:10px;padding:8px 13px;border:1px solid rgba(255,255,255,.32);border-radius:99px;background:rgba(5,10,17,.48);backdrop-filter:blur(12px);color:#fff;font-size:.65rem;font-weight:900;letter-spacing:.19em;text-transform:uppercase;box-shadow:0 8px 30px #0004}
        .managed-holiday-section .season-kicker span{color:var(--gold);font-size:1rem}
        .managed-holiday-section h2{max-width:900px;margin:20px 0 17px;font:900 clamp(3.3rem,8vw,7.2rem)/.82 'Barlow Condensed',sans-serif;letter-spacing:-.025em;text-transform:uppercase;color:#fff;text-shadow:0 8px 42px #000b}
        .managed-holiday-section .holiday-description{max-width:780px;color:#fff;font-size:clamp(1.05rem,2vw,1.45rem);line-height:1.55;text-shadow:0 2px 18px #000b}
        .managed-holiday-section .holiday-body{max-width:790px;color:#e3e8ed;line-height:1.8;white-space:pre-line;text-shadow:0 2px 14px #000a}
        .managed-holiday-section .season-signature{position:absolute;right:clamp(20px,7vw,100px);top:50%;transform:translateY(-50%);width:clamp(100px,15vw,190px);aspect-ratio:1;display:grid;place-items:center;border:1px solid rgba(255,255,255,.38);border-radius:50%;background:radial-gradient(circle,rgba(255,255,255,.17),var(--season-tint),transparent 72%);color:#fff;font-size:clamp(2.8rem,6vw,5.5rem);text-shadow:0 0 35px #fff8;box-shadow:0 0 80px color-mix(in srgb,var(--season-tint) 65%,transparent),inset 0 0 40px #fff2;animation:season-signature-pulse 5s ease-in-out infinite}
        .season-particles{position:absolute;inset:0;z-index:1;overflow:hidden;pointer-events:none}
        .season-particle{position:absolute;left:var(--x);top:-12%;font-size:var(--size);opacity:0;color:#fff;text-shadow:0 2px 15px #fff8;animation:season-fall var(--duration) linear var(--delay) infinite}
        .season-particle:nth-child(3n){left:calc(var(--x) + 4%)}.season-particle:nth-child(4n){filter:blur(1px)}
        .season-fireworks{position:absolute;inset:0;z-index:0;pointer-events:none;background:radial-gradient(circle at 78% 26%,rgba(255,214,125,.72) 0 1px,transparent 3px),radial-gradient(circle at 85% 32%,rgba(255,255,255,.75) 0 1px,transparent 3px),radial-gradient(circle at 68% 20%,rgba(230,76,103,.7) 0 1px,transparent 3px);animation:season-firework-glow 3.8s ease-in-out infinite}
        .season-light-leak{position:absolute;inset:-20%;z-index:0;pointer-events:none;background:linear-gradient(112deg,transparent 36%,rgba(255,255,255,.09) 48%,transparent 58%);transform:translateX(-45%);animation:season-light-sweep 12s ease-in-out infinite}
        .season-snow .season-particle{color:#fff}.season-blossoms .season-particle{color:#ffd7e5}.season-leaves .season-particle{color:#d69a4d}.season-petals .season-particle{color:#ffb6ca}.season-confetti .season-particle{color:#f4d27b}
        .season-memorial-day .season-signature{font-size:clamp(2.2rem,4vw,4rem);color:#f1d9c0}
        @keyframes seasonal-scenic-drift{from{transform:scale(1.025) translateX(-.4%)}to{transform:scale(1.11) translateX(.4%)}}
        @keyframes season-signature-pulse{0%,100%{transform:translateY(-50%) scale(.97);filter:brightness(.92)}50%{transform:translateY(-50%) scale(1.04);filter:brightness(1.18)}}
        @keyframes season-fall{0%{transform:translate3d(0,-8vh,0) rotate(0);opacity:0}10%{opacity:.8}85%{opacity:.65}100%{transform:translate3d(var(--drift),115vh,0) rotate(620deg);opacity:0}}
        @keyframes season-firework-glow{0%,100%{opacity:.2;filter:blur(1px)}50%{opacity:1;filter:blur(5px)}}
        @keyframes season-light-sweep{0%,100%{transform:translateX(-60%);opacity:0}35%,65%{opacity:.55}50%{transform:translateX(60%);opacity:.2}}
        @media(max-width:760px){.managed-holiday-section{min-height:490px}.managed-holiday-inner{width:calc(100% - 34px)}.managed-holiday-section .season-signature{right:22px;top:35%;width:82px;opacity:.6}.managed-holiday-section h2{max-width:95%;font-size:clamp(3.1rem,15vw,5.4rem)}.managed-holiday-section .holiday-description,.managed-holiday-section .holiday-body{max-width:94%}}
        @media(prefers-reduced-motion:reduce){.managed-holiday-section:before,.managed-holiday-section .season-signature,.season-particle,.season-fireworks,.season-light-leak{animation:none!important}.managed-holiday-section:before{transform:none}}
      `;
      const wrap = document.createElement("div"); wrap.className = "managed-holiday-inner";
      const kicker = document.createElement("p"); kicker.className = "season-kicker"; kicker.innerHTML = "<span aria-hidden='true'>" + theme.icon + "</span>"; kicker.append(document.createTextNode(theme.label)); wrap.append(kicker);
      if (item.eyebrow) { const eyebrow = document.createElement("p"); eyebrow.className = "eyebrow"; eyebrow.textContent = item.eyebrow; eyebrow.style.marginTop = "18px"; wrap.append(eyebrow); }
      const title = document.createElement("h2"); title.textContent = item.title; wrap.append(title);
      if (item.description) { const desc = document.createElement("p"); desc.className = "holiday-description"; desc.textContent = item.description; wrap.append(desc); }
      if (item.body) { const body = document.createElement("p"); body.className = "holiday-body"; body.textContent = item.body; wrap.append(body); }
      const signature = document.createElement("div"); signature.className = "season-signature"; signature.setAttribute("aria-hidden","true"); signature.textContent = theme.icon; wrap.append(signature);
      const particles = document.createElement("div"); particles.className = "season-particles season-" + theme.effect; particles.setAttribute("aria-hidden","true");
      const particleSets = {
        snow:["❄","✧","❅"], petals:["♥","✿","❀"], blossoms:["✿","❀","✧"], leaves:["🍂","🍁","✦"], confetti:["✦","✧","●"], embers:["✦","•","✧"], fireworks:["✦","✧","•"], sunlight:["✧","☀","✦"], glow:["✧","✦","•"]
      };
      const symbols = particleSets[theme.effect] || particleSets.glow;
      if (!(window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches)) {
        for (let i=0;i<24;i++) {
          const particle = document.createElement("span"); particle.className = "season-particle"; particle.textContent = symbols[i % symbols.length];
          particle.style.setProperty("--x", (3 + (i * 37) % 94) + "%");
          particle.style.setProperty("--size", (10 + (i % 5) * 5) + "px");
          particle.style.setProperty("--duration", (10 + (i % 9) * 1.8) + "s");
          particle.style.setProperty("--delay", (-1 * (i % 16) * 1.2) + "s");
          particle.style.setProperty("--drift", ((i % 2 ? 1 : -1) * (15 + (i % 6) * 12)) + "px");
          particles.append(particle);
        }
      }
      const fireworks = document.createElement("div"); fireworks.className = "season-fireworks";
      const light = document.createElement("div"); light.className = "season-light-leak";
      section.append(style,fireworks,light,particles,wrap);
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
      if (item.body && item.layout !== "holiday") {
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