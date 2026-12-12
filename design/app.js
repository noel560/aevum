const $=(s,r=document)=>r.querySelector(s),$$=(s,r=document)=>[...r.querySelectorAll(s)],root=document.documentElement;
const mem={};
const store={get(k,d){try{return localStorage.getItem('aevum2-'+k)??mem[k]??d}catch(e){return mem[k]??d}},set(k,v){mem[k]=String(v);try{localStorage.setItem('aevum2-'+k,v)}catch(e){}}};

/* egységes ikonkészlet: 24-es rács, azonos vonalvastagság */
const P={search:'<circle cx="11" cy="11" r="6.5"/><path d="M16 16l4 4"/>',wifi:'<path d="M3 9.5a13 13 0 0 1 18 0M6.5 13a8 8 0 0 1 11 0M10 16.5a3 3 0 0 1 4 0"/><path d="M12 19.5h0"/>',bt:'<path d="M7 8l10 8-5 4V4l5 4L7 16"/>',volume:'<path d="M4 9.5h3.5L12 6v12l-4.5-3.5H4zM16 9.5a4 4 0 0 1 0 5M18.5 7a8 8 0 0 1 0 10"/>',sliders:'<path d="M4 8h9M19 8h1M4 16h1M11 16h9"/><circle cx="16" cy="8" r="2.5"/><circle cx="8" cy="16" r="2.5"/>',sun:'<circle cx="12" cy="12" r="4"/><path d="M12 2.5v2M12 19.5v2M2.5 12h2M19.5 12h2M5 5l1.5 1.5M17.5 17.5L19 19M19 5l-1.5 1.5M6.5 17.5L5 19"/>',moon:'<path d="M19 14.5A8 8 0 0 1 9.5 5a8 8 0 1 0 9.5 9.5z"/>',contrast:'<circle cx="12" cy="12" r="8"/><path d="M12 4a8 8 0 0 1 0 16z" fill="currentColor"/>',bell:'<path d="M6 16V11a6 6 0 0 1 12 0v5l1.5 2h-15zM10 21h4"/>',camera:'<path d="M4 8h3l2-2.5h6L17 8h3v11H4z"/><circle cx="12" cy="13" r="3.5"/>',lock:'<rect x="5" y="11" width="14" height="9" rx="2.5"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/>',power:'<path d="M12 3v8M7 6.5a8 8 0 1 0 10 0"/>',folder:'<path d="M3.5 7.5a2 2 0 0 1 2-2h4l2 2.5h7a2 2 0 0 1 2 2V17a2 2 0 0 1-2 2h-13a2 2 0 0 1-2-2z"/>',globe:'<circle cx="12" cy="12" r="8.5"/><path d="M3.5 12h17M12 3.5c3 3 3 14 0 17M12 3.5c-3 3-3 14 0 17"/>',bag:'<path d="M5.5 8.5h13l-.8 11h-11.4zM9 10V7a3 3 0 0 1 6 0v3"/>',gear:'<circle cx="12" cy="12" r="3"/><path d="M12 3l1.5 2.6 3-.2.9 2.9 2.6 1.5-1 2.2 1 2.2-2.6 1.5-.9 2.9-3-.2L12 21l-1.5-2.6-3 .2-.9-2.9L4 14.2 5 12 4 9.8l2.600-1.500.9-2.900 3 .2z"/>',term:'<path d="M5 7l5 5-5 5M12.500 17.500H19"/>',image:'<rect x="4" y="5" width="16" height="14" rx="3"/><circle cx="9" cy="10" r="1.500"/><path d="M5 18l5-5 3 3 3-3 4 4"/>',music:'<path d="M9 17.500V6l10-2v11.500"/><circle cx="6.500" cy="17.500" r="2.500"/><circle cx="16.500" cy="15.500" r="2.500"/>',mail:'<rect x="3.500" y="5.500" width="17" height="13" rx="3"/><path d="M4.500 8l7.500 5.500L19.500 8"/>',calc:'<rect x="5" y="3.500" width="14" height="17" rx="3"/><path d="M8.500 8h7M9 12.500h0M12 12.500h0M15 12.500h0M9 16h0M12 16h0M15 16h0"/>',trash:'<path d="M4.500 7h15M9.500 7V4.500h5V7M6.500 7l1 12.500h9l1-12.500M10 11v5M14 11v5"/>',grid:'<rect x="4" y="4" width="6.500" height="6.500" rx="2"/><rect x="13.500" y="4" width="6.500" height="6.500" rx="2"/><rect x="4" y="13.500" width="6.500" height="6.500" rx="2"/><rect x="13.500" y="13.500" width="6.500" height="6.500" rx="2"/>',logo:'<path d="M4.500 19L12 4.500 19.500 19M8 14.500c2.500-2 5.500 2 8 0"/>',refresh:'<path d="M19 8a8 8 0 1 0 1 6M20 4v5h-5"/>',info:'<circle cx="12" cy="12" r="8.500"/><path d="M12 11v5M12 8h0"/>',dock:'<rect x="3.500" y="5" width="17" height="14" rx="3"/><path d="M8 15.500h8"/>',clock:'<circle cx="12" cy="12" r="8.500"/><path d="M12 7.500V12l3 2"/>',down:'<path d="M12 4v11M7.500 11l4.500 4.500L16.500 11M5 20h14"/>',file:'<path d="M7 3.500h7l4.500 4.500v12.500H7zM14 3.500V8h4.500"/>',left:'<path d="M14.500 6l-6 6 6 6"/>',right:'<path d="M9.500 6l6 6-6 6"/>',x:'<path d="M6 6l12 12M18 6L6 18"/>',minus:'<path d="M5 12h14"/>',plus:'<path d="M12 5v14M5 12h14"/>',next:'<path d="M5 6l8 6-8 6zM14 6l8 6-8 6z"/>',prev:'<path d="M19 6l-8 6 8 6zM10 6l-8 6 8 6z"/>',play:'<path d="M8 5l11 7-11 7z"/>'};
const svg=n=>`<svg class="i" viewBox="0 0 24 24">${P[n]}</svg>`;

