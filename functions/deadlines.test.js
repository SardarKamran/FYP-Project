const test=require('node:test');
const assert=require('node:assert/strict');
const {due,watchDeadlines,announce,checkJob,finishBids}=require('./deadlines');
const {Timestamp,getFirestore}=require('firebase-admin/firestore');
const {initializeApp}=require('firebase-admin/app');
const base={status:'open',biddingMinutes:30,createdAt:Timestamp.fromMillis(0)};
test('reminder threshold, duplicate prevention and assignment',()=>{
  assert.equal(due(base,899999),null);
  assert.equal(due(base,900000),'remind');
  assert.equal(due({...base,remindedFor:'initial'},900001),null);
  assert.equal(due(base,1800000),'expire');
  assert.equal(due({...base,status:'assigned'},1800000),null);
  assert.equal(due({...base,biddingMinutes:undefined},1800000),null);
  assert.equal(typeof watchDeadlines,'function');
});
test('emulator sends one reminder, alerts existing bidders, expires pending only',
{skip:process.env.FIRESTORE_EMULATOR_HOST!=='127.0.0.1:8187'},async t=>{
  const db=getFirestore(initializeApp({projectId:'demo-labourlink'}));
  t.after(()=>db.terminate());
  const j=db.doc('jobs/clock'),b=db.doc('bids/clock_bid'),event=db.doc('deadlineChanges/clockEdit');
  const ago=n=>Timestamp.fromMillis(Date.now()-n*60000);
  await j.set({...base,customerId:'customer',service:'Painting',deadlineEvent:'clockEdit',createdAt:ago(16)});
  await b.set({workerId:'worker',jobId:j.id,status:'pending',createdAt:ago(8)});
  await event.set({jobId:j.id,minutes:30,createdAt:ago(4)});
  const snapshot=await event.get();
  await announce(db,snapshot);
  await announce(db,snapshot);
  await checkJob(db,j);
  await checkJob(db,j);
  const notes=await db.collection('notifications').where('jobId','==',j.id).get();
  assert.deepEqual(notes.docs.map(n=>n.get('type')).sort(),['deadlineChanged','deadlineReminder']);
  await j.update({createdAt:ago(31)});
  await checkJob(db,j);
  assert.equal((await j.get()).get('status'),'expired');
  await finishBids(db,j);
  assert.equal((await b.get()).get('status'),'expired');
});
