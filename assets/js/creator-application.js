(()=>{"use strict";
const form=document.querySelector("#creator-application");if(!form)return;
const status=document.querySelector("#application-status"),minor=document.querySelector("#applicant-under18"),guardian=document.querySelector("#guardian-fields");
const cfg=window.TN_CONFIG||{},key=cfg.supabasePublishableKey||cfg.supabaseAnonKey;
const ready=Boolean(cfg.supabaseUrl&&key&&window.supabase?.createClient);
const db=ready?window.supabase.createClient(cfg.supabaseUrl,key):null;
minor.addEventListener("change",()=>{guardian.hidden=!minor.checked;guardian.querySelectorAll("input").forEach(x=>x.required=minor.checked)});
const field=n=>String(new FormData(form).get(n)||"").trim();
form.addEventListener("submit",async e=>{
 e.preventDefault();if(!form.reportValidity())return;
 if(field("website")){status.textContent="Thank you. Your submission has been received.";form.reset();guardian.hidden=true;return}
 if(!db){status.textContent="Secure application submission is unavailable. Your information has not been sent. Please contact crowrulesentertainment@gmail.com.";return}
 if(field("under18")==="on"&&(!field("guardian_name")||!field("guardian_email"))){status.textContent="Please provide a parent or legal guardian contact so our team can follow up through the safeguarding process.";return}
 const message=[
  "Contributor role: "+field("role"),
  "Program interest: "+field("show"),
  "Experience and contribution: "+field("experience"),
  "Availability: "+field("availability"),
  "Applicant under 18: "+(field("under18")==="on"?"Yes":"No"),
  "Parent/guardian name: "+field("guardian_name"),
  "Parent/guardian email: "+field("guardian_email"),
  "Volunteer participation acknowledged: "+(field("volunteer_ack")==="on"?"Yes":"No"),
  "Privacy notice acknowledged: "+(field("privacy_ack")==="on"?"Yes":"No")
 ].join("\n\n");
 const payload={submission_type:"crew_interest",full_name:field("name"),email:field("email"),organization:field("show")||null,interest_area:field("role"),portfolio_url:field("portfolio")||null,subject:"Tacoma Nights contributor application",message,consent_to_contact:true,status:"new"};
 const button=form.querySelector('button[type="submit"]');button.disabled=true;button.textContent="Submitting…";status.textContent="Sending your application securely…";
 try{const {error}=await db.from("tacoma_nights_submissions").insert(payload);if(error)throw error;form.reset();guardian.hidden=true;status.textContent="Your application has been submitted securely. A Tacoma Nights team member will review it. Current opportunities are volunteer-based; submission does not guarantee acceptance or participation."}
 catch(err){status.textContent="We could not submit your application: "+(err?.message||"Please try again later or contact crowrulesentertainment@gmail.com.");}
 finally{button.disabled=false;button.textContent="Submit contributor application ↗"}
});
})();