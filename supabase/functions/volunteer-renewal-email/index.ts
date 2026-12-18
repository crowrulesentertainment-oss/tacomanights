import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2.58.0";
const cors={"Access-Control-Allow-Origin":"*","Access-Control-Allow-Headers":"authorization,content-type,x-cron-secret","Access-Control-Allow-Methods":"POST,OPTIONS"};
Deno.serve(async(req:Request)=>{
 if(req.method==="OPTIONS")return new Response("ok",{headers:cors});
 if(req.method!=="POST")return new Response("Method not allowed",{status:405,headers:cors});
 const token=req.headers.get("x-cron-secret");if(!token)return new Response("Unauthorized",{status:401,headers:cors});
 const db=createClient(Deno.env.get("SUPABASE_URL")!,Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);const {data:valid,error:authError}=await db.rpc("cr34_validate_cron_token",{p_token:token});if(authError||valid!==true)return new Response("Unauthorized",{status:401,headers:cors});
 const key=Deno.env.get("RESEND_API_KEY"),sender=Deno.env.get("RENEWAL_FROM_EMAIL");if(!key||!sender)return Response.json({error:"Configure RESEND_API_KEY and RENEWAL_FROM_EMAIL in Supabase Edge Function secrets; queued reminders remain pending."},{status:503,headers:cors});
 const {data:jobs,error}=await db.from("cr_academy_renewal_email_queue_34").select("id,user_id,certificate_id,reminder_type").in("status",["pending","failed"]).lt("attempts",3).order("created_at").limit(100);
 if(error)return Response.json({error:error.message},{status:500,headers:cors});
 let sent=0,failed=0;
 for(const j of jobs||[]){try{
  const [{data:u},{data:c}]=await Promise.all([db.auth.admin.getUserById(j.user_id),db.from("cr_academy_certificates_18").select("learner_name,expires_at,verification_code,course_id").eq("id",j.certificate_id).single()]);
  if(!u.user?.email||!c)throw new Error("Recipient or credential missing");
  const {data:course}=await db.from("cr_academy_courses_18").select("title").eq("id",c.course_id).single();
  const d=new Date(c.expires_at).toLocaleDateString();
  const body={from:sender,to:[u.user.email],subject:"Volunteer credential renewal reminder",text:"Your volunteer credential for "+(course?.title||"your course")+" expires on "+d+". Visit Tacoma Nights Volunteer Renewals to complete recertification. Verification code: "+c.verification_code,html:"<p>Hello "+String(c.learner_name).replace(/[&<>]/g,"")+",</p><p>Your volunteer credential for <strong>"+String(course?.title||"your course").replace(/[&<>]/g,"")+"</strong> expires on "+d+". Visit Tacoma Nights Volunteer Renewals to complete recertification.</p><p>Verification code: "+c.verification_code+"</p>"};
  const response=await fetch("https://api.resend.com/emails",{method:"POST",headers:{Authorization:"Bearer "+key,"Content-Type":"application/json","Idempotency-Key":"cr34-renewal-"+j.id},body:JSON.stringify(body)});
  if(!response.ok)throw new Error("Resend "+response.status+": "+(await response.text()).slice(0,400));
  await db.from("cr_academy_renewal_email_queue_34").update({status:"sent",sent_at:new Date().toISOString(),attempts:j.attempts+1,last_error:null}).eq("id",j.id);sent++;
 }catch(e){await db.from("cr_academy_renewal_email_queue_34").update({status:"failed",attempts:j.attempts+1,last_error:String(e).slice(0,1000)}).eq("id",j.id);failed++;}}
 return Response.json({processed:(jobs||[]).length,sent,failed},{headers:cors});
});