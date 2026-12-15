(()=>{"use strict";
const form=document.querySelector("#creator-application");if(!form)return;
const status=document.querySelector("#application-status"),minor=document.querySelector("#applicant-under18"),guardian=document.querySelector("#guardian-fields");
const cfg=window.TN_CONFIG||{},ready=Boolean(cfg.supabaseUrl&&cfg.supabaseAnonKey&&window.supabase?.createClient);
const db=ready?window.supabase.createClient(cfg.supabaseUrl,cfg.supabaseAnonKey):null;
minor.addEventListener("change",()=>{guardian.hidden=!minor.checked;guardian.querySelectorAll("input").forEach(x=>x.required=minor.checked)});
const field=n=>String(new FormData(form).get(n)||"").trim();
form.addEventListener("submit",async e=>{
 e.preventDefault();if(!form.reportValidity())return;
 if(field("website")){status.textContent="Thank you. Your submission has been received.";form.reset();guardian.hidden=true;return}
 if(!db){status.textContent="Application submission is not enabled yet. Please check back soon or contact crowrulesentertainment@gmail.com. Your information has not been sent.";return}
 if(field("under18")==="on"&&(!field("guardian_name")||!field("guardian_email"))){status.textContent="Please provide a parent or legal guardian contact so our team can follow up through an appropriate safeguarding process.";return}
 const payload={applicant_name:field("name"),applicant_email:field("email"),role_interest:field("role"),show_interests:[field("show")],experience_summary:field("experience"),portfolio_url:field("portfolio")||null,availability:{notes:field("availability")},applicant_is_under_18:field("under18")==="on",guardian_contact_name:field("guardian_name")||null,guardian_contact_email:field("guardian_email")||null,privacy_acknowledged:field("privacy_ack")==="on"};
 const button=form.querySelector('button[type="submit"]');button.disabled=true;button.textContent="Submitting…";status.textContent="Sending your application securely…";
 try{const {error}=await db.from("tn_talent_applications").insert(payload);if(error)throw error;form.reset();guardian.hidden=true;status.textContent="Your application has been submitted. Thank you for your interest in Tacoma Nights. A team member will review it; submission does not guarantee acceptance or participation."}
 catch(err){status.textContent="We could not submit your application: "+(err?.message||"Please try again later or contact crowrulesentertainment@gmail.com.");}
 finally{button.disabled=false;button.textContent="Submit contributor application ↗"}
});
})();