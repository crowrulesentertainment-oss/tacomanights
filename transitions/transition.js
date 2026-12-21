(() => {
  "use strict";
  const $ = (id) => document.getElementById(id);
  const params = new URLSearchParams(location.search);
  const stage = $("stage"), startScreen = $("startScreen"), startButton = $("start");
  const titleEl = $("nextTitle"), taglineEl = $("tagline"), pretitleEl = $("pretitle");
  const progress = $("progress"), counter = $("counter"), soundToggle = $("soundToggle");
  const soundLabel = $("soundLabel"), skipButton = $("skip"), flash = $("flash");
  const clamp = (n, min, max) => Math.min(max, Math.max(min, n));
  const duration = clamp(Number(params.get("duration")) || 4, 3, 12);
  const title = params.get("next") || params.get("title") || "THE NEXT STORY";
  const tagline = params.get("tagline") || "Different voices. One city. Stories worth sharing.";
  const kicker = params.get("kicker") || "THE NIGHT CONTINUES";
  const autoStart = params.get("autoplay") === "1";
  const autoSound = params.get("sound") !== "0";
  const redirect = params.get("redirect");
  let audioContext = null, master = null, soundOn = false, started = false, finished = false;
  let startedAt = 0, raf = 0, sceneTimer = 0, finalSceneTimer = 0;

  function safeText(el, value) { el.textContent = value; }
  function formatTitle(value) {
    const words = value.trim().split(/\s+/);
    if (words.length <= 2) return value.toUpperCase();
    const split = Math.ceil(words.length / 2);
    return words.slice(0, split).join(" ") + "\n" + words.slice(split).join(" ");
  }
  const formatted = formatTitle(title);
  const parts = formatted.split("\n");
  titleEl.replaceChildren();
  parts.forEach((part, i) => {
    if (i) titleEl.appendChild(document.createElement("br"));
    const line = document.createElement(i === parts.length - 1 ? "em" : "span");
    line.textContent = part;
    titleEl.appendChild(line);
  });
  safeText(taglineEl, tagline);
  safeText(pretitleEl, kicker);
  document.documentElement.style.setProperty("--duration", duration + "s");

  function tone(freq, start, length, type = "sine", gain = .08, endFreq = null) {
    if (!audioContext || !master) return;
    const osc = audioContext.createOscillator(), amp = audioContext.createGain();
    osc.type = type; osc.frequency.setValueAtTime(freq, start);
    if (endFreq) osc.frequency.exponentialRampToValueAtTime(Math.max(20, endFreq), start + length);
    amp.gain.setValueAtTime(.0001, start);
    amp.gain.exponentialRampToValueAtTime(gain, start + Math.min(.16, length / 3));
    amp.gain.exponentialRampToValueAtTime(.0001, start + length);
    osc.connect(amp); amp.connect(master); osc.start(start); osc.stop(start + length + .03);
  }
  function noiseBed() {
    if (!audioContext || !master) return;
    const seconds = 2, buffer = audioContext.createBuffer(1, audioContext.sampleRate * seconds, audioContext.sampleRate);
    const data = buffer.getChannelData(0);
    for (let i = 0; i < data.length; i++) data[i] = (Math.random() * 2 - 1) * .22;
    const source = audioContext.createBufferSource(), filter = audioContext.createBiquadFilter(), amp = audioContext.createGain();
    source.buffer = buffer; source.loop = true; filter.type = "lowpass"; filter.frequency.value = 380;
    amp.gain.value = .10; source.connect(filter); filter.connect(amp); amp.connect(master); source.start();
    return source;
  }
  let ambience = null;
  async function enableSound() {
    try {
      const AudioCtx = window.AudioContext || window.webkitAudioContext;
      if (!AudioCtx) throw new Error("Web Audio unavailable");
      if (!audioContext) {
        audioContext = new AudioCtx(); master = audioContext.createGain();
        master.gain.value = .7; master.connect(audioContext.destination);
      }
      await audioContext.resume();
      master.gain.setTargetAtTime(.7, audioContext.currentTime, .08);
      soundOn = true; soundToggle.setAttribute("aria-pressed", "true"); safeText(soundLabel, "SOUND ON");
      if (!ambience) ambience = noiseBed();
      const now = audioContext.currentTime;
      tone(58, now, 2.6, "sine", .19, 34);
      tone(220, now + .45, 1.6, "triangle", .035, 110);
      tone(880, now + 2.1, .65, "sine", .025, 440);
      return true;
    } catch (error) {
      soundOn = false; soundToggle.setAttribute("aria-pressed", "false"); safeText(soundLabel, "SOUND UNAVAILABLE");
      return false;
    }
  }
  function disableSound() {
    soundOn = false; soundToggle.setAttribute("aria-pressed", "false"); safeText(soundLabel, "SOUND OFF");
    if (master && audioContext) master.gain.setTargetAtTime(.0001, audioContext.currentTime, .12);
    if (ambience) { try { ambience.stop(); } catch (_) {} ambience = null; }
  }
  function cue(time) {
    if (!soundOn || !audioContext) return;
    const now = audioContext.currentTime;
    if (time < 1) tone(48, now, 2.2, "sine", .16, 30);
    if (time > 2.2 && time < 2.8) { tone(110, now, 1.1, "triangle", .07, 55); tone(660, now + .08, .8, "sine", .025, 330); }
    if (time > 5.2 && time < 5.8) { tone(72, now, 1.7, "sawtooth", .035, 38); tone(990, now + .1, .55, "sine", .04, 500); }
    if (time > duration - 2 && time < duration - 1.5) tone(440, now, 1.2, "sine", .025, 220);
  }
  function setScene(name) {
    stage.dataset.scene = name;
    flash.classList.remove("hit"); void flash.offsetWidth; flash.classList.add("hit");
  }
  function finish() {
    if (finished) return;
    finished = true; cancelAnimationFrame(raf); clearTimeout(sceneTimer); clearTimeout(finalSceneTimer);
    stage.classList.add("finished");
    if (master && audioContext) master.gain.setTargetAtTime(.0001, audioContext.currentTime, .18);
    setTimeout(() => {
      try { window.parent.postMessage({ type: "tacoma-transition-complete", title, duration }, location.origin); } catch (_) {}
      if (redirect) {
        try {
          const target = new URL(redirect, location.href);
          if (target.origin === location.origin) location.href = target.href;
        } catch (_) {}
      }
    }, 850);
  }
  function tick(now) {
    if (finished) return;
    const elapsed = (now - startedAt) / 1000;
    const ratio = clamp(elapsed / duration, 0, 1);
    progress.style.width = (ratio * 100) + "%";
    safeText(counter, String(Math.min(duration, Math.floor(elapsed) + 1)).padStart(2, "0") + " / " + String(duration).padStart(2, "0"));
    if (ratio >= 1) { finish(); return; }
    raf = requestAnimationFrame(tick);
  }
  async function begin() {
    if (started) return;
    started = true;
    if (autoSound) await enableSound();
    startScreen.classList.add("hidden"); stage.classList.add("playing");
    startedAt = performance.now();
    cue(0);
    window.setTimeout(() => cue(1.15), Math.min(1150, duration * 230));
    window.setTimeout(() => cue(2.45), Math.min(2450, duration * 490));
    window.setTimeout(() => cue(duration - .65), Math.max(650, (duration - .65) * 1000));
    // Three distinct Tacoma shots, crossfaded in sequence across the transition.
    sceneTimer = window.setTimeout(() => setScene("water"), duration * 0.28 * 1000);
    finalSceneTimer = window.setTimeout(() => setScene("rain"), duration * 0.64 * 1000);
    raf = requestAnimationFrame(tick);
    try { window.parent.postMessage({ type: "tacoma-transition-started", title, duration }, location.origin); } catch (_) {}
  }
  startButton.addEventListener("click", begin);
  skipButton.addEventListener("click", finish);
  soundToggle.addEventListener("click", async () => soundOn ? disableSound() : enableSound());
  window.addEventListener("keydown", (event) => {
    if (event.key === "Escape" || event.key.toLowerCase() === "s") finish();
    if ((event.key === "Enter" || event.key === " ") && !started) { event.preventDefault(); begin(); }
  });
  if (autoStart) {
    startScreen.classList.add("hidden");
    // Autoplay may be blocked by browser policy; visual transition still starts.
    begin();
  }
  window.addEventListener("pagehide", () => { cancelAnimationFrame(raf); clearTimeout(sceneTimer); clearTimeout(finalSceneTimer); if (audioContext) audioContext.close(); });
})();