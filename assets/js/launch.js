(() => {
  "use strict";
  const launchAt = Date.parse("2027-01-01T08:00:00Z"); // 12:00 a.m. PST, America/Los_Angeles
  const zone = "America/Los_Angeles";
  const $ = (id) => document.getElementById(id);
  const launch = $("launch");
  const reveal = $("new-era");
  const status = $("launch-status");
  // Do not combine dateStyle/timeStyle with timeZoneName; browsers reject that.
  const formatter = new Intl.DateTimeFormat("en-US", {
    timeZone: zone,
    year: "numeric",
    month: "long",
    day: "numeric",
    hour: "numeric",
    minute: "2-digit",
    timeZoneName: "short"
  });
  const pad = (n) => String(n).padStart(2, "0");

  function showNewEra() {
    if (launch) launch.hidden = true;
    if (reveal) reveal.hidden = false;
    document.title = "Welcome to the New Tacoma Nights";
    document.body.classList.add("era-launched");
  }

  function tick() {
    const remaining = launchAt - Date.now();
    if (remaining <= 0) {
      showNewEra();
      return;
    }
    const total = Math.floor(remaining / 1000);
    const values = {
      days: Math.floor(total / 86400),
      hours: Math.floor((total % 86400) / 3600),
      minutes: Math.floor((total % 3600) / 60),
      seconds: total % 60
    };
    Object.entries(values).forEach(([id, value]) => {
      const node = $(id);
      if (node) node.textContent = id === "days" ? String(value) : pad(value);
    });
    if (status) status.textContent = "Launch time: " + formatter.format(new Date(launchAt));
  }

  tick();
  window.setInterval(tick, 1000);
})();