'use strict';

const safe = value => typeof value === 'string' ? value : '';
const date = value => value?.toMillis?.() || 0;
const collections = ['users','jobs','bids','reviews','adminReviewArchive','jobReports'];
const identity = u => ({id:u.uid,email:u.email || '',disabled:u.disabled,verified:u.emailVerified,
  since:Date.parse(u.metadata?.creationTime)||0});
function project(name, id, d) {
  const base={id,at:date(d.createdAt)};
  if(name==='jobReports')return {...base,jobId:safe(d.jobId),reporterId:safe(d.reporterId),reportedWorkerId:safe(d.reportedWorkerId),
    reason:safe(d.reason),details:safe(d.details),status:safe(d.status),reviewedAt:date(d.reviewedAt)};
  if(name==='users'){
    const roles=Array.isArray(d.roles)?d.roles:[];
    return {...base,name:safe(d.name),city:safe(d.location),
      customer:roles.includes('customer') || d.activeRole==='customer' || d.role==='customer',
      worker:roles.includes('worker') || d.role==='worker' || d.workerProfileCompleted===true,
      skills:Array.isArray(d.skills)?d.skills.filter(s=>typeof s==='string'):[],
      availability:safe(d.availability)||'Available',experience:safe(d.experience)};
  }
  const shared={...base,service:safe(d.service),workerId:safe(d.workerId)};
  if(name==='jobs')return {...shared,status:safe(d.status),customerId:safe(d.customerId),
    city:safe(d.location),description:safe(d.description),budget:safe(String(d.budget??'')),
    price:safe(String(d.acceptedAmount??'')),time:safe(d.preferredTime),closed:date(d.closedAt)};
  if(name==='bids')return {...shared,status:safe(d.status),jobId:safe(d.jobId),amount:String(d.amount??'')};
  return {...shared,hidden:name==='adminReviewArchive'||d.hidden===true,
    stars:Number(d.rating)||0,comment:safe(d.comment),jobId:safe(d.jobId)||id};
}

function assemble(cache,accounts,admin) {
  const people=new Map([...cache.users].map(([id,u])=>[id,{...u,status:'No login'}]));
  for(const a of accounts){
    const person=people.get(a.id) || {id:a.id,skills:[],name:'',city:''};
    people.set(a.id,{...person,email:a.email,at:person.at||a.since,
      status:a.disabled?'Suspended':a.verified?'Active':'Unverified',admin:a.id===admin});
  }
  const name=id=>people.get(id)?.name || (id?'Account '+id.slice(0,6):'—');
  const jobs=[...cache.jobs.values()].map(j=>{
    const u=people.get(j.customerId);
    if(u)u.customer=true;
    return {...j,customer:name(j.customerId),worker:name(j.workerId)};
  });
  const bids=[...cache.bids.values()].map(b=>{
    const j=cache.jobs.get(b.jobId);
    return {...b,worker:name(b.workerId),customer:name(j?.customerId),service:b.service||j?.service||'—'};
  });
  const reviews=[...cache.reviews.values()].map(r=>{
    const entry=r.hidden?cache.adminReviewArchive.get(r.id)||r:r;
    return {...entry,worker:name(entry.workerId),customer:name(cache.jobs.get(entry.jobId)?.customerId)};
  });
  const reports=[...cache.jobReports.values()].map(r=>{
    const j=cache.jobs.get(r.jobId);
    const role=r.reportedWorkerId?'worker':'customer';
    const targetId=role==='worker'?
      (j?.workerId===r.reportedWorkerId && j.customerId===r.reporterId ? j.workerId : null):j?.customerId;
    return {...r,targetId,target:name(targetId),role,service:j?.service,description:j?.description,customerId:j?.customerId,
      customer:name(j?.customerId),reporter:name(r.reporterId)};
  });
  return {users:[...people.values()],jobs,bids,reviews,reports};
}

function records({db,auth},admin){
  const cache=Object.fromEntries(collections.map(key=>[key,new Map()]));
  let accounts=[],last=0,loading,revision=0;
  const pending=new Set(collections);
  const listeners=new Map();
  function listen(key){
    const stop=db.collection(key).onSnapshot(s=>{
      if(pending.has(key))cache[key].clear();
      for(const change of s.docChanges()){
        const doc=change.doc;
        if(change.type==='removed')cache[key].delete(doc.id);
        else cache[key].set(doc.id,project(key,doc.id,doc.data()));
      }
      pending.delete(key);
      revision++;
    },err=>{
      console.error('Snapshot unavailable',key,err.code);
      pending.add(key);
      setTimeout(()=>listen(key),15000).unref();
    });
    listeners.set(key,stop);
  }
  async function refresh(){
    const list=[];
    let token;
    do{
      const page=await auth.listUsers(1000,token);
      list.push(...page.users.map(identity));
      token=page.pageToken;
    }while(token);
    accounts=list;
    last=Date.now();
    revision++;
  }
  async function snapshot(force=false){
    if(!listeners.size) collections.forEach(listen);
    if(force || Date.now()-last>60000){
      loading ||= refresh().finally(()=>{loading=null;});
      await loading;
    }
    if(pending.size)return null;
    return {revision,...assemble(cache,accounts,admin)};
  }
  async function change(kind,id,by){
    if(typeof id!=='string'||!id||id.length>256||id.includes('/')||id==='.'||id==='..')throw Error('invalid');
    if(['confirmReport','dismissReport'].includes(kind)){
      const ref=db.collection('jobReports').doc(id);
      await db.runTransaction(async tx=>{
        const report=await tx.get(ref);
        if(report.get('status')!=='open')throw Error('conflict');
        tx.update(ref,{status:kind==='confirmReport'?'confirmed':'dismissed',reviewedAt:new Date(),reviewedBy:by});
      });
      return;
    }
    if(['suspend','reactivate'].includes(kind)){
      if(id===admin || id===by)throw Error('self');
      const disabled=kind==='suspend';
      const user=await auth.getUser(id);
      if(user.disabled===disabled)throw Error('conflict');
      const block=db.collection('suspendedAccounts').doc(id);
      if(disabled)await block.set({by,at:new Date()});
      try{
        await auth.updateUser(id,{disabled});
        if(!disabled)await block.delete();
      }catch(error){
        if(disabled)await block.delete();
        else await auth.updateUser(id,{disabled:true});
        throw error;
      }
      last=0;
      if(disabled)await auth.revokeRefreshTokens(id);
      return;
    }
    if(!['hide','restore'].includes(kind))throw Error('invalid');
    const ref=db.collection('reviews').doc(id);
    const archive=db.collection('adminReviewArchive').doc(id);
    await db.runTransaction(async tx=>{
      const review=await tx.get(ref);
      const old=await tx.get(archive);
      if(!review.exists)throw Error('conflict');
      if(kind==='hide'){
        if(old.exists||review.get('hidden')===true)throw Error('conflict');
        tx.create(archive,review.data());
        // Keep a marker so the original job cannot be reviewed twice.
        tx.set(ref,{hidden:true,jobId:id});
      }else{
        if(!old.exists||review.get('hidden')!==true)throw Error('conflict');
        tx.set(ref,old.data());
        tx.delete(archive);
      }
    });
  }
  return {snapshot,change,close:()=>listeners.forEach(stop=>stop())};
}
module.exports={records,project,assemble,identity};
