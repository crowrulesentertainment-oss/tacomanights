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
  const client = window.supabase.createClient(CONFIG.url, CONFIG.publishableKey, {
    auth: {
      persistSession: true,
      autoRefreshToken: true,
      detectSessionInUrl: true,
      flowType: "pkce"
    },
    global: { headers: { "x-application-name": "tacoma-nights" } }
  });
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
