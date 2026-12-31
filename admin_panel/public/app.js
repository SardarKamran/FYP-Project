'use strict';
const $ = id=>document.getElementById(id);
const create=(tag,label,cls)=>{
  const el=document.createElement(tag);
  if(label!==undefined) el.textContent=label;
  if(cls) el.className=cls;
  return el;
};
const roles=u=>[u.customer&&'Customer',u.worker&&'Worker',u.admin&&'Admin'].filter(Boolean).join(', ')||'Unassigned';
const date=t=>t?new Date(t).toLocaleDateString('en-GB',{day:'numeric',month:'short',year:'numeric'}):'—';
const money=n=>n!=null&&n!==''&&Number.isFinite(Number(n))?'PKR '+Number(n).toLocaleString('en-PK'):'—';
const title=s=>s?s[0].toUpperCase()+s.slice(1):'—';
const icons={
  Overview:'M3 3h7v7H3z M14 3h7v7h-7z M3 14h7v7H3z M14 14h7v7h-7z',
  Accounts:'M3 21v-2q0-5 7-5t7 5v2 M10 3a4 4 0 1 0 .01 0 M20 9v6 M17 12h6',
  Customers:'M9 3a4 4 0 1 0 .01 0 M2 21v-2q0-5 7-5t7 5v2 M16 4q6 3 0 7 M18 15q4 1 4 6',
  Workers:'M2 14h20 M4 14q0-8 8-8t8 8 M10 10V4h4v6 M6 17q6 9 12 0',
  Jobs:'M3 7h18v14H3z M8 7V3h8v4 M3 12q9 4 18 0 M12 12v4',
  Bids:'M3 4h10l9 9-9 9-10-10z M8 8h.1',
  Reports:'M5 21V3m0 1h14l-3 5 3 5H5',
  Reviews:'M12 2l3 7 7 .5-5.5 5 1.5 7-6-4-6 4 1.5-7-5.5-5L9 9z',
  Analytics:'M3 3v18h18 M7 17v-5 M12 17V5 M17 17V9',
  Settings:'M3 7h6 M13 7h8 M3 17h10 M17 17h4 M9 5h4v4H9z M13 15h4v4h-4z'
};
let data=null,section='Overview',page=0,chart=null,loading=false,logged=false,timer,active=[],generation=0;
const overview=()=>section==='Overview'||section==='Analytics';
const size=10;
const columns={
  Accounts:['Name','Email','Roles','Status','Joined'],
  Customers:['Name','Email','Jobs','Status','Joined'],
  Workers:['Name','Skills','Service area','Availability','Status'],
  Jobs:['Service','Customer','Worker','Budget','Status','Posted'],
  Bids:['Service','Worker','Customer','Offer','Status','Submitted'],
  Reports:['Service','Reported account','Reported by','Reason','Status','Submitted'],
  Reviews:['Service','Worker','Rating','Status','Submitted'],
  Overview:['Activity','Details','Status','Date'],
  Analytics:['Service','Jobs','Completed','Cancelled','Bids','Completion'],
  Settings:['Setting','Value']
};
async function api(path,input={}){
  const response=await fetch('/api/'+path,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(input)});
  const json=await response.json();
  if(response.status===401 && path!=='login')signedOut();
  if(!response.ok)throw Error(json.error);
  return json;
}
function signedOut(){
  logged=false;generation++;clearTimeout(timer);data=null;active=[];
  $('panel').hidden=true;$('login').hidden=false;$('password').value='';
  $('detail').close();$('content').replaceChildren();$('who').textContent='';
  for(const id of ['rows','metrics','trades'])$(id).replaceChildren();
  chart?.destroy();chart=null;
  section='Overview';page=0;$('search').value='';$('filter').replaceChildren();
}
async function sync(refresh=false){
  if(loading)return;
  const ticket=generation;
  loading=true;clearTimeout(timer);
  try{
    const result=await api('data',{revision:data?.revision,refresh});
    if(ticket!==generation)return;
    logged=true;$('login').hidden=true;$('panel').hidden=false;
    $('who').textContent=result.email;
    if(!result.waiting&&!result.unchanged){data=result;render();}
    $('sync').className=result.waiting?'':'live';
    $('sync').textContent=result.waiting?'Connecting…':'Updated '+new Date().toLocaleTimeString();
    $('warning').textContent=result.waiting?'Loading records…':'';
  }catch(e){
    $('sync').className='';$('sync').textContent='Disconnected';
    if(logged)$('warning').textContent=e.message;
    else if(ticket===generation)$('error').textContent=e.message;
  }finally{
    loading=false;
    if(logged)timer=setTimeout(sync,document.hidden?20000:5000);
  }
}
function go(key){
  section=key;page=0;$('search').value='';$('filter').replaceChildren();render();window.scrollTo(0,0);
}
function summary(){
  const {users,jobs,bids,reviews}=data;
  const completed=jobs.filter(j=>j.status==='completed').length;
  const count=status=>jobs.filter(j=>j.status===status).length;
  const cards=section==='Analytics'?
    [['Completed',completed,'Jobs','Jobs'],['Cancelled',count('cancelled'),'Jobs','Jobs'],
     ['Offers per job',jobs.length?(bids.length/jobs.length).toFixed(1):'—','All requests','Bids'],
     ['Published reviews',reviews.filter(r=>!r.hidden).length,'Customer feedback','Reviews']]:
    [['Customers',users.filter(u=>u.customer).length,users.length+' total accounts','Customers'],
     ['Workers',users.filter(u=>u.worker).length,users.filter(u=>u.worker&&u.status==='Active'&&u.availability==='Available').length+' available','Workers'],
     ['Jobs',jobs.length,count('open')+' open · '+count('assigned')+' assigned','Jobs'],
     ['Completed',completed,count('cancelled')+' cancelled','Jobs']];
  $('metrics').replaceChildren();
  for(const [label,value,sub,key] of cards){
    const button=create('button',label+'  ↗');
    button.append(create('strong',value),create('small',sub));
    button.onclick=()=>{go(key);if(['Completed','Cancelled'].includes(label)){$('filter').value=label;table();}};
    $('metrics').append(button);
  }
  const days=Array.from({length:14},(_,i)=>{const d=new Date();d.setDate(d.getDate()-13+i);return d;});
  const labels=days.map(d=>d.toLocaleDateString('en-GB',{month:'short',day:'numeric'}));
  const values=days.map(d=>jobs.filter(j=>new Date(j.at).toDateString()===d.toDateString()).length);
  chart?.destroy();
  chart=new Chart($('trend'),{type:'line',data:{labels,datasets:[{label:'Jobs',data:values,fill:true,
    backgroundColor:'#137a6815',borderColor:'#127662',pointBackgroundColor:'#127662',borderWidth:2.5,tension:.22}]},
    options:{animation:false,responsive:true,maintainAspectRatio:false,plugins:{legend:{display:false}},
      scales:{y:{beginAtZero:true,suggestedMax:3,ticks:{precision:0}},x:{grid:{display:false},ticks:{maxTicksLimit:5,maxRotation:0}}}}});
  const stats=services();
  $('trades').replaceChildren();
  if(!stats.length)$('trades').append(create('p','No jobs posted yet.'));
  for(const row of stats.slice(0,5)){
    const bar=create('div',undefined,'bar'),label=create('div'),meter=create('progress');
    label.append(create('span',row.service),create('b',row.total));
    meter.max=jobs.length;meter.value=row.total;bar.append(label,meter);$('trades').append(bar);
  }
}
function services(){
  const map=new Map();
  for(const j of data.jobs){
    const key=j.service||'Unspecified';
    const item=map.get(key)||{service:key,total:0,done:0,cancelled:0,bids:0};
    item.total++;item.done+=Number(j.status==='completed');item.cancelled+=Number(j.status==='cancelled');
    map.set(key,item);
  }
  for(const b of data.bids){const row=map.get(b.service);if(row)row.bids++;}
  return [...map.values()].sort((a,b)=>b.total-a.total);
}
function rows(){
  const {users,jobs,bids,reviews,email}=data;
  const entries=[];
  function add(kind,r,cells,status){entries.push({kind,r,cells,status});}
  if(section==='Settings'){
    return [['Signed in as',email],['Access','Verified administrator · this PC'],['Firebase project','labourapp-e581f'],
      ['Session','One hour · sign in again after restart'],['Refresh','Records every 5 seconds · account status every minute'],
      ['Data visibility','Private chats, passwords and device tokens are excluded.']].map(cells=>({cells}));
  }
  if(section==='Analytics')return services().map(r=>({cells:[r.service,r.total,r.done,r.cancelled,r.bids,Math.round(r.done/r.total*100)+'%']}));
  if(['Customers','Workers','Accounts'].includes(section)){
    const counts=new Map();
    for(const j of jobs)counts.set(j.customerId,1+(counts.get(j.customerId)||0));
    for(const u of users){
      if(section==='Customers'&&!u.customer || section==='Workers'&&!u.worker)continue;
      const label=u.name||u.email||'Unnamed account';
      add('Account',u,section==='Workers'?[label,u.skills.join(', '),u.city,u.availability,u.status]:
        [label,u.email,section==='Customers'?counts.get(u.id)||0:roles(u),u.status,date(u.at)],u.status);
    }
  }
  if(section==='Jobs'||overview())for(const j of jobs)add('Job',j,[j.service,j.customer,j.worker,money(j.budget),title(j.status),date(j.at)],title(j.status));
  if(section==='Bids'||overview())for(const b of bids)add('Bid',b,[b.service,b.worker,b.customer,money(b.amount),title(b.status),date(b.at)],title(b.status));
  if(section==='Reports')for(const r of data.reports||[]){
    add('Report',r,[r.service,r.target+' · '+r.role,r.reporter,r.reason,title(r.status),date(r.at)],title(r.status));
  }
  if(section==='Reviews'||overview())for(const r of reviews){
    const status=r.hidden?'Hidden':'Published';
    add('Review',r,[r.service,r.worker,r.stars+' / 5',status,date(r.at)],status);
  }
  entries.sort((a,b)=>b.r.at-a.r.at);
  if(section==='Overview')return entries.slice(0,6).map(a=>({...a,cells:[a.kind,a.r.service+' · '+(a.kind==='Bid'?a.r.worker:a.r.customer),a.status,date(a.r.at)]}));
  return entries;
}
function render(){
  $('title').textContent=section;
  for(const el of $('tabs').children)el.setAttribute('aria-current',el.dataset.tab===section?'page':'false');
  if(!data)return;
  $('overview').hidden=!overview();
  if(overview())summary();
  $('caption').textContent=({Overview:'Recent activity',Analytics:'Service performance',Settings:'Session & access'})[section]||section+' directory';
  $('filters').hidden=overview()||section==='Settings';
  const all=rows(),old=$('filter').value;
  $('filter').replaceChildren(new Option('All statuses',''));
  for(const s of new Set(all.map(a=>a.status).filter(Boolean)))$('filter').add(new Option(s,s));
  $('filter').value=[...$('filter').options].some(o=>o.value===old)?old:'';
  table(all);
}
function table(all=rows()){
  const search=$('search').value.trim().toLowerCase();
  active=all.filter(a=>(!$('filter').value||a.status===$('filter').value)&&
    [...a.cells,a.r?.id,a.r?.jobId,a.r?.email,a.r?.comment].join(' ').toLowerCase().includes(search));
  const clickable=!['Analytics','Settings'].includes(section);
  const head=create('tr');
  for(const col of columns[section])head.append(create('th',col));
  if(clickable)head.append(create('th',''));
  $('head').replaceChildren(head);$('rows').replaceChildren();
  page=Math.min(page,Math.max(0,Math.ceil(active.length/size)-1));
  for(const entry of active.slice(page*size,page*size+size)){
    const tr=create('tr');
    for(const value of entry.cells){
      const cell=create('td');
      if(value&&value===entry.status){
        const tone=['Active','Published','Completed','Accepted'].includes(value)?'good':
          ['Suspended','Cancelled','Rejected','Hidden'].includes(value)?'bad':'';
        cell.append(create('span',value,'tag '+tone));
      }else cell.textContent=value==null||value===''?'—':value;
      tr.append(cell);
    }
    if(clickable){
      tr.dataset.row=entry.r.id;
      const cell=create('td');cell.append(create('button','View'));tr.append(cell);tr.onclick=()=>details(entry);
    }
    $('rows').append(tr);
  }
  $('range').textContent=active.length?(page*size+1)+'–'+Math.min((page+1)*size,active.length)+' of '+active.length:'No matching records';
  $('pages').hidden=active.length<=size;$('previous').disabled=!page;$('next').disabled=(page+1)*size>=active.length;
}

