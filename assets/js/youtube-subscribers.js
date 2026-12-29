(() => {
  'use strict';

  const MILESTONE_STEP = 1000;
  const CELEBRATION_KEY_PREFIX = 'crowrules-tv-milestone-';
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

  function celebrateMilestone(milestone) {
    if (!celebrationEl || celebrationShownThisLoad || window.matchMedia('(prefers-reduced-motion: reduce)').matches) return;

    const storageKey = CELEBRATION_KEY_PREFIX + milestone + '-celebration-start';
    let celebrationStartedAt;
    try {
      celebrationStartedAt = Number(window.localStorage.getItem(storageKey));
      if (!Number.isFinite(celebrationStartedAt) || celebrationStartedAt <= 0) {
        celebrationStartedAt = Date.now();
        window.localStorage.setItem(storageKey, String(celebrationStartedAt));
      }
    } catch (_) {
      celebrationStartedAt = Date.now();
    }
    if (Date.now() - celebrationStartedAt >= CELEBRATION_WINDOW_MS) return;

    celebrationShownThisLoad = true;
    celebrationEl.hidden = false;
    celebrationEl.innerHTML = '<div class="milestone-toast"><strong>' + number(milestone) + ' REACHED!</strong><span>THANK YOU, CROW RULES TV COMMUNITY</span></div>';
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

  let hasLoadedCount = false;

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
      const highestMilestoneReached = Math.floor(subscribers / MILESTONE_STEP) * MILESTONE_STEP;
      const nextMilestone = highestMilestoneReached + MILESTONE_STEP;
      const remaining = nextMilestone - subscribers;
      const progressWithinMilestone = ((subscribers - highestMilestoneReached) / MILESTONE_STEP) * 100;

      hasLoadedCount = true;
      countEl.textContent = number(subscribers);
      remainingEl.textContent = number(remaining) + ' more to reach ' + number(nextMilestone);
      if (milestoneEl) milestoneEl.textContent = number(nextMilestone);
      if (milestoneLabelEl) milestoneLabelEl.textContent = 'NEXT MILESTONE';
      progressEl.style.width = progressWithinMilestone.toFixed(2) + '%';
      captionEl.textContent = progressWithinMilestone.toFixed(1) + '% toward the next ' + number(MILESTONE_STEP) + ' subscribers';
      if (trackEl) {
        trackEl.setAttribute('aria-valuemax', String(MILESTONE_STEP));
        trackEl.setAttribute('aria-valuenow', String(subscribers - highestMilestoneReached));
        trackEl.setAttribute('aria-label', 'Progress toward ' + number(nextMilestone) + ' subscribers');
      }

      if (highestMilestoneReached >= MILESTONE_STEP) celebrateMilestone(highestMilestoneReached);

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
      if (!hasLoadedCount) {
        countEl.textContent = 'Count unavailable';
        remainingEl.textContent = 'Waiting for the latest YouTube count.';
        progressEl.style.width = '0%';
        captionEl.textContent = 'Milestones every 1,000 subscribers';
        if (trackEl) trackEl.setAttribute('aria-valuenow', '0');
      }
      if (updatedEl) updatedEl.textContent = hasLoadedCount
        ? 'Refresh delayed — showing the last successful YouTube update.'
        : 'Live count temporarily unavailable. Retrying automatically.';
      console.warn('CrowRules TV subscriber counter:', error);
    }
  }

  refreshSubscriberCount();
  window.setInterval(refreshSubscriberCount, 5 * 60 * 1000);
  document.addEventListener('visibilitychange', () => {
    if (!document.hidden) refreshSubscriberCount();
  });
  window.addEventListener('focus', refreshSubscriberCount);
})();