const APPS={files:['Fájlok','folder','#6fd0ff','#1565e8'],web:['Böngésző','globe','#4fe3c8','#0a78d0'],store:['Áruház','bag','#62b6ff','#3b45e0'],mail:['Levelek','mail','#7fd8ff','#2378f0'],photos:['Képek','image','#ffc35c','#f0567a'],music:['Zene','music','#ff8aa8','#d92f6c'],calc:['Számológép','calc','#ffb257','#ea6a12'],term:['Terminál','term','#47506e','#0f1326'],settings:['Gépház','gear','#c3ccdd','#5a6685']};
const appIcon=k=>{const a=APPS[k]||['Kuka','trash','#eef2fa','#9aa6c0'];return `<span class="app-ic" style="--a:${a[2]};--b:${a[3]}">${svg(a[1])}</span>`};
const folderIcon=g=>`<svg class="big" viewBox="0 0 72 60"><path d="M4 12a7 7 0 0 1 7-7h15l7 7h28a7 7 0 0 1 7 7v30a7 7 0 0 1-7 7H11a7 7 0 0 1-7-7z" fill="#2f7ff0"/><path d="M4 22a6 6 0 0 1 6-6h52a6 6 0 0 1 6 6v27a7 7 0 0 1-7 7H11a7 7 0 0 1-7-7z" fill="#72b4ff"/><path d="M10 17h52" stroke="#fff" stroke-opacity=".7" stroke-width="1.500"/>${g?`<g transform="translate(24 24)" fill="none" stroke="#1d66cf" stroke-width="1.800" stroke-linecap="round" stroke-linejoin="round">${P[g]}</g>`:''}</svg>`;
const fileIcon=()=>`<svg class="big" viewBox="0 0 72 60"><path d="M18 8a5 5 0 0 1 5-5h20l13 13v36a5 5 0 0 1-5 5H23a5 5 0 0 1-5-5z" fill="#f7f9ff" stroke="#b9c4de"/><path d="M43 3v13h13" fill="#dbe4f6"/><path d="M26 27h22M26 35h22M26 43h14" stroke="#9aa8c8" stroke-width="2.500" stroke-linecap="round"/></svg>`;

const TREE={'Kezdőlap':[['Dokumentumok','file'],['Letöltések','down'],['Képek','image'],['Zene','music'],['jegyzet.txt']],'Dokumentumok':[['Projektek','folder'],['tervek.pdf'],['jegyzet.txt']],'Letöltések':[['aevum.iso']],'Képek':[['hajnal.png'],['este.png']],'Zene':[],'Projektek':[['aevum.md']]};
const group=(...r)=>`<div class="group">${r.join('')}</div>`;
const row=(title,sub,end='',start='')=>`<div class="row">${start}<div><b>${title}</b>${sub?`<small>${sub}</small>`:''}</div>${end}</div>`;
const sw=(k,d)=>`<button class="sw" role="switch" data-sw="${k}" aria-label="${k}" aria-checked="${store.get(k,d)==='1'}"></button>`;
const range=(k,min,max,d,label)=>`<input type="range" data-range="${k}" min="${min}" max="${max}" value="${store.get(k,d)}" aria-label="${label}">`;
const modeChoices=()=>`<div class="choices">${[['light','Világos','#8fc4ff,#e8e4ff','rgba(255,255,255,.85)'],['dark','Sötét','#10146a,#3a2a9a','rgba(20,24,44,.9)']].map(m=>`<button class="choice mini" data-mode="${m[0]}"><i style="background:linear-gradient(150deg,${m[2]});--w:${m[3]}"></i>${m[1]}</button>`).join('')}</div>`;
const accents=()=>`<span class="dots">${['#1677ff','#7c5cff','#e5467e','#f07b12','#0f9f8c'].map(c=>`<button style="--c:${c}" data-accent="${c}" aria-label="Kiemelőszín ${c}"></button>`).join('')}</span>`;

