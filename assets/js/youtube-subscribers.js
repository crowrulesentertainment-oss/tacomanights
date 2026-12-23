(() => {
  'use strict';

  const GOAL = 5000;
  const FIRST_MILESTONE = 1000;
  const CELEBRATION_START_KEY = 'crowrules-tv-milestone-1000-celebration-start';
  const CELEBRATION_WINDOW_MS = 7 * 24 * 60 * 60 * 1000;
  let celebrationShownThisLoad = false;
  const DATA_URL = 'assets/data/youtube-subscribers.json';

  const byId = (id) => document.getElementById(id);
  const countEl = byId('crowrulesSubscriberCount');
  const remainingEl = byId('crowrulesSubscribersRemaining');
  const progressEl = byId('crowrulesSubscriberProgress');
  const captionEl = byId('crowrulesSubscriberProgressCaption');
  const updatedEl = byId('crowrulesSubscriberUpdated');
  const trackEl = progressEl?.closest('[role="progressbar"]');
  const milestoneEl = byId('crowrulesNextMilestone');
  const milestoneLabelEl = byId('crowrulesNextMilestoneLabel');
  const celebrationEl = byId('crowrulesMilestoneCelebration');

  if (!countEl || !remainingEl || !progressEl || !captionEl) return;

  const number = (value) => new Intl.NumberFormat('en-US').format(value);

  function celebrateFirstMilestone() {
    if (!celebrationEl || celebrationShownThisLoad || window.matchMedia('(prefers-reduced-motion: reduce)').matches) return;

    // Start a seven-day celebration window the first time this browser sees the milestone.
    let celebrationStartedAt;
    try {
      celebrationStartedAt = Number(window.localStorage.getItem(CELEBRATION_START_KEY));
      if (!Number.isFinite(celebrationStartedAt) || celebrationStartedAt <= 0) {
        celebrationStartedAt = Date.now();
        window.localStorage.setItem(CELEBRATION_START_KEY, String(celebrationStartedAt));
      }
    } catch (_) {
      celebrationStartedAt = Date.now();
    }
    if (Date.now() - celebrationStartedAt >= CELEBRATION_WINDOW_MS) return;

    celebrationShownThisLoad = true;
    celebrationEl.hidden = false;
    celebrationEl.innerHTML = '<div class="milestone-toast"><strong>1,000 REACHED!</strong><span>THANK YOU, CROW RULES TV COMMUNITY</span></div>';
    const colors = ['#e5c47c', '#e04d68', '#f7f6f3', '#a51f39', '#8ed8b0'];
    for (let i = 0; i < 110; i += 1) {
      const piece = document.createElement('i');
      piece.className = 'milestone-confetti';
      piece.style.left = ((i * 37) % 100) + '%';
      piece.style.setProperty('--confetti-color', colors[i % colors.length]);
      piece.style.setProperty('--fall-time', (2.8 + (i % 9) * 0.22) + 's');
      piece.style.setProperty('--fall-delay', ((i % 17) * 0.045) + 's');
      piece.style.setProperty('--drift', (((i * 19) % 240) - 120) + 'px');
      piece.style.setProperty('--spin', (360 + (i % 5) * 180) + 'deg');
      celebrationEl.appendChild(piece);
    }
    window.setTimeout(() => {
      celebrationEl.hidden = true;
      celebrationEl.replaceChildren();
    }, 6500);
  }

  async function refreshSubscriberCount() {
    try {
      const response = await fetch(DATA_URL + '?t=' + Date.now(), {
        cache: 'no-store'
      });
      if (!response.ok) throw new Error('Subscriber data request failed (' + response.status + ')');

      const data = await response.json();
      const channel = Array.isArray(data.channels)
        ? data.channels.find((item) => item.key === 'tv')
        : null;

      if (!channel || !Number.isFinite(Number(channel.subscribers))) {
        throw new Error('CrowRules TV subscriber data is not available yet.');
      }

      const subscribers = Math.max(0, Math.floor(Number(channel.subscribers)));
      const nextMilestone = subscribers < FIRST_MILESTONE ? FIRST_MILESTONE : GOAL;
      const remaining = Math.max(0, nextMilestone - subscribers);
      const percent = Math.min(100, (subscribers / GOAL) * 100);

      countEl.textContent = number(subscribers);
      remainingEl.textContent = remaining > 0
        ? number(remaining) + ' more to reach ' + number(nextMilestone)
        : '5,000 milestone reached — thank you!';
      if (milestoneEl) milestoneEl.textContent = number(nextMilestone);
      if (milestoneLabelEl) milestoneLabelEl.textContent = subscribers < FIRST_MILESTONE
        ? 'NEXT MILESTONE'
        : 'NEXT BIG GOAL';
      progressEl.style.width = percent.toFixed(2) + '%';
      captionEl.textContent = percent.toFixed(1) + '% of the 5,000-subscriber goal';
      if (trackEl) trackEl.setAttribute('aria-valuenow', String(Math.min(GOAL, subscribers)));

      if (subscribers >= FIRST_MILESTONE) celebrateFirstMilestone();

      const updatedAt = data.updatedAt ? new Date(data.updatedAt) : null;
      const updatedLabel = updatedAt && !Number.isNaN(updatedAt.getTime())
        ? 'Last updated ' + updatedAt.toLocaleString()
        : 'Subscriber data refreshes automatically.';
      countEl.setAttribute('aria-label', number(subscribers) + ' subscribers');
      captionEl.title = updatedLabel;
      if (updatedEl) updatedEl.textContent = updatedLabel;
      const panel = countEl.closest('.goal-live-panel');
      if (panel) panel.setAttribute('aria-label', updatedLabel);
    } catch (error) {
      countEl.textContent = 'Count unavailable';
      remainingEl.textContent = 'The latest YouTube count could not be loaded.';
      progressEl.style.width = '0%';
      captionEl.textContent = 'Goal: 5,000 subscribers';
      if (updatedEl) updatedEl.textContent = 'Live count temporarily unavailable. Please check back soon.';
      if (trackEl) trackEl.setAttribute('aria-valuenow', '0');
      console.warn('CrowRules TV subscriber counter:', error);
    }
  }

  refreshSubscriberCount();
  window.setInterval(refreshSubscriberCount, 15 * 60 * 1000);
})();
