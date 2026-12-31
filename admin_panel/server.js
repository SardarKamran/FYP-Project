'use strict';
const http=require('node:http');
const fs=require('node:fs');
const path=require('node:path');
const crypto=require('node:crypto');
const {loadConfig,services,apiKey}=require('./firebase');
const {records}=require('./records');
const port=3000;
const publicFiles=new Map([
  ['/', ['public/index.html','text/html']],
  ['/app.js',['public/app.js','text/javascript']],
  ['/style.css',['public/style.css','text/css']],
  ['/chart.js',['node_modules/chart.js/dist/chart.umd.js','text/javascript']]
]);

async function signIn(auth,uid,email,password){
  const user=await auth.getUser(uid);
  if(user.disabled || !user.emailVerified || user.email?.toLowerCase()!==email.toLowerCase())return null;
  const response=await fetch('https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key='+apiKey(),{
    method:'POST',headers:{'Content-Type':'application/json'},
    body:JSON.stringify({email,password,returnSecureToken:true}),signal:AbortSignal.timeout(15000)});
  if(!response.ok)return null;
  const {idToken}=await response.json();
  const token=await auth.verifyIdToken(idToken,true);
  return token.uid===uid && token.email_verified?user.email:null;
}
async function body(req){
  let data='';
  req.setEncoding('utf8');
  for await(const chunk of req){
    data+=chunk;
    if(data.length>4096)throw Error('invalid');
  }
  try{return JSON.parse(data);}catch{throw Error('invalid');}
}

function createPanel({uid,login,check,store,origin='http://localhost:3000'}){
  let session=null;
  const attempts=[];
  const host=new URL(origin).host;
  const clear='ll_admin=; HttpOnly; SameSite=Strict; Path=/; Max-Age=0';
  return http.createServer(async(req,res)=>{
    res.setHeader('Cache-Control','no-store');
    res.setHeader('X-Content-Type-Options','nosniff');
    res.setHeader('Referrer-Policy','no-referrer');
    res.setHeader('Content-Security-Policy',"default-src 'self'; frame-ancestors 'none'; object-src 'none'; base-uri 'none'; form-action 'self'; style-src 'self' 'unsafe-inline'");
    const reply=(status,data)=>{
      res.writeHead(status,{'Content-Type':'application/json'});
      res.end(JSON.stringify(data));
    };
    try {
      if(req.headers.host!==host || (req.headers.origin && req.headers.origin!==origin) ||
         req.headers['sec-fetch-site']==='cross-site')return reply(403,{error:'Forbidden'});
      const url=new URL(req.url,origin);
      const route=url.pathname;
      if(req.method==='GET' && publicFiles.has(route)){
        const [file,type]=publicFiles.get(route);
        const bytes=fs.readFileSync(path.join(__dirname,file));
        res.writeHead(200,{'Content-Type':type+'; charset=utf-8'});
        return res.end(bytes);
      }
      if(req.method!=='POST'||req.headers.origin!==origin||
        req.headers['content-type']!=='application/json')return reply(403,{error:'Forbidden'});
      const input=await body(req);
      if(!input || typeof input!=='object')throw Error('invalid');
      if(route==='/api/login'){
        const now=Date.now();
        while(attempts.length && now-attempts[0]>60000)attempts.shift();
        if(attempts.length>=6)return reply(429,{error:'Wait a minute before trying again.'});
        attempts.push(now);
        if(typeof input.email!=='string'||typeof input.password!=='string')throw Error('invalid');
        const email=await login(input.email.trim(),input.password);
        if(!email)return reply(401,{error:'Check the verified administrator email and password.'});
        const token=crypto.randomBytes(32).toString('hex');
        session={token,email,expires:now+3600000,checked:now,started:now};
        res.setHeader('Set-Cookie','ll_admin='+token+'; HttpOnly; SameSite=Strict; Path=/; Max-Age=3600');
        return reply(200,{email});
      }
      const token=(req.headers.cookie||'').match(/(?:^|; *)ll_admin=([a-f0-9]{64})(?:;|$)/)?.[1];
      const current=session;
      if(!current||current.token!==token||current.expires<=Date.now())return reply(401,{error:'Sign in to continue.'});
      if(route==='/api/logout'){
        session=null;
        res.setHeader('Set-Cookie',clear);
        return reply(200,{ok:true});
      }
      if(route==='/api/change'||Date.now()-current.checked>60000){
        if(!await check(current)){
          session=null;
          return reply(401,{error:'Sign in again.'});
        }
        current.checked=Date.now();
      }
      if(current!==session)return reply(401,{error:'Session ended.'});
      if(route==='/api/change'){
        await store.change(input.action,input.id,uid);
        return reply(200,{ok:true});
      }
      if(route==='/api/data'){
        const snapshot=await store.snapshot(input.refresh===true);
        if(!snapshot)return reply(202,{waiting:true,email:current.email});
        return reply(200,input.revision===snapshot.revision?
          {unchanged:true,email:current.email}:{...snapshot,email:current.email});
      }
      return reply(404,{error:'Unknown action.'});
    }catch(e){
      if(['invalid','self','conflict'].includes(e.message))return reply(409,{error:'Change unavailable. Refresh the record and try again.'});
      console.error('Admin request failed',e.code||e.name);
      reply(503,{error:'Firebase could not complete the request. Refresh and check the server window.'});
    }
  });
}

async function start(){
  const config=loadConfig();
  if(!config.uid)throw Error('Run node setup.js first.');
  const {uid}=config;
  const {db,auth}=services(config);
  const user=await auth.getUser(uid);
  if(user.disabled||!user.emailVerified)throw Error('Admin account unavailable.');
  apiKey();
  const panel=createPanel({uid,store:records({auth,db},uid),
    login:(email,password)=>signIn(auth,uid,email,password),
    check:async s=>{
      const account=await auth.getUser(uid);
      return account.emailVerified && !account.disabled && account.email===s.email &&
        Date.parse(account.tokensValidAfterTime||'1970-01-01')<=s.started;
    }});
  panel.on('error',e=>{console.error(e.code==='EADDRINUSE'?'Port 3000 is already in use. Check your running dashboard.':e.code);process.exit(1);});
  panel.listen(port,'127.0.0.1',()=>{
    console.log('LabourLink Admin ready at http://localhost:3000. Keep this window open. Ctrl+C stops it.');
    if(process.argv.includes('--open') && process.platform==='win32'){
      require('node:child_process').spawn('explorer.exe',['http://localhost:3000'],{stdio:'ignore',detached:true}).unref();
    }
  });
}
if(require.main===module)start().catch(e=>{console.error('Startup failed:',e.code||e.message);process.exitCode=1;});
module.exports={createPanel,signIn};
