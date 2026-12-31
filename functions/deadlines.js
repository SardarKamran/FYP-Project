"use strict";
const {FieldValue,Timestamp}=require("firebase-admin/firestore");
const {nearbyId}=require("./alerts");
const lead=15*60000;
function endsAt(j){
  if(j?.status!=="open" || !j.createdAt || !Number.isInteger(j.biddingMinutes))return null;
  return j.createdAt.toMillis()+j.biddingMinutes*60000;
}
function due(j,now){
  const end=endsAt(j);
  if(end===null)return null;
  if(now>=end)return "expire";
  if(now>=end-lead && j.remindedFor!== (j.deadlineEvent||"initial"))return "remind";
  return null;
}
function note(userId,jobId,type,title,message){
  return {userId,jobId,type,title,message,read:false,createdAt:FieldValue.serverTimestamp()};
}
async function checkJob(db,ref){
  await db.runTransaction(async tx=>{
    const snap=await tx.get(ref),j=snap.data();
    const now=snap.readTime.toMillis();
    switch(due(j,now)){
      case "expire":
        tx.update(ref,{status:"expired",closedAt:Timestamp.fromMillis(endsAt(j)),expireBids:true});
        break;
      case "remind":{
        const key=j.deadlineEvent||"initial";
        const remaining=Math.ceil((endsAt(j)-now)/60000);
        tx.create(db.collection("notifications").doc(nearbyId(ref.id,"reminder:"+key)),
          note(j.customerId,ref.id,"deadlineReminder","Bidding closes soon",
            "Up to "+remaining+" min left for "+j.service+". Review your bids."));
        tx.update(ref,{remindedFor:key});
        break;
      }
    }
  });
}
async function finishBids(db,ref){
  const bids=await db.collection("bids").where("jobId","==",ref.id).get();
  for(const b of bids.docs){
    if(b.get("status")!=="pending")continue;
    await db.runTransaction(async tx=>{
      const offer=await tx.get(b.ref);
      if(offer.get("status")==="pending")tx.update(b.ref,{status:"expired",decidedAt:FieldValue.serverTimestamp()});
    });
  }
  await ref.update({expireBids:FieldValue.delete()});
}
async function announce(db,event){
  const {jobId,minutes,createdAt}=event.data();
  const ref=db.collection("jobs").doc(jobId);
  const offers=await db.collection("bids").where("jobId","==",jobId).get();
  for(const b of offers.docs){
    if(b.get("createdAt")?.toMillis()>createdAt.toMillis())continue;
    await db.runTransaction(async tx=>{
      const snap=await tx.get(ref),job=snap.data();
      if(!job||job.deadlineEvent!==event.id||!(endsAt(job)>snap.readTime.toMillis()))return;
      const alert=db.collection("notifications").doc(nearbyId(event.id,b.id));
      if((await tx.get(alert)).exists)return;
      tx.create(alert,note(b.get("workerId"),jobId,"deadlineChanged","Bidding deadline changed",
        job.service+" now accepts bids for "+(minutes<60?minutes+" minutes":minutes/60+" h")+" from posting. Open for time left."));
    });
  }
  await event.ref.delete();
}
// Snapshot caches avoid repeated polling reads. Durable flags survive a PC restart.
function watchDeadlines(db){
  const running=new Set();
  function watch(query,eligible,work){
    const docs=new Map();
    let offset=0;
    function tick(){
      for(const doc of docs.values()){
        const key=doc.ref.path;
        if(running.has(key)||!eligible(doc.data(),Date.now()+offset))continue;
        running.add(key);
        work(doc).catch(err=>console.error("Deadline task failed",err.code||err.name))
          .finally(()=>running.delete(key));
      }
    }
    query.onSnapshot(s=>{
      offset=s.readTime.toMillis()-Date.now();
      for(const c of s.docChanges()){
        if(c.type==="removed")docs.delete(c.doc.id);
        else docs.set(c.doc.id,c.doc);
      }
      tick();
    },err=>{console.error("Deadline listener stopped",err.code);process.exit(1);});
    setInterval(tick,5000);
  }
  watch(db.collection("jobs").where("status","==","open"),due,d=>checkJob(db,d.ref));
  watch(db.collection("jobs").where("expireBids","==",true),()=>true,d=>finishBids(db,d.ref));
  watch(db.collection("deadlineChanges"),()=>true,d=>announce(db,d));
}
module.exports={watchDeadlines,endsAt,due,checkJob,finishBids,announce};