const SET=[['wifi','Wi-Fi','#1677ff'],['bt','Bluetooth','#1677ff'],['contrast','Megjelenés','#2b3148'],['image','Háttérkép','#12a5b8'],['dock','Asztal és dokk','#5b50d6'],['volume','Hang','#e5467e'],['refresh','Frissítés','#1f9d55'],['info','Névjegy','#7b859c']];
const PAGES={
'Wi-Fi':()=>group(row('Wi-Fi','Bekapcsolva',sw('wifi','1')))+'<h3>Hálózatok</h3>'+group(row('Otthon','Csatlakoztatva',svg('wifi')),row('Vendég','Jelszóval védett','<button class="btn alt" data-toast="Csak látványterv, nincs valódi hálózat.">Csatlakozás</button>')),
'Bluetooth':()=>group(row('Bluetooth','Bekapcsolva',sw('bt','1')))+'<h3>Eszközök</h3>'+group(row('Fejhallgató','Csatlakoztatva'),row('Egér','Párosítva')),
'Megjelenés':()=>modeChoices()+'<h3>Stílus</h3>'+group(row('Kiemelőszín','',accents()),row('Üveg sűrűsége','Kisebb érték: jobban átlátszik',range('tint',15,85,50,'Üveg sűrűsége')),row('Elmosás','',range('blur',0,60,30,'Elmosás'))),
'Háttérkép':()=>`<div class="choices">${[['aevum','Hullám','url(wallpapers/light.jpg),linear-gradient(160deg,#58a6e0,#1c4fe0)'],['dawn','Hajnal','linear-gradient(160deg,#a9c8ff,#f4c4e0,#ffc7a1)'],['mint','Menta','linear-gradient(160deg,#dff6ee,#8fd8d0,#4a9ee0)']].map(w=>`<button class="choice" data-wallpick="${w[0]}"><i style="background-image:${w[2]}"></i>${w[1]}</button>`).join('')}</div>`,
'Asztal és dokk':()=>group(row('Dokk mérete','',range('dock',40,62,50,'Dokk mérete')),row('Nagyítás a dokkon','Az ikon megnő, ha fölé viszed az egeret',sw('magnify','1')),row('Ablakgombok helye','',`<span class="seg"><button data-side="left">Bal</button><button data-side="right">Jobb</button></span>`)),
'Hang':()=>group(row('Hangerő','',range('vol',0,100,60,'Hangerő')),row('Rendszerhangok','',sw('sounds','1'))),
'Frissítés':()=>group(row('A rendszer naprakész','Minden frissítés előtt automatikus mentés készül.','<button class="btn" data-toast="Nincs új frissítés.">Keresés</button>'),row('Előző állapot','Ha egy frissítés elront valamit','<button class="btn alt" data-toast="A valódi rendszerben ez a legutóbbi mentést állítaná vissza.">Visszaállítás</button>')),
'Névjegy':()=>group(row('Aevum 0.1','Látványterv. Arch alap, KWin és saját shell.','<button class="btn alt" data-act="welcome">Üdvözlő megnyitása</button>','<img src="logo/aevum-mark.svg" alt="" width="44" height="44">'))+'<h3>Rendszerképernyők bemutatása</h3>'+group(row('Telepítő','A nyelvtől az újraindításig','<button class="btn alt" data-act="install">Megnyitás</button>'),row('Indítás és bejelentkezés','','<button class="btn alt" data-act="boot">Lejátszás</button>'),row('Zárképernyő','','<button class="btn alt" data-act="lock">Zárolás</button>'))};

