import { createClient } from "@supabase/supabase-js";
import pg from "pg";
import ffmpegPath from "ffmpeg-static";
import { execFile } from "node:child_process";
import { promisify } from "node:util";
import { mkdtemp, rm, writeFile, stat } from "node:fs/promises";
import { createReadStream, createWriteStream } from "node:fs";
import { Readable } from "node:stream";
import { pipeline } from "node:stream/promises";
import { tmpdir } from "node:os";
import path from "node:path";
import { setTimeout as delay } from "node:timers/promises";
const exec=promisify(execFile),{Pool}=pg;
const required=["SUPABASE_URL","SUPABASE_SERVICE_ROLE_KEY","DATABASE_URL"];
for(const key of required)if(!process.env[key])throw new Error(key+" is required; configure it as a Render secret.");
if(!ffmpegPath)throw new Error("ffmpeg-static binary unavailable.");
const supabase=createClient(process.env.SUPABASE_URL,process.env.SUPABASE_SERVICE_ROLE_KEY,{auth:{persistSession:false,autoRefreshToken:false}});
const pool=new Pool({connectionString:process.env.DATABASE_URL,ssl:{rejectUnauthorized:false},max:2});
let stopping=false,current=null;
process.on("SIGTERM",()=>{stopping=true;console.log("SIGTERM received; finish current render before exit.");});
process.on("SIGINT",()=>{stopping=true;});
const esc=(s)=>String(s||"").replace(/\\/g,"\\\\").replace(/:/g,"\\:").replace(/'/g,"\\'").replace(/%/g,"\\%");
async function signed(bucket,key){const{data,error}=await supabase.storage.from(bucket).createSignedUrl(key,3600);if(error)throw error;return data.signedUrl}
async function download(url,file){const r=await fetch(url);if(!r.ok||!r.body)throw new Error("Source download failed: HTTP "+r.status);await pipeline(Readable.fromWeb(r.body),createWriteStream(file))}
async function uploadFile(file,bucket,key,mime){const info=await stat(file),url=process.env.SUPABASE_URL.replace(/\\/$/,"")+"/storage/v1/object/"+bucket+"/"+key.split("/").map(encodeURIComponent).join("/");const response=await fetch(url,{method:"POST",headers:{authorization:"Bearer "+process.env.SUPABASE_SERVICE_ROLE_KEY,apikey:process.env.SUPABASE_SERVICE_ROLE_KEY,"content-type":mime,"content-length":String(info.size),"x-upsert":"false"},body:createReadStream(file),duplex:"half"});if(!response.ok)throw new Error("Private output upload failed: HTTP "+response.status+" "+(await response.text()).slice(0,500))}
async function render(job){const dir=await mkdtemp(path.join(tmpdir(),"tn-clip-"));try{
 const src=path.join(dir,"source"),out=path.join(dir,"render.mp4");await download(await signed(job.source_bucket,job.source_path),src);
 let caption=null;if(job.captions_enabled&&job.caption_bucket&&job.caption_path){caption=path.join(dir,job.caption_path.toLowerCase().endsWith(".vtt")?"captions.vtt":"captions.srt");await download(await signed(job.caption_bucket,job.caption_path),caption);}
 const dims=job.aspect_ratio==="9:16"?[1080,1920]:job.aspect_ratio==="1:1"?[1080,1080]:[1920,1080],w=dims[0],h=dims[1],duration=Number(job.out_seconds)-Number(job.in_seconds);
 const args=["-hide_banner","-y","-ss",String(job.in_seconds),"-t",String(duration),"-i",src];
 const segments=[];
 if(job.intro_enabled){args.push("-f","lavfi","-i",`color=c=0x09090b:s=${w}x${h}:d=1.5`);segments.push("intro")}
 let main="[0:v]scale="+w+":"+h+":force_original_aspect_ratio=increase,crop="+w+":"+h;
 if(caption)main+=",subtitles=filename='"+caption.replace(/'/g,"\\\\'")+"'";
 if(job.lower_third_text)main+=",drawbox=x=0:y=ih-190:w=iw:h=190:color=0x09090b@0.78:t=fill,drawtext=fontfile=/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf:text='"+esc(job.lower_third_text)+"':fontcolor=white:fontsize="+Math.round(h*.027)+":x=iw*.06:y=ih-125";
 main+="[main]";const filters=[main];
 if(job.intro_enabled){filters.push("[1:v]drawtext=fontfile=/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf:text='TACOMA NIGHTS':fontcolor=white:fontsize="+Math.round(h*.065)+":x=(w-text_w)/2:y=(h-text_h)/2,drawtext=fontfile=/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf:text='CROWRULES ENTERTAINMENT':fontcolor=0xD8BB7D:fontsize="+Math.round(h*.022)+":x=(w-text_w)/2:y=h*.62[intro]")}
 if(job.outro_enabled){const idx=job.intro_enabled?2:1;args.push("-f","lavfi","-i",`color=c=0x09090b:s=${w}x${h}:d=1.5`);filters.push("["+idx+":v]drawtext=fontfile=/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf:text='ONE COMPANY. ONE UNIVERSE.':fontcolor=white:fontsize="+Math.round(h*.045)+":x=(w-text_w)/2:y=(h-text_h)/2[outro]")}
 const parts=[];if(job.intro_enabled)parts.push("[intro]");parts.push("[main]");if(job.outro_enabled)parts.push("[outro]");filters.push(parts.join("")+"concat=n="+parts.length+":v=1:a=0[vout]");
 args.push("-filter_complex",filters.join(";"),"-map","[vout]","-map","0:a?","-af","apad","-shortest","-c:v","libx264","-preset","veryfast","-crf","21","-pix_fmt","yuv420p","-c:a","aac","-b:a","160k","-movflags","+faststart",out);
 await exec(ffmpegPath,args,{maxBuffer:8*1024*1024,timeout:1000*60*60});
 const key=job.created_by+"/clip-projects/"+job.id+"/final-"+Date.now()+".mp4";
 await uploadFile(out,"tn-production-private",key,"video/mp4");
 const{error:updateError}=await supabase.from("tn_clip_projects").update({status:"needs_review",output_bucket:"tn-production-private",output_path:key,render_error:null,updated_at:new Date().toISOString()}).eq("id",job.id).eq("status","rendering");if(updateError)throw updateError;
 console.log("Rendered clip",job.id);
 }finally{await rm(dir,{recursive:true,force:true})}}
async function loop(){while(!stopping){try{const{rows}=await pool.query("select * from private.tn_claim_clip_project()");if(!rows.length){await delay(5000);continue}current=rows[0];try{await render(current)}catch(e){console.error("Render failed",current.id,e);await supabase.from("tn_clip_projects").update({status:"failed",render_error:String(e.message||e).slice(0,2000),updated_at:new Date().toISOString()}).eq("id",current.id).eq("status","rendering")}finally{current=null}}catch(e){console.error("Queue poll failed",e);await delay(10000)}}}
try{await loop()}finally{await pool.end();console.log("Worker stopped cleanly.");}