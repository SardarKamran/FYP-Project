'use strict';
// Read-only connection check. Never print account details or document contents.
const {loadConfig,services,apiKey}=require('./firebase');
const {records}=require('./records');
const {setTimeout:sleep}=require('node:timers/promises');
async function main(){
  const config=loadConfig();
  if(!config.uid || !apiKey())throw Error('Missing configuration');
  const servicesForAdmin=services(config);
  const store=records(servicesForAdmin,config.uid);
  try{
    for(let i=0;i<30;i++){
      const snap=await store.snapshot();
      if(snap){
        const admin=snap.users.find(u=>u.admin);
        if(!admin || admin.status!=='Active')throw Error('Administrator not available');
        console.log('Administrator verified. Live record counts:',
          JSON.stringify({accounts:snap.users.length,workers:snap.users.filter(x=>x.worker).length,
          customers:snap.users.filter(x=>x.customer).length,jobs:snap.jobs.length,
          bids:snap.bids.length,reviews:snap.reviews.length}));
        return;
      }
      await sleep(1000);
    }
    throw Error('Timed out waiting for Firestore');
  }finally{store.close();await servicesForAdmin.db.terminate();}
}
main().catch(e=>{console.error(e.code||e.message);process.exitCode=1;});
