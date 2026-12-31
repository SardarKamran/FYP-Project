const test = require('node:test');
const assert = require('node:assert/strict');
const {matches, messageFor, nearbyId} = require('./alerts');
const point = latitude => ({latitude, longitude: 73});
const job = {status:'open', customerId:'owner', service:'Painter', servicePoint:point(34)};
const worker = {skills:['Painter'], workerProfileCompleted:true, availability:'Available', servicePoint:point(34.089)};
test('Only eligible nearby workers receive job notifications', () => {
  assert.ok(matches(job, 'w', worker));
  assert.ok(!matches(job, 'owner', worker));
  for (const change of [{workerProfileCompleted:false}, {availability:'Busy'},
      {availability:'Offline'}, {skills:['Cleaner']}, {servicePoint:point(34.091)},
      {servicePoint:null}, {servicePoint:point(100)}]) {
    assert.ok(!matches(job,'w',{...worker,...change}));
  }
  assert.ok(!matches({...job,servicePoint:null},'w',worker));
  assert.ok(!matches({...job,status:'assigned'},'w',worker));
});
test('Repeated job events produce one stable alert identifier per worker', () => {
  assert.equal(nearbyId('j','w'), nearbyId('j','w'));
  assert.notEqual(nearbyId('j','w'), nearbyId('j','w2'));
});
test('Only a safe summary and opaque reference go to lock screens', () => {
  const m = messageFor('token','note','bid');
  assert.equal(m.android.notification.channelId,'labourlink_jobs');
  assert.equal(m.notification.body,'New bid received');
  assert.deepEqual(m.data,{alertId:'note'});
  assert.equal(m.webpush.notification.tag,'note');
  assert.equal(messageFor('t','id','sensitive text').notification.body,'New activity');
});