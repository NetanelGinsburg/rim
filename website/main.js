{
const $=id=>document.getElementById(id), clamp=(v,a=0,b=1)=>Math.min(b,Math.max(a,v)), lerp=(a,b,t)=>a+(b-a)*t;
const calm=matchMedia('(prefers-reduced-motion: reduce)').matches;

// ---- Icons (24 × 24, drawn as lines) ----
const I={left:'M15 5l-7 7 7 7',right:'M9 5l7 7-7 7',back:'M19 12H5M11 6l-6 6 6 6',fwd:'M5 12h14M13 6l6 6-6 6',
minus:'M16 16l5 5M7 10h6M10 3a7 7 0 100 14 7 7 0 000-14z',zplus:'M16 16l5 5M7 10h6M10 7v6M10 3a7 7 0 100 14 7 7 0 000-14z',
rew:'M12 6l-8 6 8 6zM21 6l-8 6 8 6z',skip:'M12 6l8 6-8 6zM3 6l8 6-8 6z',undo:'M8 5L4 9l4 4M4 9h10a5 5 0 010 10h-3',redo:'M16 5l4 4-4 4M20 9H10a5 5 0 000 10h3',
plus:'M12 5v14M5 12h14',x:'M6 6l12 12M18 6L6 18',again:'M5 5v5h5M5.5 10a7.5 7.5 0 11-1 5',link:'M10 14a4 4 0 006 0l3-3a4 4 0 00-6-6l-1 1M14 10a4 4 0 00-6 0l-3 3a4 4 0 006 6l1-1',
check:'M5 13l4 4L19 7',bell:'M6 17V11a6 6 0 0112 0v6l2 1H4zM10 21h4',cam:'M4 8h4l2-3h4l2 3h4v11H4zM12 10a3 3 0 100 6 3 3 0 000-6z',stop:'M12 3a9 9 0 100 18 9 9 0 000-18zM9 9h6v6H9z',
flat:'M12 4v11M7 10l5 5 5-5M4 20h16',grid:'M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h6v6h-6z',layers:'M12 4l8 4-8 4-8-4zM4 12l8 4 8-4M4 16l8 4 8-4',print:'M7 8V4h10v4M7 17H4V8h16v9h-3M7 14h10v6H7z',
find:'M16 16l5 5M10 3a7 7 0 100 14 7 7 0 000-14z',dotmail:'M20 9v10H4V6h11M4 7l8 6 4-3M19 3a2 2 0 100 4 2 2 0 000-4z',photo:'M4 5h16v14H4zM4 16l5-5 4 4 3-3 4 4M15 8h.1',down:'M12 5v14M6 13l6 6 6-6',up:'M12 19V5M6 11l6-6 6 6'};
const ic=n=>`<span class="ic"><svg viewBox="0 0 24 24"><path d="${I[n]}"/></svg></span>`;

// ---- Rim's real starting pads (Sources/RimCore/StandardPads.swift) ----
const E={video:['rew','skip','Rewind','Skip ahead'],zoom:['minus','zplus','Zoom out','Zoom in'],pages:['back','fwd','Back','Forward'],undo:['undo','redo','Undo','Redo'],
chats:['left','right','Previous chat','Next chat'],layers:['down','up','Layer down','Layer up'],apps:['left','right','Previous app','Next app']};
const P={
browser:{name:'Browser',left:'pages',right:'zoom',bottom:'video',top:[['New tab','plus'],['Close tab','x'],['Reopen tab','again'],['Copy link','link']]},
claude:{name:'Claude',left:'undo',right:'zoom',bottom:'chats',top:[['Approve','check'],['Next waiting','bell'],['Screenshot','cam'],['Stop','stop']]},
bambu:{name:'Bambu Studio',left:'undo',right:'layers',bottom:'apps',top:[['Lay flat','flat'],['Arrange','grid'],['Slice','layers'],['Print','print']]},
whatsapp:{name:'WhatsApp',left:'undo',right:'zoom',bottom:'chats',top:[['Search','find'],['Mark unread','dotmail'],['Send photo','photo'],['Snap & paste','cam']]}};
const ORDER=Object.keys(P);
const CH={claude:[['Trip budget','The total is ready. Can I save it to your sheet?'],['Fix the blog','I found the broken link. Want me to change it?'],['Recipe ideas','Here are three dinners that use the leftover rice.'],['History essay','Your second paragraph is the strongest. Lead with it.']],
whatsapp:[['Climbing group','Who’s bringing the rope tomorrow?'],['Mom','Call me when you’re home'],['Dana','The photos came out great'],['Bike shop','Your bike is ready to pick up']]};
const DRAFT=['Yes,','that','works.','See','you','at','eight'], ZOOMS=[.8,.9,1,1.1,1.25,1.5,1.75,2];

// ---- What the pretend MacBook is showing ----
const RUNS={square:'Screenshot',heart:'Type ❤️',triangle:'Screen recording',z:'Turn off display'},GLYPH={};
const fresh=()=>({count:0,ran:-1,drawn:'',app:'browser',key:false,fx:80,fy:50,on:false,mode:null,from:null,n:1,ink:null,btn:-1,video:14,zoom:2,page:1,tabs:1,tab:0,copied:false,undo:7,chat:0,unread:[1,3],mine:'',search:false,layer:24,flat:true,mid:true,sliced:true,status:'',shot:false,rec:false,dark:false,heart:false,read:true,closed:true,closing:0});
let s=fresh(),raised=false;

const cache={};const put=(id,html)=>{if(cache[id]!==html){cache[id]=html;$(id).innerHTML=html}};
const flag=(id,on)=>$(id).classList.toggle('on',!!on);
const marks='<i></i>'.repeat(9);

$('vase').innerHTML=Array.from({length:24},(_,i)=>{const t=i/23,r=27+15*Math.sin(t*Math.PI*1.25+.25);return `<ellipse cx="185" cy="${156-i*5}" rx="${r.toFixed(1)}" ry="6" fill="${i%2?'#3d86ff':'#2c74ec'}"/>`}).join('');

function draw(){
  const p=P[s.app];
  flag('cmd',s.key||raised);flag('tp',s.key||raised);
  put('zt',p.top.map(([l,i],k)=>`<span class="${s.mode==='top'&&s.btn===k?'on':''}">${ic(i)}<em>${l}</em></span>`).join(''));
  put('zl',ic(E[p.left][1])+marks+ic(E[p.left][0]));put('zr',ic(E[p.right][1])+marks+ic(E[p.right][0]));put('zb',ic(E[p.bottom][0])+marks+ic(E[p.bottom][1]));
  flag('finger',s.on);$('finger').setAttribute('transform',`translate(${s.fx.toFixed(1)} ${s.fy.toFixed(1)})`);
  const edge=['left','right','bottom'].includes(s.mode);
  $('trail').setAttribute('d',s.ink&&s.ink.length>1?'M'+s.ink.map(q=>q[0].toFixed(1)+' '+q[1].toFixed(1)).join('L'):edge&&s.on&&s.from?`M${s.from[0]} ${s.from[1]}L${s.fx} ${s.fy}`:'');
  $('appname').textContent=P[s.app].name;for(const e of $('dock').children)e.classList.toggle('on',e.dataset.a===s.app);
  // notch
  const kind=edge&&s.key?p[s.mode]:'',v=kind?(kind==='apps'?'apps':'steps'):s.mode==='top'&&s.key||s.ran>=0?'btns':s.mode==='draw'&&s.ink?'drawing':s.drawn?'drawn':'';
  if(v==='steps'){const e=E[kind];put('si',ic(e[s.n<0?0:1]));put('st',s.n<0?e[2]:e[3]);put('sc',s.count>0?'+'+s.count:s.count<0?'−'+-s.count:'');$('strip').style.transform=`translateX(${-s.count*20}px)`}
  if(v==='btns')put('v-btns',p.top.map(([l,i],k)=>`<div class="${s.btn===k||s.ran===k?'on':''}">${ic(s.ran===k?'check':i)}${l}</div>`).join(''));
  if(v==='apps'){const n=s.next??ORDER.indexOf(s.app);put('ai',ORDER.map((a,k)=>`<span class="${k===n?'on':''}">${$('dock').children[k].outerHTML}</span>`).join(''));put('an',P[ORDER[n]].name)}
  if(v==='drawing')$('live').setAttribute('d','M'+s.ink.map(q=>q[0].toFixed(1)+' '+q[1].toFixed(1)).join('L'));
  if(v==='drawn')put('v-drawn',SH[s.drawn]?`<svg viewBox="0 0 100 100"><path d="${GLYPH[s.drawn]}"/></svg><b>${RUNS[s.drawn]}</b>`:'<b>No shape like that</b>');
  const isle=$('isle');if(isle.dataset.v!==v){isle.dataset.v=v;isle.classList.toggle('open',!!v);for(const x of['steps','btns','apps','drawing','drawn'])flag('v-'+x,x===v)}
  // apps
  $('browser').hidden=s.app!=='browser';$('chat').hidden=!CH[s.app];$('slicer').hidden=s.app!=='bambu';
  if(s.app==='browser'){
    put('tabs',Array.from({length:s.tabs},(_,i)=>`<span class="${i===s.tab?'on':''}">${i===1&&s.read?'Why rockets drop their engines':i?'New tab':'Rocket launch'}</span>`).join(''));
    const c=s.closing,going=$('tabs').lastChild;going.style.cssText=c?`flex-basis:${24*(1-c)}cqw;padding-inline:${1.4*(1-c)}cqw;opacity:${1-c}`:'';for(const e of[$('read'),$('blank')])e.style.cssText=c&&s.tabs===2?`opacity:${1-c};transform:translateY(${c*5}%) scale(${1-c*.06})`:'';
    put('url',c>.5&&s.tabs===2?'space.example/launch':s.tab===1&&s.read?'space.example/stages':s.tab?'Search or type an address':['space.example','space.example/launch','space.example/next'][s.page]);flag('copied',s.copied);
    const pg=$('view').children;for(let i=0;i<3;i++)pg[i].style.transform=`translateX(${(i-s.page)*101}%)`;const rd=s.tab===1&&s.read;$('blank').hidden=!s.tab||rd;$('read').hidden=!rd;
    $('zoom').style.transform=`scale(${rd?1:ZOOMS[s.zoom]})`;$('text').style.transform=`scale(${ZOOMS[s.zoom]})`;$('text').style.width=`${100/ZOOMS[s.zoom]}%`;
    const t=s.video/48;film(s.video);
    $('played').style.transform=`scaleX(${t})`;const sec=s.video*5;put('time',`${Math.floor(sec/60)}:${String(sec%60).padStart(2,'0')} / 4:00`);
    put('comment',s.heart?'❤️':'Add a comment');
  }else if(CH[s.app]){
    const c=CH[s.app];put('chats',(s.search?'<li>Search…</li>':'')+c.map((x,i)=>`<li class="${i===s.chat?'on':''}">${x[0]}${s.unread.includes(i)&&(i!==s.chat||s.search==='u')?'<b></b>':''}</li>`).join(''));
    put('who',c[s.chat][0]);put('msg',c[s.chat][1]);put('mine',s.mine);put('draft',DRAFT.slice(0,s.undo).join(' ')+(s.heart?' ❤️':''));
    $('chat').querySelector('.talk').style.fontSize=`${ZOOMS[s.zoom]}em`;
  }else{
    put('layer',s.status||`Layer ${s.layer} of 24`);[...$('vase').children].forEach((e,i)=>e.style.opacity=i<s.layer?1:.09);
    $('vase').style.cssText=`transition:transform 300ms cubic-bezier(.77,0,.175,1);transform-origin:185px 156px;transform:translateX(${(s.undo-7)*8+(s.mid?0:40)}px) rotate(${s.flat?0:14}deg)`;
  }
  flag('thumb',s.shot);flag('rec',s.rec);flag('dark',s.dark);
  
}
// ---- The rocket video: 49 pictures in one file ----
const reel=new Image();let shown=-1,reelOK=false;reel.onload=()=>{reelOK=true;shown=-1;draw()};reel.src='film.webp';
const cell=(c,n,w,h)=>c.drawImage(reel,n%7*reel.width/7,Math.floor(n/7)*reel.height/7,reel.width/7,reel.height/7,0,0,w,h);
function film(n){if(!reelOK||n===shown)return;shown=n;cell($('film').getContext('2d'),n,640,360);cell($('snap').getContext('2d'),n,320,180)}
document.querySelectorAll('[data-v]').forEach(e=>{const n=+e.dataset.v;e.style.backgroundPosition=`${n%7/6*100}% ${Math.floor(n/7)/6*100}%`});
const DOCK=[['#2f7df6','find','browser'],['#d97757','bell','claude'],['#1f9d55','layers','bambu'],['#2fb457','dotmail','whatsapp'],['#8a63d2','photo'],['#e0a021','cam'],['#6b7280','grid']];
$('dock').innerHTML=DOCK.map(([c,i,a])=>`<div data-a="${a||''}" style="background:${c}"><svg viewBox="0 0 24 24"><path d="${I[i]}"/></svg></div>`).join('');
const flash=()=>{if(!calm)$('flash').animate([{opacity:.9},{opacity:0}],{duration:320,easing:'cubic-bezier(.23,1,.32,1)'})};

// ---- One step along an edge ----
function step(kind,d){
  s.count+=d;
  if(kind==='video')s.video=clamp(s.video+d,0,48);
  if(kind==='zoom'){s.zoom=clamp(s.zoom+d,0,7);}
  if(kind==='pages')s.page=clamp(s.page+d,0,2);
  if(kind==='undo')s.undo=clamp(s.undo+d,0,7);
  if(kind==='chats')s.chat=clamp(s.chat+d,0,3);
  if(kind==='layers')s.layer=clamp(s.layer+d,1,24);
  if(kind==='apps'){s.next=((s.next??ORDER.indexOf(s.app))+d+4)%4}
  s.n=d;if(mine){coach(0);navigator.vibrate?.(8)}
}
// the tab shrinks away and the page behind it comes through
const shut=()=>{s.closing=0;if(s.tabs>1){s.tabs--;s.closed=true;s.tab=s.tabs-1}},ease=t=>t*t*(3-2*t);
function closeTab(){if(s.tabs<2)return;if(calm)return shut();const me=s,t0=performance.now();const f=now=>{if(s!==me||!me.closing)return;const t=clamp((now-t0)/750);if(t>=1)shut();else{s.closing=Math.max(.001,ease(t));requestAnimationFrame(f)}draw()};s.closing=.001;requestAnimationFrame(f)}
function press(k){if(s.closing)shut();
  const l=P[s.app].top[k]?.[0];
  const photo='Photo sent';
  ({'New tab'(){if(s.tabs===1)s.read=false;if(s.tabs<4)s.tabs++;s.tab=s.tabs-1;s.zoom=2},'Close tab':closeTab,'Reopen tab'(){if(s.closed&&s.tabs<4){if(s.tabs===1)s.read=true;s.zoom=2;s.tabs++;s.tab=s.tabs-1;s.closed=false}},'Copy link'(){s.copied=true},
  Approve(){s.mine='Approved'},'Next waiting'(){s.chat=s.unread.find(i=>i>s.chat)??s.unread[0]??s.chat;s.unread=s.unread.filter(i=>i!==s.chat)},Screenshot(){s.shot=true;flash()},Stop(){s.mine='Stopped'},
  'Lay flat'(){s.flat=true},Arrange(){s.mid=true;s.undo=7},Slice(){s.layer=24;s.status='Sliced, 24 layers'},Print(){s.status='Sent to the printer'},
  Search(){s.search=true},'Mark unread'(){s.unread=[...new Set([...s.unread,s.chat])];s.search='u'},'Send photo'(){s.mine=photo},'Snap & paste'(){flash();s.mine='Screenshot added'}})[l]?.();
}
const SPACE={video:3,zoom:9,pages:22,undo:8,chats:20,layers:3,apps:22};

// ---- Shapes: compare a drawing with four outlines ----
const heart=Array.from({length:40},(_,i)=>{const t=i/39*2*Math.PI;return[16*Math.sin(t)**3,-(13*Math.cos(t)-5*Math.cos(2*t)-2*Math.cos(3*t)-Math.cos(4*t))]});
const SH={square:[[0,0],[1,0],[1,1],[0,1],[0,0]],triangle:[[.5,0],[1,1],[0,1],[.5,0]],heart,z:[[0,0],[1,0],[0,1],[1,1]]};
const N=48;
for(const k in SH){const f=SH[k],xs=f.map(p=>p[0]),ys=f.map(p=>p[1]),x=Math.min(...xs),y=Math.min(...ys),w=Math.max(...xs)-x,h=Math.max(...ys)-y;GLYPH[k]='M'+f.map(p=>`${(12+(p[0]-x)/w*76).toFixed(1)} ${(12+(p[1]-y)/h*76).toFixed(1)}`).join('L')}
function even(pts,raw){const L=pts.slice(1).reduce((t,p,i)=>t+Math.hypot(p[0]-pts[i][0],p[1]-pts[i][1]),0)/(N-1);const out=[pts[0]];let acc=0,prev=pts[0];
  for(let i=1;i<pts.length;){const q=pts[i],d=Math.hypot(q[0]-prev[0],q[1]-prev[1]);if(acc+d>=L&&d>0){const t=(L-acc)/d;prev=[lerp(prev[0],q[0],t),lerp(prev[1],q[1],t)];out.push(prev);acc=0;if(out.length>=N)break}else{acc+=d;prev=q;i++}}
  while(out.length<N)out.push(pts.at(-1));if(raw)return out;const xs=out.map(p=>p[0]),ys=out.map(p=>p[1]),x0=Math.min(...xs),y0=Math.min(...ys),w=Math.max(...xs)-x0||1,h=Math.max(...ys)-y0||1;return out.map(p=>[(p[0]-x0)/w,(p[1]-y0)/h])}
function name(pts){
  const xs=pts.map(p=>p[0]),ys=pts.map(p=>p[1]),w=Math.max(...xs)-Math.min(...xs),h=Math.max(...ys)-Math.min(...ys);if(w<14||h<14)return null;
  const a=even(pts);let best=[.17,null];
  for(const k in SH){const b=even(SH[k]);for(const c of[b,[...b].reverse()])for(let o=0;o<(k==='z'?1:N);o+=2){let d=0;for(let i=0;i<N;i++){const q=c[(i+o)%N];d+=Math.hypot(a[i][0]-q[0],a[i][1]-q[1])}d/=N;if(d<best[0])best=[d,k]}}
  return best[1]}
function shape(k){if(k==='square'){s.shot=true;flash()}if(k==='triangle')s.rec=true;if(k==='heart')s.heart=true;if(k==='z')s.dark=true}

// ---- Using the trackpad yourself ----
let mine=false,held=false,down=false,last=null,mineAt=0;
const where=e=>{const r=$('mac').getBoundingClientRect(),q=through(padInv,(e.clientX-r.left)/r.width,(e.clientY-r.top)/r.height);return[clamp(q[0])*160,clamp(q[1])*100]};
const zone=([x,y])=>y<20?'top':x<19.2?'left':x>140.8?'right':y>81?'bottom':'draw';
function take(){if(!mine)Object.assign(s,{ink:null,shot:false,rec:false,dark:false});mine=true;mineAt=scrollY;handBack()}
// the demo stops the moment the mouse arrives, and plays again a while after the visitor has gone
let over=false,back=0;const handBack=()=>{clearTimeout(back);back=setTimeout(()=>{if(!mine)return;if(over||down)return handBack();mine=false;cur=part;if(cur>0)perform(cur)},6000)};
// what to do next depends on where you have scrolled to, and starts afresh each time you come back to a step
let part=0;const says=[...document.querySelectorAll('.step')],did=[0,0];
function coach(k){if(k!=null){if(did[k])return;did[k]=1}
  const[t,done]=part<2?(did[0]?['Nice. Scroll down for the next one',1]:['Slide along the bottom',0]):did[1]?['That’s how Rim works',1]:['Now tap a button on top',0],tried=!!did[part<2?0:1];
  $('tp').classList.toggle('tried',tried);$('tryit').classList.toggle('tried',tried);$('hint').classList.toggle('done',!!done);if($('coach').textContent===t)return;const first=!$('coach').textContent;$('coach').textContent=t;
  if(!first&&!calm)$('coach').animate([{opacity:0,transform:'translateY(6px)'},{opacity:1,transform:'none'}],{duration:260,easing:'cubic-bezier(.23,1,.32,1)'})}
coach();
function turn(i){if(i===part)return;part=i;did[i===2?1:0]=0;says.forEach((e,k)=>e.classList.toggle('on',k===(i===2?1:0)));$('go').classList.toggle('top',i===2);coach();stand();
  if(!calm&&raised){$('point').getAnimations({subtree:true}).forEach(a=>{a.currentTime=0});$('hint').firstElementChild.animate([{transform:'scale(1)'},{transform:'scale(1.16)',offset:.4},{transform:'scale(1)'}],{duration:560,delay:160,easing:'cubic-bezier(.23,1,.32,1)'})}}
// this demo has two things to do: slide the bottom, tap the top. A press anywhere else flashes the right place
const live=q=>['top','bottom'].includes(zone(q));function show2(){take();$('go').animate([{opacity:1},{opacity:.2},{opacity:1},{opacity:0}],{duration:700})}
function start(q){take();Object.assign(s,{key:true,on:true,fx:q[0],fy:q[1],from:q,mode:zone(q),n:1,count:0,ran:-1,drawn:'',btn:-1,shot:false,rec:false,dark:false,copied:false,status:'',search:false});
  if(s.mode==='top')s.btn=Math.min(3,Math.floor(q[0]/40));last=q;draw()}
function move(q){if(!s.on)return;s.fx=q[0];s.fy=q[1];
  if(s.mode==='top')s.btn=q[1]<30?Math.min(3,Math.floor(q[0]/40)):-1;
  else{const k=P[s.app][s.mode],b=s.mode==='bottom',gap=SPACE[k];if(b)s.fy=90;else s.fx=s.mode==='left'?9.6:150.4;s.from=b?[s.from[0],90]:[s.fx,s.from[1]];
    let d=b?q[0]-last[0]:last[1]-q[1];while(Math.abs(d)>=gap){const g=Math.sign(d);step(k,g);d-=g*gap;last=b?[last[0]+g*gap,q[1]]:[q[0],last[1]-g*gap]}}
  draw()}
let rest;const settle=()=>{clearTimeout(rest);rest=setTimeout(()=>{s.ran=-1;s.drawn='';if(!s.on){s.key=held;s.mode=null;s.btn=-1}draw()},1100)};
function lift(){if(!s.on)return;if(s.mode==='top'&&s.btn>=0){s.ran=s.btn;press(s.btn);coach(1);settle()}if(s.next!=null){const a=ORDER[s.next];s.next=null;s.app=a}
  Object.assign(s,{on:false,mode:null,btn:-1,ink:null,from:null,key:held});draw()}
const tp=$('tp');
tp.addEventListener('pointerdown',e=>{if(e.button)return;down=true;if(s.on)lift();const q=where(e);if(!live(q)){down=false;return show2()}tp.setPointerCapture(e.pointerId);start(q)});
tp.addEventListener('pointermove',e=>{if(down)move(where(e));});
tp.addEventListener('pointerup',()=>{down=false;lift()});tp.addEventListener('pointercancel',()=>{down=false;lift()});tp.addEventListener('pointerenter',e=>{if(e.pointerType!=='mouse')return;over=true;if(raised&&!mine){take();Object.assign(s,{on:false,mode:null,from:null,btn:-1,ran:-1,count:0});draw()}});
tp.addEventListener('pointerleave',()=>{over=false;if(mine)handBack()});
tp.addEventListener('keydown',e=>{const a={ArrowLeft:['bottom',-1],ArrowRight:['bottom',1]}[e.key],k='1234'.indexOf(e.key);if(!a&&k<0)return;if(e.metaKey||e.ctrlKey||e.altKey)return;e.preventDefault();take();s.key=true;s.shot=s.copied=false;s.ran=-1;s.drawn='';
  if(a){if(s.mode!==a[0])s.count=0;s.mode=a[0];step(P[s.app][a[0]],a[1]);if(s.next!=null){s.app=ORDER[s.next];s.next=null}}else{s.mode='top';s.btn=-1;s.ran=k;press(k);coach(1)}draw();settle()});

// ---- What scrolling acts out ----
const along=(pts,t)=>{const L=pts.slice(1).map((p,i)=>Math.hypot(p[0]-pts[i][0],p[1]-pts[i][1])),T=L.reduce((a,b)=>a+b);let d=clamp(t)*T;const out=[pts[0]];for(let i=0;i<L.length;i++){if(d<L[i]){out.push([lerp(pts[i][0],pts[i+1][0],d/L[i]),lerp(pts[i][1],pts[i+1][1],d/L[i])]);break}out.push(pts[i+1]);d-=L[i]}return out};
const slide=(mode,a,b,t)=>{const v=lerp(a,b,clamp(t)),bt=mode==='bottom',x=mode==='left'?9.6:150.4;Object.assign(s,{key:true,on:true,mode,fx:bt?v:x,fy:bt?90:v,from:bt?[a,90]:[x,a],n:bt===(b>a)?1:-1})};
function scene(i,p){
  s=fresh();s.video=20;
  if(i===1){const t=clamp(p/.62),e=t*t*(3-2*t),b=clamp((p-.7)/.2);s.video=4;s.key=true;slide('bottom',28,lerp(132,104,b*b*(3-2*b)),e);if(b>0)s.n=-1;s.video=Math.round(4+(s.fx-28)/104*40);s.count=s.video-4}
  if(i===2){s.key=true;s.tabs=2;s.tab=1;const e=ease(clamp(p/.24));s.fx=lerp(96,60,e);s.fy=lerp(60,10,e);s.on=p<.44;
    if(p>.25&&p<.44){s.mode='top';s.btn=1}if(p>=.44&&p<.54)s.ran=1;if(p>=.58)s.closing=Math.max(.001,ease(clamp((p-.58)/.2)));if(p>=.78)shut()}
  draw()}
// each step plays by itself, again and again, until you scroll on or use the trackpad
let acting1=0;const LONG=[0,4600,7000];
function perform(i){cancelAnimationFrame(acting1);if(calm)return scene(i,[0,.6,.4][i]);let t0=0;scene(i,0);const f=now=>{if(cur!==i||mine)return;if(up>.9){t0=t0||now+250;const p=(now-t0)/LONG[i];if(p>1.12)t0=now;scene(i,clamp(p))}acting1=requestAnimationFrame(f)};acting1=requestAnimationFrame(f)}

// ---- The MacBook: 46 rendered pictures. 0–15 open the lid, 15–45 move the camera ----
// QUADS holds where the screen, trackpad and right ⌘ are in each picture, so the live parts sit exactly on them.
const QUADS=/*Q*/[{"s":[0.13665,0.69248,0.86335,0.69248,0.78524,0.63818,0.21476,0.63818],"t":[0.35966,0.69792,0.64034,0.69792,0.65582,0.74644,0.34418,0.74644],"k":[0.58233,0.68579,0.6269,0.68579,0.6295,0.69457,0.58402,0.69457]},{"s":[0.13912,0.56281,0.86088,0.56281,0.78509,0.6289,0.21491,0.6289],"t":[0.35966,0.69792,0.64034,0.69792,0.65582,0.74644,0.34418,0.74644],"k":[0.58233,0.68579,0.6269,0.68579,0.6295,0.69457,0.58402,0.69457]},{"s":[0.14702,0.45196,0.85298,0.45196,0.78463,0.62068,0.21537,0.62068],"t":[0.35966,0.69792,0.64034,0.69792,0.65582,0.74644,0.34418,0.74644],"k":[0.58233,0.68579,0.6269,0.68579,0.6295,0.69457,0.58402,0.69457]},{"s":[0.158,0.36631,0.842,0.36631,0.78395,0.61385,0.21605,0.61385],"t":[0.35966,0.69792,0.64034,0.69792,0.65582,0.74644,0.34418,0.74644],"k":[0.58233,0.68579,0.6269,0.68579,0.6295,0.69457,0.58402,0.69457]},{"s":[0.17011,0.30576,0.82989,0.30576,0.78317,0.60847,0.21683,0.60847],"t":[0.35966,0.69792,0.64034,0.69792,0.65582,0.74644,0.34418,0.74644],"k":[0.58233,0.68579,0.6269,0.68579,0.6295,0.69457,0.58402,0.69457]},{"s":[0.18198,0.26665,0.81802,0.26665,0.78234,0.60446,0.21766,0.60446],"t":[0.35966,0.69792,0.64034,0.69792,0.65582,0.74644,0.34418,0.74644],"k":[0.58233,0.68579,0.6269,0.68579,0.6295,0.69457,0.58402,0.69457]},{"s":[0.19282,0.24411,0.80718,0.24411,0.78154,0.60165,0.21846,0.60165],"t":[0.35966,0.69792,0.64034,0.69792,0.65582,0.74644,0.34418,0.74644],"k":[0.58233,0.68579,0.6269,0.68579,0.6295,0.69457,0.58402,0.69457]},{"s":[0.20227,0.23339,0.79773,0.23339,0.78079,0.59981,0.21921,0.59981],"t":[0.35966,0.69792,0.64034,0.69792,0.65582,0.74644,0.34418,0.74644],"k":[0.58233,0.68579,0.6269,0.68579,0.6295,0.69457,0.58402,0.69457]},{"s":[0.21021,0.23049,0.78979,0.23049,0.78013,0.59872,0.21987,0.59872],"t":[0.35966,0.69792,0.64034,0.69792,0.65582,0.74644,0.34418,0.74644],"k":[0.58233,0.68579,0.6269,0.68579,0.6295,0.69457,0.58402,0.69457]},{"s":[0.21669,0.23226,0.78331,0.23226,0.77957,0.59816,0.22043,0.59816],"t":[0.35966,0.69792,0.64034,0.69792,0.65582,0.74644,0.34418,0.74644],"k":[0.58233,0.68579,0.6269,0.68579,0.6295,0.69457,0.58402,0.69457]},{"s":[0.22181,0.23639,0.77819,0.23639,0.77911,0.59795,0.22089,0.59795],"t":[0.35966,0.69792,0.64034,0.69792,0.65582,0.74644,0.34418,0.74644],"k":[0.58233,0.68579,0.6269,0.68579,0.6295,0.69457,0.58402,0.69457]},{"s":[0.2257,0.24121,0.7743,0.24121,0.77875,0.59794,0.22125,0.59794],"t":[0.35966,0.69792,0.64034,0.69792,0.65582,0.74644,0.34418,0.74644],"k":[0.58233,0.68579,0.6269,0.68579,0.6295,0.69457,0.58402,0.69457]},{"s":[0.2285,0.24563,0.7715,0.24563,0.77849,0.59802,0.22151,0.59802],"t":[0.35966,0.69792,0.64034,0.69792,0.65582,0.74644,0.34418,0.74644],"k":[0.58233,0.68579,0.6269,0.68579,0.6295,0.69457,0.58402,0.69457]},{"s":[0.23034,0.24897,0.76966,0.24897,0.77831,0.59812,0.22169,0.59812],"t":[0.35966,0.69792,0.64034,0.69792,0.65582,0.74644,0.34418,0.74644],"k":[0.58233,0.68579,0.6269,0.68579,0.6295,0.69457,0.58402,0.69457]},{"s":[0.23132,0.25091,0.76868,0.25091,0.77822,0.59819,0.22178,0.59819],"t":[0.35966,0.69792,0.64034,0.69792,0.65582,0.74644,0.34418,0.74644],"k":[0.58233,0.68579,0.6269,0.68579,0.6295,0.69457,0.58402,0.69457]},{"s":[0.23159,0.25146,0.76841,0.25146,0.77819,0.59821,0.22181,0.59821],"t":[0.35966,0.69792,0.64034,0.69792,0.65582,0.74644,0.34418,0.74644],"k":[0.58233,0.68579,0.6269,0.68579,0.6295,0.69457,0.58402,0.69457]},{"s":[0.23142,0.25088,0.76858,0.25088,0.77824,0.59793,0.22176,0.59793],"t":[0.35964,0.69829,0.64036,0.69829,0.65583,0.74728,0.34417,0.74728],"k":[0.58234,0.68604,0.62691,0.68604,0.62951,0.6949,0.58403,0.6949]},{"s":[0.23092,0.2492,0.76908,0.2492,0.77838,0.59712,0.22162,0.59712],"t":[0.35961,0.69934,0.64039,0.69934,0.65586,0.74973,0.34414,0.74973],"k":[0.58236,0.68675,0.62695,0.68675,0.62955,0.69587,0.58405,0.69587]},{"s":[0.23012,0.2465,0.76988,0.2465,0.7786,0.59582,0.2214,0.59582],"t":[0.35955,0.70103,0.64045,0.70103,0.6559,0.75364,0.3441,0.75364],"k":[0.5824,0.68788,0.627,0.68788,0.6296,0.69741,0.58409,0.69741]},{"s":[0.22902,0.24289,0.77098,0.24289,0.77892,0.59406,0.22108,0.59406],"t":[0.35948,0.70328,0.64052,0.70328,0.65595,0.75889,0.34405,0.75889],"k":[0.58245,0.68939,0.62708,0.68939,0.62967,0.69947,0.58413,0.69947]},{"s":[0.22765,0.23849,0.77235,0.23849,0.77931,0.59187,0.22069,0.59187],"t":[0.35939,0.70604,0.64061,0.70604,0.656,0.76534,0.344,0.76534],"k":[0.58251,0.69124,0.62717,0.69124,0.62976,0.70198,0.58419,0.70198]},{"s":[0.226,0.23339,0.774,0.23339,0.77978,0.5893,0.22022,0.5893],"t":[0.35929,0.70923,0.64071,0.70923,0.65604,0.77282,0.34396,0.77282],"k":[0.58257,0.69337,0.62727,0.69337,0.62985,0.7049,0.58425,0.7049]},{"s":[0.2241,0.22773,0.7759,0.22773,0.78032,0.58638,0.21968,0.58638],"t":[0.35919,0.71278,0.64081,0.71278,0.65608,0.78119,0.34392,0.78119],"k":[0.58264,0.69573,0.62738,0.69573,0.62995,0.70814,0.58431,0.70814]},{"s":[0.22195,0.22161,0.77805,0.22161,0.78094,0.58314,0.21906,0.58314],"t":[0.35908,0.71663,0.64092,0.71663,0.65609,0.79029,0.34391,0.79029],"k":[0.58272,0.69826,0.6275,0.69826,0.63006,0.71164,0.58438,0.71164]},{"s":[0.21957,0.21516,0.78043,0.21516,0.78162,0.57963,0.21838,0.57963],"t":[0.35897,0.72068,0.64103,0.72068,0.65608,0.79994,0.34392,0.79994],"k":[0.5828,0.70092,0.62762,0.70092,0.63016,0.71533,0.58445,0.71533]},{"s":[0.21696,0.20849,0.78304,0.20849,0.78237,0.57587,0.21763,0.57587],"t":[0.35887,0.72489,0.64113,0.72489,0.65604,0.81,0.34396,0.81],"k":[0.58288,0.70366,0.62774,0.70366,0.63026,0.71915,0.58452,0.71915]},{"s":[0.21416,0.20172,0.78584,0.20172,0.78319,0.57192,0.21681,0.57192],"t":[0.35878,0.72916,0.64122,0.72916,0.65596,0.82029,0.34404,0.82029],"k":[0.58296,0.70642,0.62786,0.70642,0.63036,0.72303,0.58458,0.72303]},{"s":[0.21116,0.19496,0.78884,0.19496,0.78405,0.56781,0.21595,0.56781],"t":[0.3587,0.73344,0.6413,0.73344,0.65585,0.83067,0.34415,0.83067],"k":[0.58303,0.70915,0.62798,0.70915,0.63045,0.7269,0.58464,0.7269]},{"s":[0.20801,0.18831,0.79199,0.18831,0.78497,0.56358,0.21503,0.56358],"t":[0.35863,0.73766,0.64137,0.73766,0.6557,0.84097,0.3443,0.84097],"k":[0.58311,0.71181,0.62809,0.71181,0.63053,0.73072,0.58469,0.73072]},{"s":[0.2047,0.18187,0.7953,0.18187,0.78594,0.55927,0.21406,0.55927],"t":[0.35857,0.74175,0.64143,0.74175,0.6555,0.85106,0.3445,0.85106],"k":[0.58317,0.71436,0.6282,0.71436,0.63059,0.73441,0.58473,0.73441]},{"s":[0.20128,0.17573,0.79872,0.17573,0.78694,0.55492,0.21306,0.55492],"t":[0.35853,0.74567,0.64147,0.74567,0.65527,0.86081,0.34473,0.86081],"k":[0.58324,0.71677,0.62829,0.71677,0.63065,0.73794,0.58477,0.73794]},{"s":[0.19778,0.16996,0.80222,0.16996,0.78797,0.55058,0.21203,0.55058],"t":[0.3585,0.74937,0.6415,0.74937,0.655,0.87012,0.345,0.87012],"k":[0.5833,0.719,0.62838,0.719,0.6307,0.74126,0.5848,0.74126]},{"s":[0.19422,0.16463,0.80578,0.16463,0.78901,0.54628,0.21099,0.54628],"t":[0.35848,0.75281,0.64152,0.75281,0.6547,0.87888,0.3453,0.87888],"k":[0.58335,0.72104,0.62846,0.72104,0.63073,0.74433,0.58482,0.74433]},{"s":[0.19063,0.15978,0.80937,0.15978,0.79007,0.54207,0.20993,0.54207],"t":[0.35848,0.75596,0.64152,0.75596,0.65438,0.88702,0.34562,0.88702],"k":[0.58339,0.72286,0.62853,0.72286,0.63075,0.74714,0.58483,0.74714]},{"s":[0.18707,0.15544,0.81293,0.15544,0.79112,0.53798,0.20888,0.53798],"t":[0.35849,0.7588,0.64151,0.7588,0.65403,0.89448,0.34597,0.89448],"k":[0.58343,0.72445,0.6286,0.72445,0.63076,0.74966,0.58484,0.74966]},{"s":[0.18357,0.15165,0.81643,0.15165,0.79216,0.53406,0.20784,0.53406],"t":[0.35851,0.76133,0.64149,0.76133,0.65368,0.90124,0.34632,0.90124],"k":[0.58347,0.72582,0.62865,0.72582,0.63076,0.75189,0.58484,0.75189]},{"s":[0.18018,0.14838,0.81982,0.14838,0.79317,0.53034,0.20683,0.53034],"t":[0.35854,0.76353,0.64146,0.76353,0.65331,0.90726,0.34669,0.90726],"k":[0.5835,0.72696,0.6287,0.72696,0.63075,0.75383,0.58483,0.75383]},{"s":[0.17694,0.14564,0.82306,0.14564,0.79413,0.52686,0.20587,0.52686],"t":[0.35857,0.76542,0.64143,0.76542,0.65295,0.91254,0.34705,0.91254],"k":[0.58352,0.7279,0.62873,0.7279,0.63074,0.75547,0.58483,0.75547]},{"s":[0.1739,0.1434,0.8261,0.1434,0.79504,0.52365,0.20496,0.52365],"t":[0.35861,0.76701,0.64139,0.76701,0.65261,0.9171,0.34739,0.9171],"k":[0.58354,0.72863,0.62876,0.72863,0.63072,0.75684,0.58481,0.75684]},{"s":[0.17111,0.14161,0.82889,0.14161,0.79588,0.52076,0.20412,0.52076],"t":[0.35865,0.76831,0.64135,0.76831,0.65228,0.92097,0.34772,0.92097],"k":[0.58356,0.7292,0.62879,0.7292,0.6307,0.75796,0.5848,0.75796]},{"s":[0.16862,0.14023,0.83138,0.14023,0.79663,0.51821,0.20337,0.51821],"t":[0.35869,0.76936,0.64131,0.76936,0.65198,0.92417,0.34802,0.92417],"k":[0.58357,0.72962,0.62881,0.72962,0.63068,0.75885,0.58479,0.75885]},{"s":[0.16647,0.13919,0.83353,0.13919,0.79727,0.51605,0.20273,0.51605],"t":[0.35872,0.77017,0.64128,0.77017,0.65172,0.92673,0.34828,0.92673],"k":[0.58358,0.72991,0.62883,0.72991,0.63066,0.75953,0.58478,0.75953]},{"s":[0.16472,0.13846,0.83528,0.13846,0.7978,0.51431,0.2022,0.51431],"t":[0.35875,0.77077,0.64125,0.77077,0.65151,0.9287,0.34849,0.9287],"k":[0.58359,0.7301,0.62884,0.7301,0.63065,0.76003,0.58476,0.76003]},{"s":[0.16342,0.13798,0.83658,0.13798,0.79819,0.51302,0.20181,0.51302],"t":[0.35878,0.77119,0.64122,0.77119,0.65135,0.9301,0.34865,0.9301],"k":[0.5836,0.73022,0.62885,0.73022,0.63063,0.76037,0.58475,0.76037]},{"s":[0.16261,0.1377,0.83739,0.1377,0.79844,0.51222,0.20156,0.51222],"t":[0.35879,0.77143,0.64121,0.77143,0.65125,0.93094,0.34875,0.93094],"k":[0.5836,0.73029,0.62885,0.73029,0.63062,0.76057,0.58475,0.76057]},{"s":[0.16233,0.13761,0.83767,0.13761,0.79852,0.51195,0.20148,0.51195],"t":[0.3588,0.77151,0.6412,0.77151,0.65121,0.93122,0.34879,0.93122],"k":[0.5836,0.73031,0.62885,0.73031,0.63062,0.76064,0.58475,0.76064]}]/*Q*/;
const OPEN=15,LAST=QUADS.length-1,pics=[],big={},mac=$('mac'),shell=$('shell').getContext('2d');
let pointTo='',at=OPEN,want=at,drawn='',padInv=null,up=0,upTo=0,size=1000,heroH=0,sayH=0;
function solve([x0,y0,x1,y1,x2,y2,x3,y3]){const a=x1-x2,b=x3-x2,c=x0-x1+x2-x3,d=y1-y2,e=y3-y2,f=y0-y1+y2-y3,k=a*e-b*d,g=(c*e-b*f)/k,h=(a*f-c*d)/k;return[x1-x0+g*x1,x3-x0+h*x3,x0,y1-y0+g*y1,y3-y0+h*y3,y0,g,h,1]}
function invert([a,b,c,d,e,f,g,h,i]){const A=e*i-f*h,B=f*g-d*i,C=d*h-e*g,k=a*A+b*B+c*C;return[A/k,(c*h-b*i)/k,(b*f-c*e)/k,B/k,(a*i-c*g)/k,(c*d-a*f)/k,C/k,(b*g-a*h)/k,(a*e-b*d)/k]}
const through=(m,x,y)=>{const w=m[6]*x+m[7]*y+m[8];return[(m[0]*x+m[1]*y+m[2])/w,(m[3]*x+m[4]*y+m[5])/w]};
function lay(id,quad,w,h){const m=solve(quad.map(v=>v*1000)),e=$(id);e.style.transform=`matrix3d(${m[0]/w},${m[3]/w},0,${m[6]/w},${m[1]/h},${m[4]/h},0,${m[7]/h},0,0,1,0,${m[2]},${m[5]},0,1)`}
// fn sits on the same flat surface as the trackpad, so its place there gives its place in every picture
const FN=(m=>[[.2065,.731],[.2435,.731],[.241,.7605],[.2035,.7605]].map(([x,y])=>through(m,x,y)))(invert(solve(QUADS[LAST].t))),PADS=[[.215,.594,.785,.594,.792,.95,.208,.95],[.238,.597,.8,.597,.807,.948,.231,.948]],KEYS=[[.133,.694,.205,.694,.202,.755,.129,.755],[.156,.694,.228,.694,.225,.755,.152,.755]];
function picture(){const k=innerWidth>860?0:1,PAD_UP=PADS[k],KEY_UP=KEYS[k];// between two pictures, fade one into the other so the camera never jumps; until both are loaded, show the nearest one
  let n=Math.floor(at),mix=at-n,d=0;if(!pics[n]||mix&&!pics[n+1]){n=Math.round(at);mix=0}while(!pics[n]&&d<LAST){d++;if(pics[n-d])n-=d;else if(pics[n+d])n+=d;else continue;break}
  const im=big[n]||pics[n],next=mix?big[n+1]||pics[n+1]:null;if(!im)return;const key=(n+mix).toFixed(3)+(big[n]?'b':'')+up.toFixed(3);if(key===drawn)return;drawn=key;
  shell.clearRect(0,0,1600,1600);shell.globalAlpha=1-mix;shell.drawImage(im,0,0,1600,1600);if(next){shell.globalCompositeOperation='lighter';shell.globalAlpha=mix;shell.drawImage(next,0,0,1600,1600);shell.globalCompositeOperation='source-over'}shell.globalAlpha=1;mac.classList.add('set');document.body.classList.add('live');
  const between=k=>next?QUADS[n][k].map((v,i)=>lerp(v,QUADS[n+1][k][i],mix)):QUADS[n][k],q={s:between('s'),t:between('t')};$('scr').style.visibility=q.s[1]<q.s[7]-.02?'':'hidden';lay('scr',q.s,1100,714);const e=1-(1-up)**3,m=solve(q.t),fn=FN.flatMap(([x,y])=>through(m,x,y)),pad=q.t.map((v,i)=>lerp(v,PAD_UP[i],e));lay('tp',pad,650,400);lay('cmd',fn.map((v,i)=>lerp(v,KEY_UP[i],e)),150,118);$('tp').classList.toggle('up',up>.02);$('cmd').classList.toggle('up',up>.02);padInv=invert(solve(pad))}
// where the MacBook stands: big and centred under the headline, then beside (or above) the text
function stand(){const W=document.documentElement.clientWidth,H=$('pin').clientHeight,small=W<=860,side=small&&H<500&&W>H,g=clamp((at-OPEN)/(LAST-OPEN)),top=(small?9:16)+54;
  // on a phone the MacBook gets all the room the text under it leaves; on its side, the text goes next to it
  const M1=small?Math.min(W*(side?.62:1.36),(H-top-(side?66:82)-(side?0:sayH))/.85):Math.min((H-top-104)/.835,W*.58/.72),cx1=side?W*.7:small?W/2:W-Math.max(W*.045,(W-1440)/2+50)-M1*.37,y1=top+(small?6:14)-M1*.115;
  const M0=Math.min(W*(small?1.28:1),1420,H*1.7),y0=heroH+(small?14:26)-M0*.245;
  size=lerp(M0,M1,g);mac.style.transform=`translate(${lerp(W/2,cx1,g)-size/2}px,${lerp(y0,y1,g)}px) scale(${size/1000})`;
  $('hint').style.transform=small?`translate(${cx1-170}px,${y1+M1*.965}px)`:`translateX(${cx1-230}px)`;$('hint').classList.toggle('on',g>.98);
  // the arrow runs from the words to the trackpad's left edge
  $('panel').style.paddingTop=small?`${side?top+24:y1+M1*.965+52}px`:'';$('panel').style.opacity=side&&g<.8?0:'';
  const st=$('tryit').firstElementChild,x0=st.offsetLeft+st.offsetWidth+18,yc=st.offsetTop+st.offsetHeight/2-46,tx=Math.round(cx1-M1/2+M1*.214-x0),hi=part===2,sg=hi?-1:1,ty=Math.round(y1+M1*(hi?.63:.915)-yc),to=small?'small':tx+' '+ty;
  if(to!==pointTo){pointTo=to;const v=$('point'),set=(q,d)=>v.querySelectorAll(q).forEach(e=>e.setAttribute('d',d));
    if(small){v.style.width='70px';set('.ln','M6 60C30 62 44 44 42 12');set('.hd','M28 26L42 10L57 25')}
    else{const cx=tx*.66,cy=ty+(hi?-40:22),an=Math.atan2(ty-cy,tx-cx),q=r=>`${(tx-28*Math.cos(an+r)).toFixed(1)} ${(ty-28*Math.sin(an+r)).toFixed(1)}`;v.style.width=Math.max(20,tx)+'px';set('.ln',`M4 48C${tx*.28} ${hi?ty-52:ty+26} ${cx} ${cy} ${tx-3} ${ty}`);set('.hd',`M${q(.62)}L${tx} ${ty}L${q(-.62)}`)}}
  if(small){$('cover').style.height=`${y1+M1*.965+44}px`;$('cover').style.opacity=g>.8&&!side?1:0}}
// follows the scroll by the clock, not by the frame, so it feels the same on 60 and 120 Hz screens. Once the scroll rests it settles on a whole picture, which is sharper than a mix.
let ticking=0,lastAt=0,moved=0;
function glide(now){const dt=lastAt?Math.min(50,now-lastAt):16.7,to=calm||now-moved>140?Math.round(want):want,d=to-at;lastAt=now;ticking=0;
  at=calm||Math.abs(d)<.004?to:at+d*(1-Math.exp(-dt/75));upTo=at>LAST-1.5?1:0;const rise=dt*.0027;up=calm||Math.abs(upTo-up)<=rise?upTo:up+Math.sign(upTo-up)*rise;
  if(raised!==(up>.5)){raised=up>.5;draw()}picture();stand();if(at!==Math.round(want)||up!==upTo)ticking=requestAnimationFrame(glide);else lastAt=0}
const aim=()=>{const w=OPEN+clamp(scrollY/($('pin').clientHeight*.62))*(LAST-OPEN);if(w!==want){want=w;moved=performance.now()}if(!ticking)ticking=requestAnimationFrame(glide)};
// pictures are unpacked here, before they're needed: doing it while scrolling makes the first scroll stutter. Phones get smaller ones to save memory.
const SIDE=innerWidth>860?1300:900;
async function load(src,into,k){try{const b=await(await fetch(src)).blob();into[k]=await createImageBitmap(b,into===pics&&SIDE<1300?{resizeWidth:SIDE,resizeHeight:SIDE,resizeQuality:'high'}:{})}
  catch{const i=new Image();i.src=src;try{await i.decode();into[k]=i}catch{}}}
// show the graphics chip each picture once, out of sight and one per frame, so it has nothing new to take in during the first scroll
const spare=document.createElement('canvas');spare.width=spare.height=400;
async function warm(im){if(!im)return;await new Promise(requestAnimationFrame);const c=spare.getContext('2d');c.globalCompositeOperation='lighter';c.globalAlpha=.5;c.drawImage(im,0,0,400,400)}
const file=(d,n)=>`mac/${d}${String(n).padStart(2,'0')}.webp`;
async function loadMac(){
  await load(file('f',OPEN),pics,OPEN);picture();stand();aim();
  load(file('b',OPEN),big,OPEN).then(()=>{drawn='';picture()});
  await Promise.all(Array.from({length:LAST-OPEN},(_,i)=>load(file('f',OPEN+1+i),pics,OPEN+1+i).then(()=>{picture()})));
  for(const im of pics)await warm(im);
  load(file('b',LAST),big,LAST).then(()=>{drawn='';picture()})}

// ---- The page's own rim: a blue line that follows the scroll ----
let rimLen=0;
function frame(){const W=document.documentElement.clientWidth,H=innerHeight,t=W<=860?9:16,r=W<=860?26:34,m=t/2,q=r+m,c=W/2;
  $('f0').setAttribute('d',`M0 0H${W}V${H}H0ZM${t+r} ${t}H${W-t-r}A${r} ${r} 0 01${W-t} ${t+r}V${H-t-r}A${r} ${r} 0 01${W-t-r} ${H-t}H${t+r}A${r} ${r} 0 01${t} ${H-t-r}V${t+r}A${r} ${r} 0 01${t+r} ${t}Z`);
  $('f1').setAttribute('d',`M${c} ${m}H${W-m-q}A${q} ${q} 0 01${W-m} ${m+q}V${H-m-q}A${q} ${q} 0 01${W-m-q} ${H-m}H${m+q}A${q} ${q} 0 01${m} ${H-m-q}V${m+q}A${q} ${q} 0 01${m+q} ${m}H${c}`);
  $('f1').style.strokeWidth=t;$('f2').setAttribute('r',t*.8);$('f2').style.strokeWidth=t*.5;rimLen=$('f1').getTotalLength()}
let queued=false,cur=-1;
function onScroll(){queued=false;aim();
  const H=innerHeight,max=document.documentElement.scrollHeight-H,g=clamp(scrollY/max)*rimLen,pt=$('f1').getPointAtLength(g);
  $('f1').style.strokeDasharray=`${g} ${rimLen+50}`;$('f1').style.opacity=g>1?1:0;const end=$('foot').getBoundingClientRect().top<H*.45;document.body.classList.toggle('end',end);$('f2').classList.toggle('on',scrollY>24&&!end);$('f2').setAttribute('transform',`translate(${pt.x} ${pt.y})`);
  // the text stays centred for a while: the first half of that stretch is the edge, the second half the top
  const a=$('steps').offsetTop,hold=$('steps').offsetHeight-$('panel').offsetHeight,i=scrollY<a-H*.32?0:scrollY<a+hold/2?1:2;turn(i);
  if(mine&&(Math.abs(scrollY-mineAt)<90||down))return;
  if(i===cur&&!mine)return;mine=false;cur=i;i?perform(i):scene(0,0)}
addEventListener('scroll',()=>{if(!queued){queued=true;requestAnimationFrame(onScroll)}},{passive:true});
const measure=()=>{drawn='';picture();heroH=$('words').offsetHeight;sayH=says[0].parentNode.offsetHeight;frame();stand();onScroll()};addEventListener('resize',measure);document.fonts?.ready.then(measure);

// ---- Download: the notch swells and the button leans towards the mouse when it comes near ----
if(!calm&&matchMedia('(hover: hover) and (pointer: fine)').matches){const get=$('get'),bar=$('bar');let base=null;const rest=()=>{base=null};addEventListener('resize',rest);document.fonts?.ready.then(rest);
  addEventListener('pointermove',e=>{if(document.body.classList.contains('end'))return;if(!base){get.style.transform='';const r=get.getBoundingClientRect();base=[r.left+r.width/2,r.top+r.height/2,r.width/2,r.height/2]}
    const dx=e.clientX-base[0],dy=e.clientY-base[1],far=Math.hypot(Math.max(0,Math.abs(dx)-base[2]),Math.max(0,Math.abs(dy)-base[3])),near=clamp(1-far/150);
    bar.classList.toggle('near',near>.08);get.style.transform=near?`translate(${(clamp(dx/150,-1,1)*3*near).toFixed(1)}px,${(near*5+clamp(dy/150,-1,1)*4*near).toFixed(1)}px) scale(${(1+near*.09).toFixed(3)})`:''},{passive:true});
  document.documentElement.addEventListener('pointerleave',()=>{bar.classList.remove('near');get.style.transform=''})}

// ---- Say it in words: the sentence is typed, the keyboard is searched, the right keys go down ----
const KB=[[['esc',1.5],..."1234567890".split('').map(k=>[k,1]),['−',1],['=',1],['⌫',1.5]],[['⇥',1.5],..."QWERTYUIOP[]".split('').map(k=>[k,1]),['\\',1.5]],[['⇪',1.8],..."ASDFGHJKL;'".split('').map(k=>[k,1]),['↩',2.2]],[['⇧',2.4],..."ZXCVBNM,./".split('').map(k=>[k,1]),['⇧ ',2.6]],[['fn',1],['⌃',1],['⌥',1],['⌘',1.3],['',5.4],['⌘ ',1.3],['⌥ ',1],['←',1],['↑↓',1],['→',1]]];
$('kb').innerHTML=KB.map((r,y)=>{let x=0;return'<div>'+r.map(([k,w])=>{const m=x+w/2;x+=w;return`<kbd data-k="${k.replace('"','')}" style="flex:${w} 1 0;--h:${Math.round(m/15*320)};--d:${Math.round(m*46+y*30)}ms">${k.trim()}</kbd>`}).join('')+'</div>'}).join('');
const cap=k=>[...$('kb').querySelectorAll('kbd')].find(e=>e.dataset.k===k);
const ASK=[['lock my screen',[['⌃','⌘','Q']],'Lock screen','M7 11h10v9H7zM9 11V8a3 3 0 016 0v3'],['open a private window',[['⇧','⌘','N']],'Private window','M4 6h16v13H4zM4 10h16'],['select everything and copy it',[['⌘','A'],['⌘','C']],'Copy all','M9 9h11v11H9zM5 15H4V4h11v1'],['hide the other apps',[['⌥','⌘','H']],'Hide others','M4 4l16 16M9 6a10 10 0 0112 6 13 13 0 01-3 4M6 8a13 13 0 00-3 4 10 10 0 0011 6']];
$('picks').innerHTML=ASK.map((a,i)=>`<button type="button" data-i="${i}" aria-pressed="false">${a[0]}</button>`).join('');
const have=new Set();let run=0;const wait=ms=>new Promise(r=>setTimeout(r,ms));
const slots=n=>$('slots').innerHTML=ASK.map((a,i)=>have.has(i)?`<div class="full${i===n?' new':''}"><svg viewBox="0 0 24 24"><path d="${a[3]}"/></svg>${a[2]}</div>`:'<div></div>').join('');slots();
const lit=ks=>{$('kb').querySelectorAll('.down').forEach(e=>e.classList.remove('down'));ks.forEach(k=>cap(k)?.classList.add('down'))};
const got=a=>$('got').innerHTML=a?a[1].map(g=>g.map(k=>`<kbd>${k}</kbd>`).join('')).join('<span>then</span>')+'<span>is now a button on your trackpad</span>':'';
async function ask(i){const me=++run,a=ASK[i],ok=()=>me===run;$('picks').querySelectorAll('button').forEach((b,k)=>b.setAttribute('aria-pressed',k===i));lit([]);got();
  if(calm){$('typed').textContent=a[0];lit(a[1].flat());have.add(i);slots();got(a);return}
  $('kb').classList.remove('hunt');$('field').classList.remove('busy');
  for(let n=1;n<=a[0].length;n++){$('typed').textContent=a[0].slice(0,n);const k=cap(a[0][n-1].toUpperCase());k?.classList.add('tap');setTimeout(()=>k?.classList.remove('tap'),110);await wait(48);if(!ok())return}
  await wait(200);if(!ok())return;$('field').classList.add('busy');$('kb').classList.add('hunt');await wait(1750);if(!ok())return;$('field').classList.remove('busy');$('kb').classList.remove('hunt');
  for(const g of a[1]){lit([]);await wait(130);for(let n=1;n<=g.length;n++){if(!ok())return;lit(g.slice(0,n));await wait(170)}await wait(320)}
  if(!ok())return;have.add(i);slots(i);got(a)}
let tour=0;async function askAll(){const me=++tour;for(let i=0;i<4;i++){await ask(i);await wait(2300);if(me!==tour)return}}
$('picks').addEventListener('click',e=>{if(e.target.dataset.i){tour++;ask(+e.target.dataset.i)}});if(calm)ask(0);

// ---- Comparison ----
const Y='<svg class="yes" viewBox="0 0 24 24" role="img" aria-label="Yes"><path d="M5 13l4.500 4.500L19 7"/></svg>',X='<span class="no">–</span>';
$('rows').innerHTML=[['Price','Free','Free','$5','$19.99','$25'],['Open source',Y,X,X,X,X],['AI finds shortcuts',Y,X,X,X,'<small>AI runs tasks instead</small>'],['A pad for each app',Y,Y,Y,Y,Y],['Draw shapes',Y,X,X,Y,Y],['Off until you hold a key',Y,X,X,Y,X],['App presets','<svg class="yes inf" viewBox="0 0 24 24" role="img" aria-label="Unlimited"><path d="M6 16c5 0 7-8 12-8a4 4 0 010 8c-5 0-7-8-12-8a4 4 0 100 8"/></svg><small>AI generated presets</small>','6','15','42',X]].map(r=>`<tr><th scope="row" class="name">${r[0]}</th>${r.slice(1).map(c=>`<td>${c}</td>`).join('')}</tr>`).join('');
const tb=document.querySelector('table');if(!calm){tb.classList.add('pre');new IntersectionObserver((e,o)=>{if(e[0].isIntersecting){tb.classList.remove('pre');o.disconnect()}},{threshold:.35}).observe(tb);
  new IntersectionObserver((e,o)=>{if(e[0].isIntersecting){o.disconnect();if(!run)askAll()}},{threshold:.6}).observe($('slots'))}

// ---- Four apps, one trackpad: Rim's real pads for them ----
Object.assign(I,{globe:'M12 3a9 9 0 100 18 9 9 0 000-18zM3 12h18M12 3c-5 5-5 13 0 18M12 3c5 5 5 13 0 18',burst:'M12 3v18M3 12h18M5.600 5.600l12.800 12.800M18.400 5.600L5.600 18.400',speech:'M4 5h16v11H11l-5 4v-4H4z',note:'M9 18V6l10-2v12M6.500 15.500a2.500 2.500 0 100 5 2.500 2.500 0 000-5zM16.500 13.500a2.500 2.500 0 100 5 2.500 2.500 0 000-5z',
love:'M12 20C5 15 3 12 3 8.500A4.500 4.500 0 0112 7a4.500 4.500 0 019 1.500C21 12 19 15 12 20z',mix:'M3 7h4l9 10h5M3 17h4l3-3.300M13 10.300L16 7h5M18 4l3 3-3 3M18 14l3 3-3 3',loop:'M17 3l3 3-3 3M4 11V9a3 3 0 013-3h13M7 21l-3-3 3-3M20 13v2a3 3 0 01-3 3H4',quiet:'M4 9v6h4l5 4V5L8 9z',loud:'M3 9v6h4l5 4V5L7 9zM16 9a4 4 0 010 6M18.500 6a8 8 0 010 12'});
const FIT=[['Claude','claude','#d97757',P.claude.top,['Undo and redo','undo','redo'],['Zoom','minus','zplus'],['Chats','left','right']],['Browser','globe','#2f7df6',P.browser.top,['Back and forward','back','fwd'],['Zoom','minus','zplus'],['Move through video','rew','skip']],
['Messages','speech','#1f9d55',P.whatsapp.top,['Undo and redo','undo','redo'],['Zoom','minus','zplus'],['Chats','left','right']],['Music','note','#1a7f43',[['Search','find'],['Like','love'],['Shuffle','mix'],['Repeat','loop']],['Back and forward','back','fwd'],['Music volume','quiet','loud'],['Move through the song','rew','skip']]];
const tile=f=>f[1]==='claude'?'<img class="tile" src="logos/claude.webp" width="54" height="54" alt="">':`<span class="tile" style="background:${f[2]}"><svg viewBox="0 0 24 24"><path d="${I[f[1]]}"/></svg></span>`;
$('apps4').innerHTML=FIT.map((f,i)=>`<button type="button" data-i="${i}">${tile(f)}${f[0]}</button>`).join('');
let fitAt=0,fitTimer=0,fitSeen=false,chosen=false;
function fits(i){fitAt=i;const f=FIT[i],[l,r,b]=f.slice(4),n=k=>`style="--n:${k}"`;[...$('apps4').children].forEach((e,k)=>e.setAttribute('aria-pressed',k===i));
  $('bigpad').innerHTML=`<div class="ft">${f[3].map(([t,k],m)=>`<div><span ${n(m)}>${ic(k)}${t}</span></div>`).join('')}</div><div class="fl"><span ${n(2)}>${ic(l[2])}</span>${marks}<span ${n(3)}>${ic(l[1])}</span></div><div class="fr"><span ${n(4)}>${ic(r[2])}</span>${marks}<span ${n(5)}>${ic(r[1])}</span></div><div class="fb"><span ${n(4)}>${ic(b[1])}</span>${marks}<span ${n(5)}>${ic(b[2])}</span></div>
<div class="fm"><b ${n(3)}>${l[0]}</b><span class="who" ${n(1)}>${tile(f)}</span><b ${n(5)}>${r[0]}</b><b class="low" ${n(5)}>${b[0]}</b></div>`;
  clearTimeout(fitTimer);if(fitSeen&&!chosen&&!calm)fitTimer=setTimeout(()=>fits((i+1)%4),2300)}
fits(0);$('apps4').addEventListener('click',e=>{const b=e.target.closest('button');if(b){chosen=true;fits(+b.dataset.i)}});
if(!calm)new IntersectionObserver(e=>{fitSeen=e[0].isIntersecting;clearTimeout(fitTimer);if(fitSeen)fits(fitAt)},{threshold:.5}).observe($('bigpad'));

// ---- Draw and teach ----
const DO={square:'Square takes a screenshot',heart:'Heart types ❤️',triangle:'Triangle opens screen recording',z:'Z turns off the display'};
const TILE=[['square','Square','Screenshot'],['heart','Heart','Types ❤️'],['triangle','Triangle','Recording'],['z','Z','Display off'],['yours','Yours','You decide']];
const fit=(pts,x,y,w)=>{const xs=pts.map(p=>p[0]),ys=pts.map(p=>p[1]),x0=Math.min(...xs),y0=Math.min(...ys),W=Math.max(...xs)-x0,H=Math.max(...ys)-y0,k=w/Math.max(W,H,.001);return pts.map(p=>[x+(p[0]-x0-W/2)*k,y+(p[1]-y0-H/2)*k])};
const line=pts=>'M'+pts.map(p=>p[0].toFixed(1)+' '+p[1].toFixed(1)).join('L');
// what each shape does to the small desktop
let acting=[];const later=(f,ms)=>acting.push(setTimeout(f,ms));
function calmDown(){acting.forEach(clearTimeout);acting=[];$('off').classList.remove('on');$('recui').classList.remove('on');$('shotbox').innerHTML='';}
function act(k){calmDown();
  if(k==='square'){const c=$('desk').cloneNode(true);c.removeAttribute('id');c.querySelectorAll('[id]').forEach(e=>e.removeAttribute('id'));const f=document.createElement('div');f.className='grab';f.append(c);$('shotbox').append(f);
    if(calm)f.style.transform='translate(-2.5%,-4%) scale(.24)';else{$('flash2').animate([{opacity:.95},{opacity:0}],{duration:420,easing:'cubic-bezier(.23,1,.32,1)'});f.animate([{transform:'none'},{transform:'scale(.97)',offset:.22},{transform:'translate(-2.5%,-4%) scale(.24)'}],{duration:900,easing:'cubic-bezier(.77,0,.175,1)',fill:'forwards'});later(()=>f.animate([{transform:'translate(-2.5%,-4%) scale(.24)'},{transform:'translate(30%,-4%) scale(.24)'}],{duration:320,easing:'cubic-bezier(.77,0,.175,1)',fill:'forwards'}),2900)}later(()=>$('shotbox').innerHTML='',3300)}
  if(k==='heart'){$('box').textContent='❤️';$('box').parentNode.classList.add('full');later(()=>{$('box').textContent='Message';$('box').parentNode.classList.remove('full');const p=document.createElement('p');p.className='me love';p.textContent='❤️';$('talk2').append(p);while($('talk2').children.length>4)$('talk2').firstChild.remove()},1000)}
  if(k==='triangle'){$('recui').classList.add('on');later(()=>$('recui').classList.remove('on'),3000)}
  if(k==='z'){$('off').classList.add('on');later(()=>$('off').classList.remove('on'),1900)}}
let taught=null,tries=[],pen=null;
const tiles=on=>$('shapes').innerHTML=TILE.map(([k,n,d])=>{const p=k==='yours'?taught:SH[k];return`<button type="button" data-k="${k}" aria-pressed="${k===on}" class="${p?'':'none'}"><svg viewBox="0 0 100 100"><path d="${p?line(fit(p,50,50,76)):'M14 50A36 36 0 1 1 86 50A36 36 0 1 1 14 50'}"/></svg>${n}<small>${k==='yours'&&taught?'Learned':d}</small></button>`}).join('');
tiles();
const say=t=>$('said').innerHTML=t;
// same line? compares position along the line, in either direction and, for closed shapes, from any start
const same=(p,q)=>{const a=fit(even(p,true),0,0,1),b=fit(even(q,true),0,0,1),shut=Math.hypot(b[0][0]-b[N-1][0],b[0][1]-b[N-1][1])<.28;let best=9;for(const c of[b,[...b].reverse()])for(let o=0;o<(shut?N:1);o+=2){let d=0;for(let i=0;i<N;i++)d+=Math.hypot(a[i][0]-c[(i+o)%N][0],a[i][1]-c[(i+o)%N][1]);best=Math.min(best,d/N)}return best<.13};
function judge(pts){
  const xs=pts.map(p=>p[0]),ys=pts.map(p=>p[1]);if(Math.max(Math.max(...xs)-Math.min(...xs),Math.max(...ys)-Math.min(...ys))<16)return say('A little bigger');
  if(taught&&same(taught,pts)){tiles('yours');return say('That’s <b>your shape</b>. In Rim you choose what it does')}
  const k=tries.length?null:name(pts);if(k){tiles(k);act(k);return say(DO[k])}
  if(tries.length&&!same(tries[0],pts)){return say('That one looked different. Draw the first shape again')}
  tries.push(pts);tiles();
  if(tries.length<3)return say(tries.length===1?'A new shape. Draw it <b>two more times</b>':'Got it. <b>Once more</b>');
  taught=tries[0];tries=[];tiles('yours');say('<b>Learned.</b> Draw it again and see')}
const slate=$('slate'),spot=e=>{const r=slate.getBoundingClientRect();return[clamp((e.clientX-r.left)/r.width)*160,clamp((e.clientY-r.top)/r.height)*100]};
const show=p=>{$('ink').setAttribute('d',p.length?line(p):'');const q=p.at(-1);if(q){$('nib').setAttribute('cx',q[0]);$('nib').setAttribute('cy',q[1])}$('nib').style.opacity=q?1:0};
let ghost=0,show1=true;
slate.addEventListener('pointerdown',e=>{if(e.button||pen)return;document.querySelectorAll('.tryd').forEach(t=>t.classList.add('tried'));show1=false;calmDown();cancelAnimationFrame(ghost);slate.setPointerCapture(e.pointerId);pen=[spot(e)];show(pen)});
slate.addEventListener('pointermove',e=>{if(!pen)return;pen.push(spot(e));show(pen)});
const done=()=>{if(!pen)return;const p=pen;pen=null;$('nib').style.opacity=0;judge(p)};slate.addEventListener('pointerup',done);slate.addEventListener('pointercancel',done);
function demo(k){calmDown();const src=k==='yours'?taught:SH[k];if(!src)return say('Draw any shape with one line, three times');tries=[];const p=fit(src,80,50,60);cancelAnimationFrame(ghost);tiles(k);const end=()=>{$('nib').style.opacity=0;say(k==='yours'?'That’s <b>your shape</b>':DO[k]);act(k)};if(calm){show(p);return end()}
  const t0=performance.now();const f=now=>{const t=clamp((now-t0)/800);show(along(p,1-(1-t)**2));if(t<1)ghost=requestAnimationFrame(f);else end()};ghost=requestAnimationFrame(f)}
$('shapes').addEventListener('click',e=>{const b=e.target.closest('button');if(b){show1=false;const k=b.dataset.k;demo(k);$('shapes').querySelector(`[data-k="${k}"]`).focus({preventScroll:true})}});
if(!calm){const o=new IntersectionObserver(e=>{if(e[0].isIntersecting){o.disconnect();['square','heart','triangle','z'].forEach((k,i)=>setTimeout(()=>{if(show1)demo(k)},i*4300))}},{threshold:.7});o.observe(slate)}

heroH=$('words').offsetHeight;sayH=says[0].parentNode.offsetHeight;frame();onScroll();loadMac();
}

