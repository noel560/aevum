/* Rendszerképernyők: terminál, zár, indítás, telepítő, párbeszédek */

/* terminál */
let tabs=[{dir:'~',log:['Aevum 0.1. Írd be: help']}],tab=0;
const esc=t=>t.replace(/[&<>"]/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c]));
const prompt_=dir=>`<span class="u">noel@aevum</span> <span class="p">${esc(dir)}</span> $`;
function termPage(){const t=tabs[tab];return (tabs.length>1?`<div class="tabs">${tabs.map((x,i)=>`<button data-tab="${i}" class="${i===tab?'sel':''}">noel: ${esc(x.dir)}<i data-tabclose="${i}" title="Lap bezárása">✕</i></button>`).join('')}</div>`:'')+
  `<div class="term">${t.log.map(l=>`<div>${l.startsWith('\u0001')?l.slice(1):esc(l)}</div>`).join('')}<label>${prompt_(t.dir)}<input data-term autocomplete="off" spellcheck="false" aria-label="Parancs"></label></div>`}
function termRefresh(){if(!wins.term)return;render('term');const b=$('.term',wins.term.el);b.scrollTop=b.scrollHeight;$('[data-term]',b).focus()}
function command(c){
  const t=tabs[tab],[n,...a]=c.split(/\s+/),arg=a.join(' ');t.log.push('\u0001'+prompt_(t.dir)+' '+esc(c));
  const here=t.dir==='~'?'Kezdőlap':t.dir.split('/').pop();
  if(n==='clear')t.log=[];
  else if(n==='cd'){const found=TREE[here]?.find(x=>x[0]===arg&&x[1]);if(!arg||arg==='~')t.dir='~';else if(arg==='..')t.dir=t.dir.replace(/\/[^/]+$/,'')||'~';else if(found&&TREE[arg])t.dir+='/'+arg;else t.log.push('cd: nincs ilyen mappa: '+arg)}
  else{const out={help:'ls  cd  pwd  whoami  uname  date  neofetch  clear',ls:(TREE[here]||[]).map(x=>x[1]?x[0]+'/':x[0]).join('   '),pwd:'/home/noel'+t.dir.slice(1),whoami:'noel',uname:'Linux',date:new Date().toLocaleString('hu'),echo:arg,neofetch:'noel@aevum\n----------\nRendszer:   Aevum 0.1 (látványterv)\nAlap:       Arch Linux\nCompositor: KWin\nShell:      Aevum Shell'}[n];
    if(out!==undefined)t.log.push(out);else if(n)t.log.push('Ismeretlen parancs: '+n)}
  termRefresh()}
document.addEventListener('click',e=>{
  const x=e.target.closest('[data-tabclose]'),b=e.target.closest('[data-tab]');
  if(x){tabs.splice(+x.dataset.tabclose,1);tab=Math.min(tab,tabs.length-1);return termRefresh()}
  if(b){if(b.dataset.tab==='new'){tabs.push({dir:'~',log:[]});tab=tabs.length-1}else tab=+b.dataset.tab;return termRefresh()}
  const t=e.target.closest('.term');if(t&&!String(getSelection()))$('[data-term]',t).focus();
},true);

/* párbeszédablakok */
let onOk=null;
function dialog(html,ok){closePops();onOk=ok||null;$('#dlg').innerHTML=html;$('#dialog').classList.add('on');setTimeout(()=>$('#dlg input,#dlg [data-dlg=ok]')?.focus(),80)}
const closeDialog=()=>$('#dialog').classList.remove('on');
const buttons=(ok,cancel='Mégse')=>`<footer><button class="btn alt" data-dlg="cancel">${cancel}</button>${ok?`<button class="btn" data-dlg="ok">${ok}</button>`:''}</footer>`;
function askPassword(what,done){dialog(`<h2>${what}</h2><p>A folytatáshoz írd be a jelszavadat.</p><label class="input">Jelszó<input type="password"></label><div class="error"></div>${buttons('Engedélyezés')}`,()=>{if(!$('#dlg input').value){$('#dlg .error').textContent='Írd be a jelszót.';return false}done()})}
function powerDialog(){dialog(`<h2>Mit szeretnél?</h2><p>A megnyitott alkalmazások be fognak zárulni.</p><div class="power">${[['sleep','moon','Alvás'],['restart','refresh','Újraindítás'],['off','power','Leállítás'],['logout','lock','Kijelentkezés']].map(p=>`<button data-power="${p[0]}"><i>${svg(p[1])}</i>${p[2]}</button>`).join('')}</div>${buttons()}`)}
function power(a){closeDialog();if(a==='sleep')return lock();if(a==='logout'){Object.keys(wins).forEach(closeWin);return lock(true)}if(a==='restart')return boot('login');boot('off')}

/* kuka és fájlműveletek */
let trash=[];
const trashPage=()=>trash.length?`<div class="row group"><div><b>${trash.length} elem a kukában</b><small>Jobb kattintással visszaállíthatod</small></div><button class="btn alt" data-act="empty">Kuka ürítése</button></div><div class="grid">${trash.map(t=>`<button class="file" data-file="${t.name}">${fileIcon()}${t.name}</button>`).join('')}</div>`:'<small>A kuka üres.</small>';
function fileMenu(e,name){const inTrash=wins.files&&wins.files.hist[wins.files.at]==='Kuka';
  menu(e.clientX,e.clientY,inTrash?[['refresh','Visszaállítás',`data-restore="${name}"`]]:[['file','Megnyitás',`data-toast="${name}: minta fájl."`],['info','Adatok',`data-toast="${name}, szöveges fájl, 2 KB."`],null,['trash','Kukába helyezés',`data-remove="${name}"`]])}
const refreshFiles=()=>wins.files&&render('files');

/* zár és bejelentkezés */
function lock(login){
  closePops();const l=$('#lock');l.classList.toggle('login',!!login);
  l.innerHTML=`<div class="when"><span id="lockDate"></span><strong id="lockTime"></strong></div>
  ${login?'<span></span>':`<div class="notes"><div>${appIcon('mail')}<span><b>Üdvözöl az Aevum</b><small>Nézz körül a Gépházban.</small></span></div><div>${appIcon('store')}<span><b>Minden naprakész</b><small>Nincs teendőd.</small></span></div></div>`}
  <form id="unlock"><span class="face">N</span><b>Noel</b><span class="pw"><input type="password" placeholder="Jelszó" autocomplete="off" aria-label="Jelszó"><button aria-label="Belépés">${svg('right')}</button></span><small></small></form>
  <div class="corner"><button data-toast="Wi-Fi: Otthon" aria-label="Wi-Fi">${svg('wifi')}</button><button data-power="sleep" aria-label="Alvás">${svg('moon')}</button><button data-power="restart" aria-label="Újraindítás">${svg('refresh')}</button><button data-power="off" aria-label="Leállítás">${svg('power')}</button></div>`;
  tick();l.classList.add('on');setTimeout(()=>$('#unlock input').focus(),350)}
document.addEventListener('submit',e=>{if(e.target.id!=='unlock')return;e.preventDefault();const i=$('input',e.target),p=$('.pw',e.target);
  if(!i.value){$('small',e.target).textContent='Írd be a jelszót. A tervben bármi jó.';p.classList.remove('shake');p.offsetWidth;p.classList.add('shake');return}
  $('#lock').classList.remove('on');i.value='';i.blur();if(!store.get('seen'))wizard(0);else if(!Object.keys(wins).length)openApp('files')});

/* indítás */
let bootTimer;
function boot(next){
  closePops();closeDialog();clearTimeout(bootTimer);const b=$('#bootscreen');$('#setup').classList.remove('on');
  Object.keys(wins).forEach(closeWin);
  b.classList.toggle('off',next==='off');
  b.innerHTML=next==='off'?'<small>Kikapcsolva. Kattints a bekapcsoláshoz.</small>':`${logo()}<i></i>`;
  b.classList.add('on');b.onclick=next==='off'?()=>boot('login'):null;
  if(next!=='off')bootTimer=setTimeout(()=>{lock(true);b.classList.remove('on')},2400)}

/* telepítő */
const STEPS=['Nyelv','Billentyűzet','Internet','Telepítés helye','Fiók','Összegzés','Telepítés'];
let inst={},at=0,installTimer;
const opt=(key,val,title,sub,icon)=>`<button class="opt-card ${inst[key]===val?'sel':''}" data-pick="${key}" data-val="${val}">${icon?svg(icon):''}<span>${title}${sub?`<small>${sub}</small>`:''}</span></button>`;
const input=(key,label,type='text',ph='')=>`<label class="input">${label}<input type="${type}" data-inst="${key}" value="${esc(inst[key]||'')}" placeholder="${ph}" autocomplete="off"></label>`;
const WHERE={dual:['Windows mellé','A Windows és a fájljaid megmaradnak. Induláskor választhatsz.'],wipe:['Teljes lemez törlése','Minden adat elvész a lemezről.'],manual:['Kézi felosztás','Haladóknak']};
const diskBar=()=>`<div class="disk">${(inst.where==='wipe'?[['#1677ff',100,'Aevum, 512 GB']]:[['#6b7690',inst.where==='manual'?70:55,'Windows'],['#1677ff',inst.where==='manual'?20:45,'Aevum'],['#aab2c5',inst.where==='manual'?10:0,'']]).map(d=>`<span style="--c:${d[0]};width:${d[1]}%">${d[2]}</span>`).join('')}</div><small>Minta: 512 GB SSD</small>`;
function installer(n){
  if(n===0&&!$('#setup').classList.contains('on')){clearInterval(installTimer);inst={lang:'Magyar',kb:'Magyar',net:'Otthon',where:'dual',encrypt:'0'}}
  closePops();at=n;
  const pages=[
   ['Üdvözöl az Aevum','Válaszd ki a nyelvet. Pár perc az egész.',`<div class="opts">${opt('lang','Magyar','Magyar','','globe')}${opt('lang','English','English','','globe')}${opt('lang','Deutsch','Deutsch','','globe')}</div>`],
   ['Billentyűzetkiosztás','Próbáld ki, hogy jó helyen vannak-e a betűk.',`<div class="opts">${opt('kb','Magyar','Magyar','QWERTZ')}${opt('kb','US','Angol (US)','QWERTY')}</div><br>${input('test','Próbamező','text','áéíóöőúüű')}`],
   ['Internetkapcsolat','Frissítésekhez és alkalmazásokhoz kell.',`<div class="opts">${opt('net','Otthon','Otthon','Jelszóval védett','wifi')}${opt('net','Vendég','Vendég','Nyílt hálózat','wifi')}${opt('net','nincs','Most kihagyom','Később is beállíthatod')}</div>`],
   ['Hova telepítsük?','A lemezen még semmi nem változik.',`<div class="opts">${Object.entries(WHERE).map(([k,v])=>opt('where',k,v[0],v[1])).join('')}</div>${diskBar()}<label class="check"><input type="checkbox" data-inst="encrypt" ${inst.encrypt==='1'?'checked':''}>Lemez titkosítása jelszóval</label>`],
   ['Hozd létre a fiókodat','Ezzel fogsz bejelentkezni.',input('name','A neved')+input('host','A gép neve','text','aevum-pc')+input('pass','Jelszó','password','Legalább 6 karakter')+input('pass2','Jelszó még egyszer','password')],
   ['Mindent jól választottál?','A Telepítés gombig semmi nem történik.',`<div class="group">${[['Nyelv',inst.lang],['Billentyűzet',inst.kb],['Internet',inst.net==='nincs'?'Kihagyva':inst.net],['Hely',WHERE[inst.where][0]],['Titkosítás',inst.encrypt==='1'?'Bekapcsolva':'Nincs'],['Felhasználó',esc(inst.name||'')]].map(r=>row(r[0],'',r[1])).join('')}</div>${inst.where==='wipe'?'<label class="check"><input type="checkbox" data-inst="sure">Értem, hogy a lemez teljes tartalma törlődik.</label>':''}`],
   ['Telepítés folyamatban','Ne kapcsold ki a gépet.','<div class="progress"><i style="width:0"></i></div><b id="phase">Lemez előkészítése</b><small id="percent">0%</small>'],
   ['Kész is van!','Vedd ki a pendrive-ot, és indítsd újra a gépet.','']];
  const p=pages[n];
  $('#setup').innerHTML=`<div class="setup glass"><ol class="steps">${STEPS.map((s,i)=>`<li class="${i===n?'now':i<n?'done':''}"><b>${i<n?'✓':i+1}</b>${s}</li>`).join('')}</ol><section class="stage"><div class="body">${n===7?logo():''}<h2>${p[0]}</h2><p class="lead">${p[1]}</p>${p[2]}</div><div class="error"></div><footer>${n===6?'<span></span>':n===7?'<span></span><button class="btn" data-inst-go="restart">Újraindítás</button>':`<button class="btn alt" data-inst-go="${n?'back':'quit'}">${n?'Vissza':'Kilépés'}</button><button class="btn" data-inst-go="next">${n===5?'Telepítés':'Tovább'}</button>`}</footer></section></div>`;
  $('#setup').classList.add('on');
  if(n===6){let v=0;clearInterval(installTimer);installTimer=setInterval(()=>{v+=2;$('.progress i').style.width=v+'%';$('#percent').textContent=v+'%';$('#phase').textContent=v<15?'Lemez előkészítése':v<60?'Rendszer másolása':v<85?'Alkalmazások telepítése':'Utolsó simítások';if(v>=100){clearInterval(installTimer);installer(7)}},110)}}
function next(){
  const err=m=>{$('#setup .error').textContent=m};
  if(at===4){if(!inst.name?.trim())return err('Írd be a neved.');if((inst.pass||'').length<6)return err('A jelszó legalább 6 karakter legyen.');if(inst.pass!==inst.pass2)return err('A két jelszó nem egyezik.')}
  if(at===5&&inst.where==='wipe'&&inst.sure!=='1')return err('Pipáld be, hogy tudod: a lemez törlődik.');
  installer(at+1)}

/* közös események */
document.addEventListener('click',e=>{
  const b=e.target.closest('button');if(!b)return;const d=b.dataset;
  if(d.dlg==='cancel')closeDialog();
  if(d.dlg==='ok'&&(!onOk||onOk()!==false))closeDialog();
  if(d.power)power(d.power);
  if(d.pick){inst[d.pick]=d.val;installer(at)}
  if(d.instGo==='next')next();if(d.instGo==='back')installer(at-1);
  if(d.instGo==='quit')$('#setup').classList.remove('on');
  if(d.instGo==='restart')boot('login');
  if(d.act==='trash')openApp('files','Kuka');
  if(d.act==='empty')dialog(`<h2>Kiüríted a kukát?</h2><p>A benne lévő fájlok végleg törlődnek.</p>${buttons('Kiürítés')}`,()=>{trash=[];refreshFiles()});
  if(d.remove){for(const k in TREE){const i=TREE[k].findIndex(x=>x[0]===d.remove&&!x[1]);if(i>-1){TREE[k].splice(i,1);trash.push({name:d.remove,from:k});break}}refreshFiles();toast(d.remove+' a kukába került.')}
  if(d.restore){const i=trash.findIndex(x=>x.name===d.restore);if(i>-1){const[t]=trash.splice(i,1);TREE[t.from].push([t.name])}refreshFiles()}
});
document.addEventListener('input',e=>{const t=e.target;if(t.dataset.inst){inst[t.dataset.inst]=t.type==='checkbox'?(t.checked?'1':'0'):t.value;$('#setup .error').textContent=''}});

/* billentyűk és ablakváltó (Alt+Q) */
let order=[],pick=0;
document.addEventListener('keydown',e=>{
  if(e.target.matches('[data-term]')&&e.key==='Enter')return command(e.target.value.trim());
  if(e.key==='Enter'&&e.target.closest('#dlg')&&e.target.matches('input')){if(!onOk||onOk()!==false)closeDialog()}
  if(e.key==='Escape')closeDialog();
  if(e.altKey&&e.code==='KeyQ'){e.preventDefault();
    if(!$('#switcher').classList.contains('on')){order=Object.keys(wins).sort((a,b)=>wins[b].el.style.zIndex-wins[a].el.style.zIndex);pick=0}
    if(!order.length)return;pick=(pick+1)%order.length;closePops();
    $('#sw').innerHTML=order.map((k,i)=>`<div class="${i===pick?'sel':''}">${appIcon(k)}${APPS[k][0]}</div>`).join('');$('#switcher').classList.add('on')}
});
document.addEventListener('keyup',e=>{if(e.key==='Alt'&&$('#switcher').classList.contains('on')){e.preventDefault();$('#switcher').classList.remove('on');openApp(order[pick])}});

/* saját logó: ha a logo mappában ott vannak a fájlok, ezek jelennek meg */
const has={};
function logo(){return has.mark?'<img class="logo" src="logo/aevum-mark.svg" alt="Aevum">':svg('logo').replace('class="i"','class="i logo"')}
[['mark',()=>{$$('#bootscreen .i.logo,#setup .i.logo,#wiz .i.logo').forEach(x=>x.outerHTML=logo())}],['mono',()=>$('#sysBtn').innerHTML='<img class="logo mono" src="logo/aevum-mono.svg" alt="">']].forEach(([n,f])=>{const i=new Image();i.onload=()=>{has[n]=1;f()};i.src=`logo/aevum-${n}.svg`});

/* indulás: az oldal végére írt #telepito, #zar, #indit közvetlenül odavisz */
({'#telepito':()=>installer(0),'#zar':()=>lock(),'#indit':()=>boot('login')}[location.hash]||(()=>{openApp('files');if(!store.get('seen'))wizard(0)}))();