let mail='Üdvözöl az Aevum',expr='0';
const VIEWS={
files:{side:'<h3>Kedvencek</h3>'+[['folder','Kezdőlap'],['trash','Kuka'],['file','Dokumentumok'],['down','Letöltések'],['image','Képek'],['music','Zene']].map(x=>[x[1],svg(x[0]),x[1]]).map(([p,i,t])=>`<button data-go="${p}">${i}<span class="t">${t}</span></button>`).join(''),start:'Kezdőlap',
 page:p=>p==='Kuka'?trashPage():TREE[p].length?`<div class="grid">${TREE[p].map(([n,g])=>g?`<button class="file" data-go="${n}">${folderIcon(g)}${n}</button>`:`<button class="file" data-file="${n}" data-toast="${n}: minta fájl.">${fileIcon()}${n}</button>`).join('')}</div>`:'<small>Ez a mappa üres. Húzz ide fájlokat.</small>'},
settings:{side:SET.map(([i,n,c])=>`<button data-go="${n}"><span class="chip" style="--c:${c}">${svg(i)}</span><span class="t">${n}</span></button>`).join(''),start:'Megjelenés',page:p=>PAGES[p]()},
store:{side:['Felfedezés','Telepítve'].map((n,i)=>`<button data-go="${n}">${svg(i?'down':'bag')}<span class="t">${n}</span></button>`).join(''),start:'Felfedezés',
 page:p=>p==='Telepítve'?group(...['files','photos','music'].map(k=>row(APPS[k][0],'A rendszer része','',appIcon(k)))):group(...[['web','Firefox','Webböngésző'],['music','VLC','Zene és videó'],['photos','GIMP','Képszerkesztő'],['mail','Thunderbird','Levelezés']].map(a=>row(a[1],a[2],`<button class="btn" data-install="${a[1]}">${store.get('app-'+a[1])?'Megnyitás':'Telepítés'}</button>`,appIcon(a[0]))))},
web:{start:'Új lap',page:()=>`<div style="max-width:420px;margin:50px auto;text-align:center"><h2>Hova menjünk?</h2><label class="field" style="margin-top:16px">${svg('search')}<input placeholder="Keresés vagy webcím" aria-label="Keresés vagy webcím"></label></div>`},
mail:{side:['Üdvözöl az Aevum','Frissítési napló'].map(n=>`<button data-go="${n}">${svg('mail')}<span class="t">${n}</span></button>`).join(''),start:'Üdvözöl az Aevum',page:p=>`<p>${p==='Frissítési napló'?'0.1: elkészült az első látványterv.':'Itt kezdheted a beállítást. A Gépházban bármit átállíthatsz.'}</p>`},
photos:{start:'Képek',page:()=>`<div class="grid" style="grid-template-columns:repeat(auto-fill,minmax(180px,1fr))">${['light','dark'].map(n=>`<div class="shot" style="background-image:url(wallpapers/${n}.jpg),linear-gradient(150deg,#3aa0e8,#1b2f9a)"></div>`).join('')}</div>`},
music:{start:'Zene',page:()=>`<div class="player"><div class="cover"></div><div><h2>Mintaszám</h2><small>Ismeretlen előadó</small></div><div>${['prev','play','next'].map(i=>`<button class="round" aria-label="${i}" data-toast="A lejátszó csak látványterv.">${svg(i)}</button>`).join('')}</div></div>`},
calc:{start:'Számológép',narrow:true,page:()=>`<div class="calc"><output>${expr}</output>${['C','( )','%','÷','7','8','9','×','4','5','6','−','1','2','3','+','±','0',',','='].map(k=>`<button data-key="${k}" class="${'÷×−+='.includes(k)?'op':''}">${k}</button>`).join('')}</div>`},
term:{start:'Terminál',page:()=>termPage()}};

