/* Tacoma Nights shared data access layer.
 * Uses the single browser client configured by supabase-client.js.
 * All authorization remains enforced by Supabase RLS; this module never uses
 * service-role credentials and deliberately exposes only schema-verified calls.
 */
(() => {
  "use strict";
  const getClient = () => {
    const client = window.TACOMA_SUPABASE;
    if (!client) throw new Error("Tacoma Nights database is not ready. Reload the page and try again.");
    return client;
  };
  const requireUser = async () => {
    const { data, error } = await getClient().auth.getUser();
    if (error) throw error;
    if (!data.user) throw new Error("Please sign in to continue.");
    return data.user;
  };
  const checked = (result) => {
    if (result.error) throw result.error;
    return result.data;
  };
  const text = (value, max = 2000) => {
    const valueText = String(value ?? "").trim();
    if (!valueText || valueText.length > max) throw new Error("Please enter valid text (maximum " + max + " characters).");
    return valueText;
  };
  const api = Object.freeze({
    auth: Object.freeze({
      user: async () => {
        const { data, error } = await getClient().auth.getUser();
        if (error) throw error;
        return data.user || null;
      },
      signOut: async () => checked(await getClient().auth.signOut())
    }),
    feed: Object.freeze({
      list: async ({ limit = 30 } = {}) => checked(await getClient()
        .from("community_posts")
        .select("id,author_id,body,post_type,status,created_at,updated_at")
        .eq("status", "published")
        .order("created_at", { ascending: false })
        .limit(Math.min(Math.max(Number(limit) || 30, 1), 100))),
      publish: async ({ body, post_type = "discussion" }) => {
        const user = await requireUser();
        return checked(await getClient().from("community_posts").insert({
          author_id: user.id, body: text(body), post_type, status: "published"
        }).select("id,author_id,body,post_type,status,created_at").single());
      },
      comments: async (postId) => checked(await getClient().from("community_comments")
        .select("id,post_id,author_id,body,created_at")
        .eq("post_id", postId).eq("status", "published")
        .order("created_at", { ascending: true }).limit(100)),
      comment: async ({ postId, body }) => {
        const user = await requireUser();
        return checked(await getClient().from("community_comments").insert({
          post_id: postId, author_id: user.id, body: text(body)
        }).select("id,post_id,author_id,body,created_at").single());
      },
      react: async ({ postId, reaction = "like" }) => {
        const user = await requireUser();
        return checked(await getClient().from("community_reactions").upsert({
          post_id: postId, user_id: user.id, reaction
        }, { onConflict: "post_id,user_id" }));
      }
    }),
    events: Object.freeze({
      list: async ({ limit = 50 } = {}) => checked(await getClient().from("community_events")
        .select("id,organizer_id,title,description,location,starts_at,ends_at,visibility,status,capacity,waitlist_enabled")
        .eq("status", "published").eq("visibility", "public")
        .gte("starts_at", new Date().toISOString())
        .order("starts_at", { ascending: true }).limit(Math.min(Math.max(Number(limit) || 50, 1), 100))),
      create: async ({ title, description = "", location = "", starts_at, ends_at = null, capacity = null }) => {
        const user = await requireUser();
        if (!starts_at || Number.isNaN(Date.parse(starts_at))) throw new Error("Choose a valid event start time.");
        return checked(await getClient().from("community_events").insert({
          organizer_id: user.id, title: text(title, 180), description: String(description).trim().slice(0, 4000),
          location: String(location).trim().slice(0, 300), starts_at, ends_at,
          capacity: capacity == null || capacity === "" ? null : Math.max(1, Number(capacity)),
          visibility: "public", status: "published"
        }).select("id,title,starts_at,organizer_id").single());
      }
    }),
    polls: Object.freeze({
      list: async ({ limit = 30 } = {}) => checked(await getClient().from("community_polls")
        .select("id,creator_id,question,options,visibility,closes_at,status,created_at")
        .eq("status", "active").eq("visibility", "public")
        .order("created_at", { ascending: false }).limit(Math.min(Math.max(Number(limit) || 30, 1), 100))),
      vote: async ({ pollId, optionIndex }) => {
        const user = await requireUser();
        const index = Number(optionIndex);
        if (!Number.isInteger(index) || index < 0) throw new Error("Choose a valid poll option.");
        return checked(await getClient().from("community_poll_votes").upsert({
          poll_id: pollId, user_id: user.id, option_index: index
        }, { onConflict: "poll_id,user_id" }));
      }
    }),
    organizations: Object.freeze({
      verified: async ({ limit = 50 } = {}) => checked(await getClient().from("community_organizations")
        .select("id,name,slug,organization_type,description,website_url,service_area,logo_url,verification_status")
        .eq("verification_status", "verified").order("name").limit(Math.min(Math.max(Number(limit) || 50, 1), 100)))
    }),
    member: Object.freeze({
      notifications: async ({ unreadOnly = false, limit = 40 } = {}) => {
        const user = await requireUser();
        let query = getClient().from("member_notifications")
          .select("id,actor_id,notification_type,title,body,target_url,is_read,created_at")
          .eq("user_id", user.id).order("created_at", { ascending: false })
          .limit(Math.min(Math.max(Number(limit) || 40, 1), 100));
        if (unreadOnly) query = query.eq("is_read", false);
        return checked(await query);
      },
      messages: async (otherUserId, { limit = 50 } = {}) => {
        const user = await requireUser();
        return checked(await getClient().from("direct_messages")
          .select("id,sender_id,recipient_id,body,read_at,created_at")
          .or("and(sender_id.eq." + user.id + ",recipient_id.eq." + otherUserId + "),and(sender_id.eq." + otherUserId + ",recipient_id.eq." + user.id + ")")
          .order("created_at", { ascending: true }).limit(Math.min(Math.max(Number(limit) || 50, 1), 100)));
      },
      sendMessage: async ({ recipientId, body }) => {
        const user = await requireUser();
        if (!recipientId || recipientId === user.id) throw new Error("Choose another member.");
        return checked(await getClient().from("direct_messages").insert({
          sender_id: user.id, recipient_id: recipientId, body: text(body, 4000)
        }).select("id,sender_id,recipient_id,body,created_at").single());
      }
    })
  });
  window.TACOMA_DATA = api;
  window.dispatchEvent(new CustomEvent("tacoma:data-ready", { detail: { project: "tmcdmxolvsawgfnqirmy" } }));
})();
