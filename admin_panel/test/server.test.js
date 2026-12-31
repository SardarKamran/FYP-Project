const test=require('node:test');
const assert=require('node:assert/strict');
const {records}=require('../records');
const {createPanel}=require('../server');

test('session, origin, logout and revocation',async t=>{
  const origin='http://127.0.0.1:32145';
  const server=createPanel({origin,uid:'a',login:async e=>e,check:async()=>false,
    store:{snapshot:async()=>({revision:1})}});
  await new Promise(resolve=>server.listen(32145,'127.0.0.1',resolve));
  t.after(()=>server.close());
  let cookie='';
  const post=(path,source=origin)=>fetch(origin+'/api/'+path,{method:'POST',
    headers:{origin:source,cookie,'content-type':'application/json'},
    body:JSON.stringify({email:'test@example.test',password:'mock'})});
  assert.equal((await post('data')).status,401);
  assert.equal((await post('login','https://example.test')).status,403);
  for(const action of ['logout','change']){
    cookie=(await post('login')).headers.get('set-cookie').split(';')[0];
    assert.equal((await post('data')).status,200);
    assert.equal((await post(action)).status,action==='logout'?200:401);
    assert.equal((await post('data')).status,401);
  }
});

test('self protection and reversible account suspension',async()=>{
  const u={disabled:false};
  const auth={getUser:async()=>u,updateUser:async(_,v)=>Object.assign(u,v),
    revokeRefreshTokens:async id=>{u.revoked=id;}};
  let blocked=false;
  const db={collection:()=>({doc:()=>({set:async()=>{blocked=true;},delete:async()=>{blocked=false;}})})};
  const store=records({auth,db},'a');
  await assert.rejects(store.change('suspend','a','a'),/self/);
  await store.change('suspend','b','a');
  assert.equal(blocked,true);
  assert.deepEqual(u,{disabled:true,revoked:'b'});
  await store.change('reactivate','b','a');
  assert.equal(u.disabled,false);
  assert.equal(blocked,false);
});

test('hidden review keeps job marker and restores original',async()=>{
  const original={rating:5,workerId:'worker',comment:'Good'};
  const docs=new Map([['reviews/j',original]]);
  const db={collection:n=>({doc:id=>n+'/'+id}),runTransaction:f=>f({
    get:k=>({exists:docs.has(k),get:p=>docs.get(k)?.[p],data:()=>docs.get(k)}),
    set:docs.set.bind(docs),create:docs.set.bind(docs),delete:docs.delete.bind(docs)
  })};
  const store=records({db},'a');
  await store.change('hide','j','a');
  assert.deepEqual(docs.get('reviews/j'),{hidden:true,jobId:'j'});
  await assert.rejects(store.change('hide','j','a'),/conflict/);
  await store.change('restore','j','a');
  assert.deepEqual(docs.get('reviews/j'),original);
  assert.equal(docs.size,1);
});

test('admin can decide an open report only once',async()=>{
  const report={status:'open'};
  const db={collection:()=>({doc:id=>id}),runTransaction:fn=>fn({
    get:()=>({get:k=>report[k]}),update:(_,fields)=>Object.assign(report,fields)
  })};
  const store=records({db},'admin');
  await store.change('confirmReport','r','admin');
  assert.equal(report.status,'confirmed');
  assert.equal(report.reviewedBy,'admin');
  await assert.rejects(store.change('dismissReport','r','admin'),/conflict/);
});

test('reports target the correct account in both directions',()=>{
 const {project,assemble}=require('../records');
 const cache=Object.fromEntries(['users','jobs','bids','reviews','adminReviewArchive','jobReports'].map(k=>[k,new Map()]));
 cache.jobs.set('j',{customerId:'c',workerId:'w'});
 for(const [id,data] of [['a',{reporterId:'w'}],['b',{reporterId:'c',reportedWorkerId:'w'}],['bad',{reporterId:'c',reportedWorkerId:'x'}]]){
   cache.jobReports.set(id,project('jobReports',id,{jobId:'j',...data}));
 }
 const {reports}=assemble(cache,[],'admin');
 assert.deepEqual(reports.map(r=>r.targetId),['c','w',null]);
});