/* ablakok */
let z=10,cascade=0;const wins={};
const dockBtn=k=>$(`#dock [data-open="${k}"]`);
function toDock(w,k){const b=(dockBtn(k)||$('#dock button')).getBoundingClientRect(),x=b.left+b.width/2-(w.offsetLeft+w.offsetWidth/2),y=b.top-(w.offsetTop+w.offsetHeight/2);w.style.translate=`${x}px ${y}px`}
function openApp(k,page){
  closePops();
  let o=wins[k];
  if(!o){
    const v=VIEWS[k],w=document.createElement('article');
    w.className='win glass hidden'+(v.side?'':' solid')+(v.narrow?' narrow':'')+(k==='term'?' terminal':'');
    w.innerHTML=`${v.side?`<aside class="side">${v.side}</aside>`:''}<section class="pane"><header class="bar">
    ${v.side?`<span class="nav"><button data-hist="-1" aria-label="Vissza">${svg('left')}</button><button data-hist="1" aria-label="Előre">${svg('right')}</button></span>`:''}<h2></h2>${k==='term'?`<button class="tbtn" data-tab="new" aria-label="Új lap" title="Új lap">${svg('plus')}</button>`:''}
    <span class="lights"><button data-win="min" style="--c:#febc2e" aria-label="Kis méret">${svg('minus')}</button><button data-win="max" style="--c:#28c840" aria-label="Teljes méret">${svg('plus')}</button><button data-win="close" style="--c:#ff5f57" aria-label="Bezárás">${svg('x')}</button></span></header><div class="content"></div></section>`;
    w.dataset.app=k;$('#wins').append(w);
    o=wins[k]={el:w,hist:[v.start],at:0};
    const c=cascade++%4;
    w.style.left=Math.max(8,(innerWidth-w.offsetWidth)/2+(c-1)*30)+'px';
    w.style.top=Math.max(50,(innerHeight-w.offsetHeight)/2-30+c*18)+'px';
    render(k);toDock(w,k);w.offsetWidth;
    const bar=$('.bar',w);
    bar.onpointerdown=e=>{if(e.target.closest('button')||w.classList.contains('max'))return;
      if(w.classList.contains('snap')){const r=e.clientX-w.offsetLeft,full=w.offsetWidth;w.classList.add('drag');w.classList.remove('snap','snap-l','snap-r');w.style.left=e.clientX-r/full*w.offsetWidth+'px'}
      const x=e.clientX-w.offsetLeft,y=e.clientY-w.offsetTop;bar.setPointerCapture(e.pointerId);w.classList.add('drag');let zone='';
      bar.onpointermove=m=>{w.style.left=Math.min(innerWidth-90,Math.max(90-w.offsetWidth,m.clientX-x))+'px';w.style.top=Math.min(innerHeight-140,Math.max(46,m.clientY-y))+'px';
        zone=innerWidth<=640?'':m.clientX<12?'l':m.clientX>innerWidth-12?'r':m.clientY<46?'t':'';$('#snap').className=zone?'on '+zone:''};
      bar.onpointerup=()=>{bar.onpointermove=null;w.classList.remove('drag');$('#snap').className='';if(zone==='t')w.classList.add('max');else if(zone)w.classList.add('snap','snap-'+zone)}};
    bar.ondblclick=e=>{if(!e.target.closest('button'))w.classList.toggle('max')};
    w.addEventListener('pointerdown',()=>front(k));
    const d=dockBtn(k);if(d){d.classList.add('hop');setTimeout(()=>d.classList.remove('hop'),600)}
  }
  if(page&&o.hist[o.at]!==page)go(k,page);
  o.el.classList.remove('hidden');o.el.style.translate='';front(k);
}
function front(k){wins[k].el.style.zIndex=++z;sync()}
function topWin(){return Object.keys(wins).filter(k=>!wins[k].el.classList.contains('hidden')).sort((a,b)=>wins[b].el.style.zIndex-wins[a].el.style.zIndex)[0]}
function minimize(k){const w=wins[k].el;toDock(w,k);w.classList.add('hidden');sync()}
function closeWin(k){const w=wins[k].el;delete wins[k];w.classList.add('closing');setTimeout(()=>w.remove(),280);sync()}
function render(k){
  const o=wins[k],w=o.el,p=o.hist[o.at],c=$('.content',w);
  $('h2',w).textContent=k==='term'?'noel@aevum: '+tabs[tab].dir:p;c.innerHTML=VIEWS[k].page(p);c.classList.remove('in');c.offsetWidth;c.classList.add('in');
  $$('.side [data-go]',w).forEach(b=>b.classList.toggle('sel',b.dataset.go===p));
  $$('[data-hist]',w).forEach(b=>b.disabled=b.dataset.hist<0?o.at===0:o.at===o.hist.length-1);
  sync();
}
function go(k,p){const o=wins[k];if(o.hist[o.at]===p)return;o.hist=o.hist.slice(0,o.at+1);o.hist.push(p);o.at++;render(k)}

/* állapot -> felület */
function apply(){
  const s=root.style;
  s.setProperty('--accent',store.get('accent','#1677ff'));s.setProperty('--tint',store.get('tint',50)/100);s.setProperty('--blur',store.get('blur',30)+'px');
  if(innerWidth>640)s.setProperty('--dock',store.get('dock',50)+'px');
  root.dataset.buttons=store.get('buttons','right');root.dataset.wall=store.get('wall','aevum');
  $('#night').style.opacity=store.get('night')==='1'?.25:0;
  $('#dim').style.opacity=(100-store.get('bright',100))/140;
  sync();
}
function sync(){
  const t=root.dataset.theme,k=topWin();
  $('#appName').textContent=k?APPS[k][0]:'Asztal';
  $$('#dock [data-open]').forEach(b=>{b.classList.toggle('run',!!wins[b.dataset.open]);b.classList.toggle('act',b.dataset.open===k)});
  Object.entries(wins).forEach(([n,o])=>o.el.classList.toggle('front',n===k));
  $$('[data-mode]').forEach(b=>b.classList.toggle('sel',b.dataset.mode===t));
  $$('[data-accent]').forEach(b=>b.classList.toggle('sel',b.dataset.accent===store.get('accent','#1677ff')));
  $$('[data-wallpick]').forEach(b=>b.classList.toggle('sel',b.dataset.wallpick===store.get('wall','aevum')));
  $$('[data-side]').forEach(b=>b.classList.toggle('sel',b.dataset.side===store.get('buttons','right')));
  $$('[data-sw]').forEach(b=>b.setAttribute('aria-checked',store.get(b.dataset.sw,['wifi','bt','magnify','sounds'].includes(b.dataset.sw)?'1':'0')==='1'));
  $$('[data-toggle]').forEach(b=>b.setAttribute('aria-pressed',b.dataset.toggle==='dark'?t==='dark':store.get(b.dataset.toggle,['wifi','bt'].includes(b.dataset.toggle)?'1':'0')==='1'));
  $$('input[type=range]').forEach(r=>r.style.setProperty('--p',(r.value-r.min)/(r.max-r.min)*100+'%'));
}
function setTheme(t){const f=()=>{root.dataset.theme=t;store.set('theme',t);sync()};
  document.startViewTransition&&!matchMedia('(prefers-reduced-motion:reduce)').matches?document.startViewTransition(f):f()}