function details({kind,r,status}){
  const modal=$('detail'),content=$('content');
  const info=kind==='Account'?{Name:r.name,Email:r.email,Roles:roles(r),Status:status,Joined:date(r.at),
      ...(r.worker?{Skills:r.skills.join(', '),Area:r.city,Experience:r.experience,Availability:r.availability}:{}),
      'Confirmed reports':(data.reports||[]).filter(x=>x.targetId===r.id&&x.status==='confirmed').length,
      'Customer jobs':data.jobs.filter(j=>j.customerId===r.id).length,
      'Jobs completed':data.jobs.filter(j=>j.workerId===r.id&&j.status==='completed').length}:
    kind==='Report'?{Reason:r.reason,Details:r.details,Service:r.service,Description:r.description,
      'Reported account':r.target,Role:r.role,'Account ID':r.targetId,'Reported by':r.reporter,'Job ID':r.jobId,
      Status:status,Submitted:date(r.at),Reviewed:r.reviewedAt?date(r.reviewedAt):'Pending'}:
    kind==='Job'?{Service:r.service,Description:r.description,Area:r.city,Schedule:r.time,Customer:r.customer,
        Worker:r.worker,Budget:money(r.budget),Agreed:money(r.price),Status:status,Posted:date(r.at),
        Bids:data.bids.filter(b=>b.jobId===r.id).length}:
    kind==='Bid'?{Service:r.service,Customer:r.customer,Worker:r.worker,Amount:money(r.amount),Status:status,Submitted:date(r.at),'Job ID':r.jobId}:
    {Service:r.service,Customer:r.customer,Worker:r.worker,Rating:r.stars+' / 5',Comment:r.comment,Status:status,Submitted:date(r.at)};
  const list=create('dl');
  for(const [key,value] of Object.entries({...info,ID:r.id})){
    list.append(create('dt',key),create('dd',value===''||value==null?'—':value));
  }
  content.replaceChildren(create('h2',kind+' details'),list);
  if(kind==='Report'){
    const target=data.users.find(u=>u.id===r.targetId);
    if(target){
      const open=create('button','Review '+r.role+' · '+target.status);
      open.onclick=()=>details({kind:'Account',r:target,status:target.status});
      content.append(open);
    }
    if(r.status==='open'){
      const row=create('div',undefined,'row');
      for(const [action,label] of [['confirmReport','Confirm abuse'],['dismissReport','Dismiss']]){
        const btn=create('button',label);
        btn.onclick=async()=>{
          if(!window.confirm(label+'? This records your decision. Account suspension is separate.'))return;
          for(const el of row.children)el.disabled=true;
          try{await api('change',{id:r.id,action});modal.close();await sync(true);}
          catch(e){content.append(create('p',e.message));for(const el of row.children)el.disabled=false;}
        };
        row.append(btn);
      }
      content.append(row);
    }
  }
  const action=kind==='Review'?(r.hidden?'restore':'hide'):
    kind==='Account'&&!r.admin&&status!=='No login'?(status==='Suspended'?'reactivate':'suspend'):null;
  if(action){
    const label={hide:'Hide review',restore:'Restore review',suspend:'Suspend account',reactivate:'Reactivate account'}[action];
    const type=['hide','suspend'].includes(action)?'danger':'primary';
    const button=create('button',label,type);
    content.append(button);
    button.onclick=()=>{
      button.remove();
      const warning=create('p',{
        hide:'This removes the review from public ratings. You can restore it later.',
        restore:'The review will contribute to public ratings again.',
        suspend:'This blocks sign-in and revokes refresh tokens. Existing sessions may remain valid until their ID tokens expire. The profile and job history are retained.',
        reactivate:'This allows the user to sign in again.'
      }[action]);
      const confirm=create('button','Confirm · '+label,type),cancel=create('button','Cancel');
      cancel.onclick=()=>details({kind,r,status});
      const actions=create('div',undefined,'row');actions.append(cancel,confirm);
      content.append(warning,actions);
      confirm.onclick=async()=>{
        confirm.disabled=cancel.disabled=true;
        try{
          await api('change',{id:r.id,action});
          modal.close();
          await sync(true);
        }catch(e){warning.textContent=e.message;cancel.disabled=false;}
      };
    };
  }else if(r.admin)content.append(create('p','Administrator · self-suspension is disabled.'));
  if(!modal.open)modal.showModal();
}
for(const el of document.querySelectorAll('.logo'))el.append($('brand').content.cloneNode(true));
for(const [key,path] of Object.entries(icons)){
  const button=create('button');
  button.dataset.tab=key;
  // Icons come exclusively from the static path table above.
  button.innerHTML='<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="'+path+'"/></svg>';
  button.append(document.createTextNode(key));
  button.onclick=()=>go(key);
  $('tabs').append(button);
}
$('signin').onsubmit=async e=>{
  e.preventDefault();
  const button=e.target.querySelector('button');
  button.disabled=true;$('error').textContent='';
  try{
    await api('login',{email:$('email').value,password:$('password').value});
    await sync(true);
  }catch(err){$('error').textContent=err.message;}
  finally{button.disabled=false;$('password').value='';}
};
$('close').onclick=()=>$('detail').close();
$('logout').onclick=async()=>{
  try{await api('logout');signedOut();}
  catch(e){$('warning').textContent='Could not sign out. Stop the server to end the session.';}
};
$('refresh').onclick=()=>sync(true);
$('search').oninput=$('filter').onchange=()=>{page=0;table();};
$('previous').onclick=()=>{page--;table();};
$('next').onclick=()=>{page++;table();};
sync();
