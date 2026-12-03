import { createClient } from "npm:@supabase/supabase-js@2.57.4";
const origin = "https://crowrulesentertainment-oss.github.io";
const headers = {
  "Access-Control-Allow-Origin": origin,
  "Access-Control-Allow-Headers": "authorization, apikey, x-client-info, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
  "Content-Type": "application/json",
};
const respond = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), { status, headers });

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers });
  if (req.method !== "POST") return respond(405, { error: "Method not allowed" });
  if (req.headers.get("origin") && req.headers.get("origin") !== origin) return respond(403, { error: "Origin not allowed" });
  try {
    const url = Deno.env.get("SUPABASE_URL");
    const secrets = JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS") || "{}");
    if (!url || !secrets.default) return respond(500, { error: "Media service is not configured." });
    const { path } = await req.json();
    if (typeof path !== "string" || path.length > 500 || path.includes("..") || !/^[0-9a-f-]{36}\/[a-z0-9-]+\.(jpg|png|webp)$/i.test(path)) {
      return respond(400, { error: "Invalid media path." });
    }
    const admin = createClient(url, secrets.default, { auth: { persistSession: false, autoRefreshToken: false } });
    let approved = false;
    for (const column of ["logo_path", "cover_path"]) {
      const { data } = await admin.from("tn_community_partners")
        .select("id").eq(column, path).eq("is_published", true).in("status", ["approved", "featured"]).maybeSingle();
      if (data) { approved = true; break; }
    }
    if (!approved) {
      const { data: story } = await admin.from("tn_community_partner_stories")
        .select("partner_id").contains("media_urls", [path]).eq("status", "published").maybeSingle();
      if (story?.partner_id) {
        const { data: partner } = await admin.from("tn_community_partners")
          .select("id").eq("id", story.partner_id).eq("is_published", true).in("status", ["approved", "featured"]).maybeSingle();
        approved = !!partner;
      }
    }
    if (!approved) return respond(404, { error: "This media is not public." });
    const { data, error } = await admin.storage.from("tn-community-partners").createSignedUrl(path, 3600);
    if (error || !data?.signedUrl) return respond(404, { error: "Media is unavailable." });
    return respond(200, { url: data.signedUrl, expiresIn: 3600 });
  } catch (error) {
    return respond(400, { error: error instanceof Error ? error.message : "Unable to retrieve media." });
  }
});
