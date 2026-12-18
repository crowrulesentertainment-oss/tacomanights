(() => {
  "use strict";
  const form = document.getElementById("contact-form");
  if (!form) return;
  const status = document.getElementById("contact-status");
  const button = document.getElementById("contact-submit");
  const setStatus = (message, type = "") => {
    status.textContent = message;
    status.className = "contact-status" + (type ? " " + type : "");
  };
  form.addEventListener("submit", async event => {
    event.preventDefault();
    if (!form.reportValidity()) return;
    const db = window.TACOMA_SUPABASE;
    if (!db) {
      setStatus("The contact form is temporarily unavailable. Please email crowrulesentertainment@gmail.com.", "error");
      return;
    }
    const values = new FormData(form);
    // Quietly accept the honeypot without storing bot-submitted content.
    if (String(values.get("website") || "").trim()) {
      form.reset();
      setStatus("Thanks. Your message has been received.", "success");
      return;
    }
    const payload = {
      name: String(values.get("name") || "").trim(),
      email: String(values.get("email") || "").trim(),
      topic: String(values.get("topic") || "general"),
      subject: String(values.get("subject") || "").trim(),
      message: String(values.get("message") || "").trim()
    };
    button.disabled = true;
    button.textContent = "SENDING…";
    setStatus("Sending your message…");
    try {
      const { error } = await db.from("contact_submissions").insert(payload);
      if (error) throw error;
      form.reset();
      setStatus("Your message has been received. Thank you for reaching out to Tacoma Nights.", "success");
    } catch (error) {
      console.error("Tacoma Nights contact submission failed:", error);
      setStatus("We couldn't send your message just now. Please try again or email crowrulesentertainment@gmail.com.", "error");
    } finally {
      button.disabled = false;
      button.textContent = "Send Message ↗";
    }
  });
})();