/* felugró elemek */
function closePops(){$$('.pop,.menu,#cmd').forEach(e=>e.classList.remove('on'));$$('[data-pop]').forEach(b=>b.classList.remove('open'))}
function togglePop(id,btn){const el=$('#'+id),was=el.classList.contains('on');closePops();if(!was){el.classList.add('on');btn&&btn.classList.add('open');if(id==='launch'){$('#lq').value='';filter('');setTimeout(()=>$('#lq').focus(),60)}}}
let tt;function toast(m){const t=$('#toast');t.innerHTML=`${svg('bell')}<span>${m}</span>`;t.classList.add('on');clearTimeout(tt);tt=setTimeout(()=>t.classList.remove('on'),3200)}
function menu(x,y,items){closePops();const m=$('#menu');m.innerHTML=items.map(i=>i?`<button ${i[2]}>${svg(i[0])}${i[1]}</button>`:'<hr>').join('');m.classList.add('on');
  m.style.left=Math.min(x,innerWidth-m.offsetWidth-8)+'px';m.style.top=Math.min(y,innerHeight-m.offsetHeight-8)+'px'}

/* keresősáv */
let found=[],sel=0;
const COMMANDS=[...Object.keys(APPS).map(k=>[APPS[k][0],'Alkalmazás',appIcon(k),()=>openApp(k)]),
  ...SET.map(([i,n,c])=>[n,'Beállítás',`<span class="app-ic" style="--a:${c};--b:${c};width:28px;height:28px">${svg(i)}</span>`,()=>openApp('settings',n)]),
  ['Világos vagy sötét mód','Parancs',appIcon('settings'),()=>setTheme(root.dataset.theme==='dark'?'light':'dark')],
  ['Képernyő zárolása','Parancs',appIcon('settings'),()=>lock()],
  ['Aevum telepítése','Parancs',appIcon('store'),()=>installer(0)],
  ['Leállítás vagy újraindítás','Parancs',appIcon('settings'),()=>powerDialog()]];
function search(q){found=COMMANDS.filter(c=>c[0].toLowerCase().includes(q.toLowerCase())).slice(0,6);sel=0;draw()}
function draw(){$('#results').innerHTML=found.length?found.map((c,i)=>`<li data-run="${i}" class="${i===sel?'sel':''}">${c[2]}<span>${c[0]}</span><em>${c[1]}</em></li>`).join(''):'<li>Nincs találat. Próbáld az alkalmazás nevét.</li>'}
function run(i){const c=found[i];if(!c)return;closePops();c[3]()}
function openCmd(){closePops();$('#cmd').classList.add('on');$('#cq').value='';search('');setTimeout(()=>$('#cq').focus(),60)}
function filter(v){$$('#apps button').forEach(b=>b.hidden=!b.textContent.toLowerCase().includes(v.toLowerCase()))}

/* zárképernyő és üdvözlő */
let step=0;
function wizard(n){step=n;const s=[
  ['Üdvözöl az Aevum','Három rövid lépés, és kész is vagy.',''],
  ['Világos vagy sötét?','Később a Gépházban bármikor átállíthatod.',modeChoices()],
  ['Melyik a kedvenc színed?','Ezt kapják a gombok és a kijelölések.',`<div>${accents()}</div>`],
  ['Minden készen áll','A keresőt a Ctrl+K nyitja meg.','']][n];
  $('#wiz').innerHTML=`${n===0||n===3?`<div class="brand">${logo()}</div>`:''}<h2>${s[0]}</h2><p>${s[1]}</p>${s[2]}<footer>${n?'<button class="btn alt" data-step="-1">Vissza</button>':''}<button class="btn" data-step="1">${n===3?'Kezdjük':'Tovább'}</button></footer>`;
  closePops();$('#welcome').classList.add('on');sync()}

/* számológép (saját kiértékelő) */
function calc(expression){const t=expression.replace(/,/g,'.').match(/\d+\.?\d*|[()+−×÷%]/g)||[];let i=0;
  const atom=()=>{let x=t[i++];if(x==='−')return -atom();if(x==='('){const v=sum();i++;return v}let v=parseFloat(x);while(t[i]==='%'){i++;v/=100}return v};
  const prod=()=>{let v=atom();while(t[i]==='×'||t[i]==='÷'){const o=t[i++],b=atom();v=o==='×'?v*b:v/b}return v};
  const sum=()=>{let v=prod();while(t[i]==='+'||t[i]==='−'){const o=t[i++],b=prod();v=o==='+'?v+b:v-b}return v};
  const v=sum();return Number.isFinite(v)?String(+v.toPrecision(12)).replace('.',',').replace('-','−'):'Hiba'}
