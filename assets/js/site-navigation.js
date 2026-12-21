(()=> {
  if (window.__TN_GLOBAL_NAV_LOADER__) return;
  window.__TN_GLOBAL_NAV_LOADER__ = true;
  const current = document.currentScript;
  const source = new URL('global-nav.js?v=20261220-live-visitors-1', current.src).href;
  if (document.querySelector('script[data-tn-global-nav]')) return;
  const script = document.createElement('script');
  script.src = source;
  script.defer = true;
  script.dataset.tnGlobalNav = 'true';
  script.onerror = () => console.error('Tacoma Nights global navigation failed to load:', source);
  document.head.appendChild(script);
})();