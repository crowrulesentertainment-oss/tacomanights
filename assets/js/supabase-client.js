/* Tacoma Nights — single Supabase client.
 * Public browser key only. Never place service-role credentials in this file.
 */
(() => {
  "use strict";
  const CONFIG = Object.freeze({
    url: "https://tmcdmxolvsawgfnqirmy.supabase.co",
    publishableKey: "sb_publishable_kiLbysK9lxAvHvf1hFKI0g_1mF5R2CE"
  });
  if (!window.supabase) {
    console.error("Tacoma Nights: Supabase JS v2 did not load.");
    return;
  }
  const existing = window.TACOMA_SUPABASE;
  if (existing) return;
  const originalCreateClient = window.supabase.createClient.bind(window.supabase);
  const client = originalCreateClient(CONFIG.url, CONFIG.publishableKey, {
    auth: {
      persistSession: true,
      autoRefreshToken: true,
      detectSessionInUrl: true,
      flowType: "implicit"
    },
    global: { headers: { "x-application-name": "tacoma-nights" } }
  });
  // Legacy page modules are redirected to this one project/client so sessions do not split.
  window.supabase.createClient = (requestedUrl, requestedKey, options) => {
    try {
      const host = new URL(requestedUrl).hostname;
      if (host.endsWith(".supabase.co")) return client;
    } catch (_) { /* preserve normal SDK error behavior for invalid URLs */ }
    return originalCreateClient(requestedUrl, requestedKey, options);
  };
  window.TACOMA_SUPABASE_CONFIG = CONFIG;
  window.TACOMA_SUPABASE = client;
  window.TACOMA_AUTH = Object.freeze({
    getUser: async () => {
      const { data, error } = await client.auth.getUser();
      if (error) throw error;
      return data.user || null;
    },
    requireUser: async () => {
      const user = await window.TACOMA_AUTH.getUser();
      if (!user) {
        const next = encodeURIComponent(location.pathname + location.search);
        location.href = "/tacomanights/membership.html?next=" + next;
        return null;
      }
      return user;
    }
  });
})();