function key(k){if(expr==='Hiba')expr='0';
  if(k==='C')expr='0';else if(k==='=')expr=calc(expr);else if(k==='±')expr=expr[0]==='−'?expr.slice(1):'−'+expr;
  else if(k==='( )'){const open=expr.split('(').length>expr.split(')').length;expr=open&&/[\d)%]$/.test(expr)?expr+')':(expr==='0'?'(':expr+'(')}
  else expr=expr==='0'&&/\d/.test(k)?k:expr+k;
  $('.calc output').textContent=expr}

/* felépítés */
$('#sysBtn').innerHTML=svg('logo');
$$('[data-icon]').forEach(e=>e.innerHTML=svg(e.dataset.icon));
const dockApps=['files','web','store','mail','photos','music','calc','term','settings'];
$('#dock').innerHTML=`<button data-pop="launch" data-tip="Indítópult" aria-label="Indítópult"><span class="app-ic" style="--a:#8fe0ff;--b:#4a3fd8">${svg('grid')}</span></button>`+dockApps.map(k=>`<button data-open="${k}" data-tip="${APPS[k][0]}" aria-label="${APPS[k][0]}" class="${['mail','photos','music','calc'].includes(k)?'opt':''}">${appIcon(k)}</button>`).join('')+`<hr><button data-act="trash" data-tip="Kuka" aria-label="Kuka">${appIcon('trash')}</button>`;
$('#apps').innerHTML=Object.keys(APPS).map(k=>`<button data-open="${k}">${appIcon(k)}<span>${APPS[k][0]}</span></button>`).join('');
$('#sys').innerHTML=`<button data-go-app="Névjegy">${svg('info')}Az Aevum névjegye</button><button data-open="settings">${svg('gear')}Gépház</button><hr><button data-act="lock">${svg('lock')}Zárolás</button><button data-act="power">${svg('power')}Leállítás</button>`;
const cap=(k,i,t,s)=>`<button class="cap glass" data-toggle="${k}"><i>${svg(i)}</i><span>${t}<small>${s}</small></span></button>`;
const orb=(k,i,l,attr)=>`<button class="orb glass" ${attr||`data-toggle="${k}"`} aria-label="${l}" title="${l}">${svg(i)}</button>`;
$('#cc').innerHTML=cap('wifi','wifi','Wi-Fi','Otthon')+cap('bt','bt','Bluetooth','Fejhallgató')+orb('dark','contrast','Sötét mód')+orb('night','moon','Éjszakai fény')+orb('dnd','bell','Ne zavarj')+orb('', 'camera','Képernyőkép','data-toast="A képernyőkép a Képek mappába kerülne."')+
 `<div class="card glass">Fényerő<div class="slider">${svg('sun')}${range('bright',30,100,100,'Fényerő')}</div></div><div class="card glass">Hangerő<div class="slider">${svg('volume')}${range('vol',0,100,60,'Hangerő')}</div></div>`;
(()=>{const d=new Date(),y=d.getFullYear(),m=d.getMonth(),lead=(new Date(y,m,1).getDay()+6)%7,n=new Date(y,m+1,0).getDate();
$('#cal').innerHTML=`<div class="note">${appIcon('mail')}<div><b>Üdvözöl az Aevum</b><small>Nézz körül a Gépházban.</small></div></div><div class="note">${appIcon('store')}<div><b>Minden naprakész</b><small>Nincs teendőd.</small></div></div><h3>${d.toLocaleDateString('hu',{year:'numeric',month:'long'})}</h3><div class="days">${['H','K','Sze','Cs','P','Szo','V'].map(x=>`<span class="h">${x}</span>`).join('')}${'<span></span>'.repeat(lead)}${Array.from({length:n},(_,i)=>`<span class="${i+1===d.getDate()?'now':''}">${i+1}</span>`).join('')}</div>`})();
function tick(){const d=new Date(),t=d.toLocaleTimeString('hu',{hour:'2-digit',minute:'2-digit'});
  $('#clock').textContent=d.toLocaleDateString('hu',{month:'short',day:'numeric'})+'  '+t;if($('#lockTime')){$('#lockTime').textContent=t;$('#lockDate').textContent=d.toLocaleDateString('hu',{weekday:'long',month:'long',day:'numeric'})}}
tick();setInterval(tick,5000);