// ---- Download: the file comes from GitHub, and a thank-you appears (the install steps are in the Rim.dmg window) ----
// A phone can't open a Mac app, so there the same buttons send the page to your Mac (AirDrop, Messages, Notes…).
const toMac=matchMedia('(max-width: 860px) and (pointer: coarse)').matches&&!!navigator.share;
if(toMac)for(const a of document.querySelectorAll('[data-get]')){
  a.querySelector('span').textContent=a.id==='get'?'Send to Mac':'Send to my Mac';a.querySelector('.arrow').setAttribute('d','M12 15V4M7.5 8.5L12 4l4.5 4.5');
  a.addEventListener('click',e=>{e.preventDefault();navigator.share({title:'Rim for Mac',url:new URL('./',location.href).href}).catch(()=>{})})}
else for(const a of document.querySelectorAll('[data-get]'))a.addEventListener('click',()=>setTimeout(()=>{if(first.open)return;first.showModal();celebrate()},350));
first.addEventListener('click',e=>{if(e.target===first)first.close()});
first.addEventListener('close',()=>{clearTimeout(party);ticks.replaceChildren()});
// The marks of the rim fly off the card once, when the line has gone all the way round.
let party;const ticks=document.getElementById('ticks');
function celebrate(){
  clearTimeout(party);if(matchMedia('(prefers-reduced-motion: reduce)').matches)return;
  party=setTimeout(()=>{
    const w=first.offsetWidth,h=first.offsetHeight,all=2*(w+h),n=innerWidth<700?44:72,last=1.7,r=(a,b)=>a+Math.random()*(b-a);
    for(let i=0;i<n;i++){
      let p=(i+Math.random()*.8)/n*all,x,y;
      if(p<w){x=p;y=0}else if((p-=w)<h){x=w;y=p}else if((p-=h)<w){x=w-p;y=h}else{x=0;y=h-(p-w)}
      const out=Math.atan2((y-h/2)*w/h,x-w/2)+r(-.6,.6),far=r(70,190),spin=r(-5,5),t=document.createElement('i');if(i%3===0)t.className='lite';
      ticks.append(t);
      const f=[];for(let k=0;k<=10;k++){const s=k/10*last,d=far*(1-Math.exp(-3*s));f.push({transform:`translate(${x+Math.cos(out)*d}px,${y+Math.sin(out)*d+75*s*s}px) rotate(${out+spin*s}rad)`,opacity:1-(k/10)**3})}
      t.animate(f,{duration:last*1000,fill:'forwards'}).onfinish=()=>t.remove();
    }
  },1080);
}
