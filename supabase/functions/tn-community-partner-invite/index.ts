import { createClient } from "npm:@supabase/supabase-js@2.57.4";

const siteOrigin = "https://crowrulesentertainment-oss.github.io";
const portalUrl = siteOrigin + "/tacomanights/community-partners/portal/";
const cors = {
  "Access-Control-Allow-Origin": siteOrigin,
  "Access-Control-Allow-Headers": "authorization, apikey, x-client-info, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
  "Content-Type": "application/json",
};

function reply(status: number, body: Record<string, unknown>) {
  return new Response(JSON.stringify(body), { status, headers: cors });
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return reply(405, { error: "Method not allowed" });

  const origin = req.headers.get("origin");
  if (origin && origin !== siteOrigin) return reply(403, { error: "Origin not allowed" });

  try {
    const authHeader = req.headers.get("authorization") || "";
    const token = authHeader.replace(/^Bearer\s+/i, "");
    if (!token || token === authHeader) return reply(401, { error: "Sign in as Tacoma Nights staff first." });

    const url = Deno.env.get("SUPABASE_URL");
    const publishableKeys = JSON.parse(Deno.env.get("SUPABASE_PUBLISHABLE_KEYS") || "{}");
    const secretKeys = JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS") || "{}");
    const publishableKey = publishableKeys.default;
    const secretKey = secretKeys.default;
    if (!url || !publishableKey || !secretKey) return reply(500, { error: "Server authentication is not configured." });

    const caller = createClient(url, publishableKey, {
      auth: { persistSession: false, autoRefreshToken: false },
      global: { headers: { Authorization: "Bearer " + token } },
    });
    const { data: userData, error: userError } = await caller.auth.getUser(token);
    if (userError || !userData.user) return reply(401, { error: "Your staff session is invalid or expired." });
    const { data: isStaff, error: staffError } = await caller.rpc("tn_is_staff");
    if (staffError || isStaff !== true) return reply(403, { error: "Active Tacoma Nights staff access is required." });

    const input = await req.json();
    const partnerId = String(input.partnerId || "");
    const email = String(input.email || "").trim().toLowerCase();
    const role = ["manager", "editor", "contributor"].includes(input.role) ? input.role : "manager";
    if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(partnerId)) {
      return reply(400, { error: "Choose an approved partner organization." });
    }
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) || email.length > 254) {
      return reply(400, { error: "Enter a valid organization contact email." });
    }

    const admin = createClient(url, secretKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: partner, error: partnerError } = await admin
      .from("tn_community_partners")
      .select("id,organization_name,status")
      .eq("id", partnerId)
      .in("status", ["approved", "featured"])
      .single();
    if (partnerError || !partner) return reply(404, { error: "Approved partner organization not found." });

    const { data: usersPage, error: listError } = await admin.auth.admin.listUsers({ page: 1, perPage: 1000 });
    if (listError) throw listError;
    let target = usersPage.users.find((u) => (u.email || "").toLowerCase() === email);
    let inviteSent = false;

    if (!target) {
      const { data: invited, error: inviteError } = await admin.auth.admin.inviteUserByEmail(email, {
        redirectTo: portalUrl,
        data: { community_partner_id: partnerId, community_partner_name: partner.organization_name },
      });
      if (inviteError) throw inviteError;
      target = invited.user;
      inviteSent = true;
    }

    if (!target?.id) throw new Error("Supabase Auth did not return the invited user.");
    const { error: membershipError } = await admin
      .from("tn_community_partner_members")
      .upsert({
        partner_id: partnerId,
        user_id: target.id,
        member_role: role,
        invited_by: userData.user.id,
      }, { onConflict: "partner_id,user_id" });
    if (membershipError) throw membershipError;

    const { error: notificationError } = await admin
      .from("tn_community_partner_notifications")
      .insert({
        partner_id: partnerId,
        user_id: target.id,
        notification_type: inviteSent ? "invitation" : "access_granted",
        title: inviteSent ? "Your Tacoma Nights partner invitation" : "Partner portal access granted",
        message: inviteSent
          ? "You have been invited to manage the " + partner.organization_name + " Community Partners profile. Accept the invitation to sign in."
          : "Your account has been granted access to the " + partner.organization_name + " Community Partners portal.",
        action_url: "/community-partners/portal/",
      });
    if (notificationError) console.error("Notification insert failed:", notificationError.message);

    return reply(200, {
      ok: true,
      email,
      organization: partner.organization_name,
      role,
      inviteSent,
      accountAlreadyExisted: !inviteSent,
      message: inviteSent
        ? "Invitation email sent and portal access prepared."
        : "This email already has a Supabase account. Portal access was linked; notify the contact to sign in.",
    });
  } catch (error) {
    console.error("partner invitation failed:", error);
    return reply(400, { error: error instanceof Error ? error.message : "Unable to send partner invitation." });
  }
});
