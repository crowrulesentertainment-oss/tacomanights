import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
const SOURCE_URL="https://tmcdmxolvsawgfnqirmy.supabase.co";
const SOURCE_ANON="sb_publishable_kiLbysK9lxAvHvf1hFKI0g_1mF5R2CE";
const DEST_URL=Deno.env.get("SUPABASE_URL")!;
const secretKeys=Deno.env.get("SUPABASE_SECRET_KEYS");
const DEST_SERVICE=secretKeys?JSON.parse(secretKeys)["default"]:Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const BUCKET="tacoma-nights-clips";
const cors={"Access-Control-Allow-Origin":"https://crowrulesentertainment-oss.github.io","Access-Control-Allow-Headers":"authorization, apikey, content-type, x-client-info","Access-Control-Allow-Methods":"POST, OPTIONS","Vary":"Origin"};
const json=(body:unknown,status=200)=>new Response(JSON.stringify(body),{status,headers:{...cors,"Content-Type":"application/json"}});
async function sourceRequest(path:string,token:string){return fetch(SOURCE_URL+path,{headers:{apikey:SOURCE_ANON,Authorization:"Bearer "+token,Accept:"application/json"}});}
Deno.serve(async(req:Request)=>{
 if(req.method==="OPTIONS")return new Response("ok",{headers:cors});
 if(req.method!=="POST")return json({error:"Method not allowed"},405);
 try{
  const auth=req.headers.get("authorization")||"",token=auth.replace(/^Bearer\s+/i,"");
  if(!token||token===auth)return json({error:"A Tacoma Nights session is required."},401);
  const who=await fetch(SOURCE_URL+"/auth/v1/user",{headers:{apikey:SOURCE_ANON,Authorization:"Bearer "+token}});
  if(!who.ok)return json({error:"Your Tacoma Nights session is invalid or expired. Sign in again."},401);
  const user=await who.json();if(!user?.id)return json({error:"Unable to verify your Tacoma Nights account."},401);
  const body=await req.json(),action=String(body.action||"");
  const profileRes=await sourceRequest("/rest/v1/tn_production_profiles?id=eq."+encodeURIComponent(user.id)+"&select=id,role",token);
  if(!profileRes.ok)return json({error:"Could not verify your production permissions."},403);
  const profiles=await profileRes.json(),role=profiles?.[0]?.role;
  if(!["crew","producer","admin"].includes(role))return json({error:"Approved production access is required."},403);
  const media=createClient(DEST_URL,DEST_SERVICE,{auth:{persistSession:false,autoRefreshToken:false}});
  if(action==="create-upload"){
   const assignmentId=String(body.assignment_id||"");
   let episodeId="";
   if(assignmentId){
    const assignmentRes=await sourceRequest("/rest/v1/tn_production_assignments?id=eq."+encodeURIComponent(assignmentId)+"&assignee_id=eq."+encodeURIComponent(user.id)+"&select=id,episode_id,status",token);
    if(!assignmentRes.ok)return json({error:"Could not verify this assignment."},403);
    const rows=await assignmentRes.json();
    if(!rows?.length||["complete","cancelled"].includes(rows[0].status))return json({error:"This assignment is unavailable for uploads."},403);
    episodeId=String(rows[0].episode_id||"");
   }else{
    episodeId=String(body.episode_id||"");
    if(!episodeId)return json({error:"Choose an episode for your Other segment."},400);
    const episodeRes=await sourceRequest("/rest/v1/tn_production_episodes?id=eq."+encodeURIComponent(episodeId)+"&select=id",token);
    if(!episodeRes.ok)return json({error:"Could not verify the selected episode."},403);
    const episodeRows=await episodeRes.json();
    if(!episodeRows?.length)return json({error:"The selected episode is unavailable."},404);
   }
   const mime=String(body.mime_type||"").toLowerCase(),size=Number(body.file_size||0);
   const allowed=["video/mp4","video/webm","video/quicktime","video/x-m4v","audio/aac","audio/mp3","audio/mp4","audio/mpeg","audio/ogg","audio/wav","audio/webm","audio/x-m4a","audio/x-wav","image/jpeg","image/png","image/webp"];
   if(!Number.isFinite(size)||size<=0||size>50*1024*1024*1024)return json({error:"Uploads must be between 1 byte and 50 GB."},413);
   if(!allowed.includes(mime))return json({error:"This file type is not supported by the Tacoma Nights media vault. Use MP4, WebM, MOV, M4V, supported audio, JPG, PNG or WebP."},415);
   const clean=String(body.filename||"segment-file").normalize("NFKD").replace(/[^a-zA-Z0-9._-]+/g,"-").replace(/^-+|-+$/g,"").slice(-120)||"segment-file";
   const path="public-inbox/"+user.id+"/"+episodeId+"/"+crypto.randomUUID()+"-"+clean;
   const signed=await media.storage.from(BUCKET).createSignedUploadUrl(path,{upsert:false});
   if(signed.error)return json({error:signed.error.message},502);
   return json({path,token:signed.data.token,bucket:BUCKET});
  }
  if(action==="list-admin-uploads"){
   if(role!=="admin")return json({error:"Only production administrators can view the full media vault."},403);
   const listRes=await sourceRequest("/rest/v1/tn_production_uploads?select=id,episode_id,assignment_id,uploader_id,title,notes,storage_path,original_filename,mime_type,file_size,status,producer_note,created_at,reviewed_at&order=created_at.desc&limit=500",token);
   if(!listRes.ok)return json({error:"Could not load the production media index. Verify administrator access to production submissions."},403);
   const list=await listRes.json();
   const userIds=[...new Set((list||[]).map((x:any)=>x.uploader_id).filter(Boolean))];
   const assignmentIds=[...new Set((list||[]).map((x:any)=>x.assignment_id).filter(Boolean))];
   const episodeIds=[...new Set((list||[]).map((x:any)=>x.episode_id).filter(Boolean))];
   const [profilesRes,assignmentsRes,episodesRes]=await Promise.all([
    userIds.length?sourceRequest("/rest/v1/tn_production_profiles?id=in.("+userIds.map(encodeURIComponent).join(",")+")&select=id,display_name,email",token):Promise.resolve(new Response("[]",{status:200})),
    assignmentIds.length?sourceRequest("/rest/v1/tn_production_assignments?id=in.("+assignmentIds.map(encodeURIComponent).join(",")+")&select=id,title",token):Promise.resolve(new Response("[]",{status:200})),
    episodeIds.length?sourceRequest("/rest/v1/tn_production_episodes?id=in.("+episodeIds.map(encodeURIComponent).join(",")+")&select=id,episode_number,title",token):Promise.resolve(new Response("[]",{status:200}))
   ]);
   const [profiles,assignments,episodes]=await Promise.all([profilesRes.json(),assignmentsRes.json(),episodesRes.json()]);
   const pm=new Map((profiles||[]).map((x:any)=>[x.id,x])),am=new Map((assignments||[]).map((x:any)=>[x.id,x])),em=new Map((episodes||[]).map((x:any)=>[x.id,x]));
   return json({uploads:(list||[]).map((x:any)=>({...x,uploader_name:pm.get(x.uploader_id)?.display_name||null,uploader_email:pm.get(x.uploader_id)?.email||null,assignment_title:am.get(x.assignment_id)?.title||null,episode_number:em.get(x.episode_id)?.episode_number||null,episode_title:em.get(x.episode_id)?.title||null}))});
  }
  if(action==="configure-bucket"){
   if(role!=="admin")return json({error:"Only production administrators can change media bucket limits."},403);
   const current=await media.storage.getBucket(BUCKET);
   if(current.error)return json({error:current.error.message},502);
   const updated=await media.storage.updateBucket(BUCKET,{public:current.data.public,fileSizeLimit:50*1024*1024*1024,allowedMimeTypes:current.data.allowedMimeTypes??undefined});
   if(updated.error)return json({error:updated.error.message},502);
   return json({ok:true,fileSizeLimit:50*1024*1024*1024,message:"Private media bucket configured for files up to 50 GB. Confirm the project's global Storage limit is also at least 50 GB."});
  }
  if(action==="create-download"){
   const uploadId=String(body.upload_id||"");
   const uploadRes=await sourceRequest("/rest/v1/tn_production_uploads?id=eq."+encodeURIComponent(uploadId)+"&select=id,uploader_id,storage_path,original_filename",token);
   if(!uploadRes.ok)return json({error:"Could not verify submission access."},403);
   const rows=await uploadRes.json();if(!rows?.length)return json({error:"Submission not found or access denied."},404);
   const row=rows[0];
   if(row.uploader_id!==user.id&&!["producer","admin"].includes(role))return json({error:"You cannot access this submission."},403);
   if(String(row.storage_path||"").startsWith("public-inbox/")){
    const signed=await media.storage.from(BUCKET).createSignedUrl(row.storage_path,900,{download:row.original_filename||true});
    if(signed.error)return json({error:signed.error.message},502);
    return json({signedUrl:signed.data.signedUrl,expiresIn:900,storage:"crowrules"});
   }
   const sourceMedia=createClient(SOURCE_URL,SOURCE_ANON,{global:{headers:{Authorization:"Bearer "+token}},auth:{persistSession:false,autoRefreshToken:false}});
   const legacy=await sourceMedia.storage.from("tn-production-private").createSignedUrl(row.storage_path,900,{download:row.original_filename||true});
   if(legacy.error)return json({error:legacy.error.message},502);
   return json({signedUrl:legacy.data.signedUrl,expiresIn:900,storage:"tacoma-nights-legacy"});
  }
  if(action==="delete-submission"){
   const uploadId=String(body.upload_id||"");
   if(!uploadId)return json({error:"A submission ID is required."},400);
   const uploadRes=await sourceRequest("/rest/v1/tn_production_uploads?id=eq."+encodeURIComponent(uploadId)+"&select=id,uploader_id,storage_path",token);
   if(!uploadRes.ok)return json({error:"Could not verify submission ownership."},403);
   const rows=await uploadRes.json();
   if(!rows?.length)return json({error:"Submission not found."},404);
   const row=rows[0];
   if(row.uploader_id!==user.id&&role!=="admin")return json({error:"You can only delete your own submissions."},403);
   const deleteUrl=SOURCE_URL+"/rest/v1/tn_production_uploads?id=eq."+encodeURIComponent(uploadId)+(role==="admin"?"":"&uploader_id=eq."+encodeURIComponent(user.id));
   const deleted=await fetch(deleteUrl,{method:"DELETE",headers:{apikey:SOURCE_ANON,Authorization:"Bearer "+token,Prefer:"return=representation"}});
   if(!deleted.ok)return json({error:"Could not delete the submission record. "+(await deleted.text()).slice(0,300)},403);
   const deletedRows=await deleted.json().catch(()=>[]);
   if(!deletedRows?.length)return json({error:"The submission was not deleted. Check your account permissions."},403);
   const path=String(row.storage_path||"");
   if(path.startsWith("public-inbox/")){
    const removed=await media.storage.from(BUCKET).remove([path]);
    if(removed.error)return json({ok:true,warning:"Submission record deleted, but its stored media file could not be removed: "+removed.error.message});
   }else if(path){
    const sourceMedia=createClient(SOURCE_URL,SOURCE_ANON,{global:{headers:{Authorization:"Bearer "+token}},auth:{persistSession:false,autoRefreshToken:false}});
    const removed=await sourceMedia.storage.from("tn-production-private").remove([path]);
    if(removed.error)return json({ok:true,warning:"Submission record deleted, but its legacy media file could not be removed: "+removed.error.message});
   }
   return json({ok:true});
  }
  if(action==="delete-upload"){
   const path=String(body.path||"");
   if(!path.startsWith("public-inbox/"+user.id+"/"))return json({error:"Invalid cleanup path."},403);
   const removed=await media.storage.from(BUCKET).remove([path]);
   if(removed.error)return json({error:removed.error.message},502);
   return json({ok:true});
  }
  return json({error:"Unknown action."},400);
 }catch(error){return json({error:error instanceof Error?error.message:"Unexpected media service error."},500);}
});