/* események */
document.addEventListener('click',e=>{
  const t=e.target,b=t.closest('button');
  const li=t.closest('[data-run]');if(li)return run(+li.dataset.run);
  if(t.id==='cmd')return closePops();
  if(!t.closest('.pop,.menu,[data-pop],#cmd,#welcome'))closePops();
  if(!b)return;
  if(t.closest('#menu'))$('#menu').classList.remove('on');
  const d=b.dataset,w=t.closest('.win'),k=w&&w.dataset.app;
  if(d.pop)return togglePop(d.pop,b);
  if(b.id==='cmdBtn')return openCmd();
  if(d.open){const o=wins[d.open];if(b.closest('#dock')&&o&&!o.el.classList.contains('hidden')&&topWin()===d.open){closePops();minimize(d.open)}else openApp(d.open)}
  if(d.goApp)openApp('settings',d.goApp);
  if(d.go&&k)go(k,d.go);
  if(d.hist){wins[k].at+=+d.hist;render(k)}
  if(d.win==='min')minimize(k);if(d.win==='close')closeWin(k);if(d.win==='max')w.classList.toggle('max');
  if(d.quit){wins[d.quit]&&closeWin(d.quit)}
  if(d.mode)setTheme(d.mode);
  if(d.accent){store.set('accent',d.accent);apply()}
  if(d.wallpick){store.set('wall',d.wallpick);apply()}
  if(d.side){store.set('buttons',d.side);apply()}
  if(d.sw){store.set(d.sw,b.getAttribute('aria-checked')==='true'?'0':'1');sync()}
  if(d.toggle){if(d.toggle==='dark')setTheme(root.dataset.theme==='dark'?'light':'dark');else{store.set(d.toggle,b.getAttribute('aria-pressed')==='true'?'0':'1');apply()}}
  if(d.toast)toast(d.toast);
  if(d.install){if(store.get('app-'+d.install))toast(d.install+' megnyitása (csak minta).');else askPassword(d.install+' telepítése',()=>{b.textContent='Telepítés…';setTimeout(()=>{store.set('app-'+d.install,'1');b.textContent='Megnyitás';toast(d.install+' telepítve.')},900)})}
  if(d.key)key(d.key);
  if(d.act==='lock')lock();
  if(d.act==='power')powerDialog();
  if(d.act==='install')installer(0);
  if(d.act==='boot')boot('login');
  if(d.act==='welcome')wizard(0);
  if(d.step){const n=step+ +d.step;if(n>3){$('#welcome').classList.remove('on');store.set('seen','1')}else wizard(n)}
});
document.addEventListener('input',e=>{const t=e.target;
  if(t.dataset.range){store.set(t.dataset.range,t.value);$$(`[data-range="${t.dataset.range}"]`).forEach(r=>r.value=t.value);apply()}
  if(t.id==='lq')filter(t.value);if(t.id==='cq')search(t.value)});
document.addEventListener('keydown',e=>{
  if((e.ctrlKey||e.metaKey)&&e.key.toLowerCase()==='k'){e.preventDefault();return openCmd()}
  if(e.key==='Escape'){closePops();$('#welcome').classList.remove('on')}
  if(e.target.id==='cq'){if(e.key==='ArrowDown'||e.key==='ArrowUp'){e.preventDefault();sel=(sel+(e.key==='ArrowDown'?1:-1)+found.length)%(found.length||1);draw()}if(e.key==='Enter')run(sel)}
  if(e.target.id==='lq'&&e.key==='Enter'){const b=$$('#apps button').find(b=>!b.hidden);b&&openApp(b.dataset.open)}
});
document.addEventListener('contextmenu',e=>{
  if(e.target.closest('input,.pop,#lock,#welcome,#cmd,.screen,#dialog'))return;e.preventDefault();
  const d=e.target.closest('#dock [data-open]');
  if(d)return menu(e.clientX,e.clientY-90,[['plus','Megnyitás',`data-open="${d.dataset.open}"`],['x','Kilépés',`data-quit="${d.dataset.open}"`]]);
  const f=e.target.closest('[data-file]');
  if(f)return fileMenu(e,f.dataset.file);
  if(e.target.closest('.win,.top,#dock'))return;
  menu(e.clientX,e.clientY,[['image','Háttérkép módosítása','data-go-app="Háttérkép"'],['contrast','Világos vagy sötét mód','data-toggle="dark"'],['dock','Dokk beállításai','data-go-app="Asztal és dokk"'],null,['gear','Gépház','data-open="settings"']])});

/* dokk nagyítás */
const dock=$('#dock');
dock.addEventListener('pointermove',e=>{if(e.pointerType!=='mouse'||innerWidth<=640||store.get('magnify','1')!=='1')return;const base=+store.get('dock',50);
  $$('button',dock).forEach(b=>{const r=b.getBoundingClientRect(),d=Math.abs(e.clientX-(r.left+r.width/2)),s=base*(1+.42*Math.max(0,1-d/130)**1.5);b.style.width=b.style.height=s+'px'})});
dock.addEventListener('pointerleave',()=>$$('button',dock).forEach(b=>b.style.width=b.style.height=''));

root.dataset.theme=store.get('theme',matchMedia('(prefers-color-scheme: dark)').matches?'dark':'light');
apply();
