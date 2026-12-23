(() => {
  'use strict';

  const GOAL = 5000;
  const DATA_URL = 'assets/data/youtube-subscribers.json';

  const byId = (id) => document.getElementById(id);
  const countEl = byId('crowrulesSubscriberCount');
  const remainingEl = byId('crowrulesSubscribersRemaining');
  const progressEl = byId('crowrulesSubscriberProgress');
  const captionEl = byId('crowrulesSubscriberProgressCaption');
  const updatedEl = byId('crowrulesSubscriberUpdated');
  const trackEl = progressEl?.closest('[role="progressbar"]');

  if (!countEl || !remainingEl || !progressEl || !captionEl) return;

  const number = (value) => new Intl.NumberFormat('en-US').format(value);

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
      const remaining = Math.max(0, GOAL - subscribers);
      const percent = Math.min(100, (subscribers / GOAL) * 100);

      countEl.textContent = number(subscribers);
      remainingEl.textContent = remaining > 0
        ? number(remaining) + ' more to reach 5,000'
        : '5,000 milestone reached — thank you!';
      progressEl.style.width = percent.toFixed(2) + '%';
      captionEl.textContent = percent.toFixed(1) + '% of the 5,000-subscriber goal';
      if (trackEl) trackEl.setAttribute('aria-valuenow', String(Math.min(GOAL, subscribers)));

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
