import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  const authHeader = req.headers.get("Authorization") || "";
  const token = authHeader.replace(/^Bearer\s+/i, "");
  if (!token || token === authHeader) return json({ error: "Sign-in required." }, 401);

  const callerClient = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: `Bearer ${token}` } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const admin = createClient(supabaseUrl, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const { data: callerData, error: callerError } = await callerClient.auth.getUser(token);
  if (callerError || !callerData.user) return json({ error: "Your session could not be verified." }, 401);
  const caller = callerData.user;

  const { data: membership, error: membershipError } = await callerClient
    .from("tn_memberships")
    .select("role,status")
    .eq("user_id", caller.id)
    .maybeSingle();
  if (membershipError) return json({ error: "Could not verify staff permissions." }, 403);
  if (!membership || membership.status !== "active" ||
      !["administrator", "producer", "editor", "moderator"].includes(membership.role)) {
    return json({ error: "Only authorized Tacoma Nights staff can invite partner contacts." }, 403);
  }

  let body: Record<string, unknown>;
  try { body = await req.json(); } catch { return json({ error: "Invalid JSON body." }, 400); }
  const organizationId = String(body.organization_id || "");
  const email = String(body.email || "").trim().toLowerCase();
  const role = String(body.member_role || "primary_contact");
  if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(organizationId)) {
    return json({ error: "A valid organization is required." }, 400);
  }
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) || email.length > 254) {
    return json({ error: "Enter a valid email address." }, 400);
  }
  if (!["primary_contact", "administrator", "member"].includes(role)) {
    return json({ error: "Invalid partner role." }, 400);
  }

  const { data: organization, error: organizationError } = await admin
    .from("tn_partner_organizations")
    .select("id,name,status")
    .eq("id", organizationId)
    .maybeSingle();
  if (organizationError || !organization) return json({ error: "Organization not found." }, 404);
  if (organization.status !== "approved") return json({ error: "Only approved organizations can invite portal contacts." }, 409);

  let targetUser: { id: string; email?: string } | null = null;
  let alreadyRegistered = false;
  const { data: users, error: usersError } = await admin.auth.admin.listUsers({ page: 1, perPage: 1000 });
  if (usersError) return json({ error: "Unable to check the account directory." }, 500);
  const existing = users.users.find((u) => (u.email || "").toLowerCase() === email);
  if (existing) {
    targetUser = { id: existing.id, email: existing.email };
    alreadyRegistered = true;
  } else {
    const portalUrl = "https://crowrulesentertainment-oss.github.io/tacomanights/community-partners/portal/?invite=1";
    const { data: inviteData, error: inviteError } = await admin.auth.admin.inviteUserByEmail(email, {
      redirectTo: portalUrl,
      data: { community_partner_invite: true, organization_id: organizationId },
    });
    if (inviteError || !inviteData.user) {
      return json({ error: inviteError?.message || "Invitation email could not be sent." }, 400);
    }
    targetUser = { id: inviteData.user.id, email: inviteData.user.email };
  }

  const { error: memberError } = await admin.from("tn_partner_members").upsert({
    organization_id: organizationId,
    user_id: targetUser.id,
    contact_email: email,
    member_role: role,
    status: "active",
    invited_by: caller.id,
    updated_at: new Date().toISOString(),
  }, { onConflict: "organization_id,user_id" });
  if (memberError) return json({ error: "Account was invited but partner access could not be assigned: " + memberError.message }, 500);

  await admin.from("tn_partner_activity").insert({
    organization_id: organizationId,
    actor_id: caller.id,
    activity_type: "member_invited",
    summary: "A partner portal contact was invited.",
    details: { email, member_role: role, existing_account: alreadyRegistered },
    visible_to_partner: false,
  });

  return json({
    ok: true,
    organization: organization.name,
    email,
    member_role: role,
    existing_account: alreadyRegistered,
    message: alreadyRegistered
      ? "Existing account linked. Ask the contact to sign in to the Partner Portal."
      : "Invitation email sent. The contact can accept it and set a password.",
  });
});
