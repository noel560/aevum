/* Settings: categories, home page, search and the pages. Loaded before app.js;
   the helpers used inside the pages (group, row, sw, range...) live there. */
const SET=[
 // icon, name, colour, category, words people might type
 ['home','Kezdőlap','#1677ff','',''],
 ['wifi','Wi-Fi','#1677ff','Hálózat','internet net hálózat nincs net jelszó'],
 ['bt','Bluetooth','#1677ff','Hálózat','fülhallgató fejhallgató egér párosítás vezeték nélküli'],
 ['contrast','Megjelenés','#2b3148','Személyre szabás','sötét világos téma szín üveg átlátszó ablak stílus'],
 ['image','Háttérkép','#12a5b8','Személyre szabás','kép asztal fotó'],
 ['dock','Asztal és dokk','#5b50d6','Személyre szabás','tálca ikonok méret ablakgombok'],
 ['screen','Kijelző','#0a8fd6','Rendszer','fényerő sötét a képernyő kicsi a betű nagyítás felbontás telítettség szürke fakó színek éjszakai'],
 ['volume','Hang','#e5467e','Rendszer','nincs hang hangerő halk hangszóró mikrofon némítás'],
 ['battery','Energia','#f07b12','Rendszer','akkumulátor töltés alvás kikapcsol merül'],
 ['bell','Értesítések','#e5484d','Rendszer','felugró üzenet ne zavarj zavar'],
 ['disk','Tárhely','#64748b','Rendszer','hely megtelt lemez törlés takarítás'],
 ['grid','Alkalmazások','#4f6bed','Alkalmazások','program telepített eltávolítás törlés'],
 ['open','Alapértelmezett appok','#7c5cff','Alkalmazások','mivel nyíljon meg böngésző levelező'],
 ['mouse','Egér és érintőpad','#0f9f8c','Egyebek','kurzor gyors lassú görgetés kattintás'],
 ['lang','Nyelv és billentyűzet','#0e8f7e','Egyebek','magyar angol kiosztás ékezet'],
 ['clock','Dátum és idő','#8b5cf6','Egyebek','óra rossz időzóna naptár'],
 ['user','Fiókok','#2563eb','Egyebek','jelszó felhasználó név profil'],
 ['refresh','Frissítés','#1f9d55','Egyebek','új verzió visszaállítás mentés elromlott'],
 ['info','Névjegy','#7b859c','Egyebek','gép processzor memória verzió']
];
const SET_GROUPS=['Hálózat','Személyre szabás','Rendszer','Alkalmazások','Egyebek'];
const chip=(i,c)=>`<span class="chip" style="--c:${c}">${svg(i)}</span>`;
const settingsSide=()=>`<label class="field sfield">${svg('search')}<input data-setq placeholder="Keresés" aria-label="Keresés a beállításokban" autocomplete="off"></label>`+
  SET.map(([i,n,c,g],x)=>(g&&g!==SET[x-1][3]?`<h3>${g}</h3>`:'')+`<button data-go="${n}" title="${n}">${chip(i,c)}<span class="t">${n}</span></button>`).join('');

/* controls */
const seg=(k,d,opts)=>`<span class="seg">${opts.map(([v,l])=>`<button data-seg="${k}" data-val="${v}" data-def="${d}">${l}</button>`).join('')}</span>`;
const choose=(k,opts)=>`<select class="pick" data-pick="${k}" aria-label="${k}">${opts.map(o=>`<option${store.get(k,opts[0])===o?' selected':''}>${o}</option>`).join('')}</select>`;
const btn=(label,msg,alt=true)=>`<button class="btn${alt?' alt':''}" data-toast="${msg||'Csak látványterv.'}">${label}</button>`;
const meter=(parts)=>`<div class="disk">${parts.map(([l,w,c])=>`<span style="width:${w}%;--c:${c}">${l}</span>`).join('')}</div>`;
const percent=(k,min,max,d,label)=>`<span class="pct">${range(k,min,max,d,label)}<output data-out="${k}">${store.get(k,d)}%</output></span>`;
const styles=()=>`<div class="choices">${[['glass','Üveg'],['mixed','Vegyes'],['solid','Tömör']].map(([v,l])=>`<button class="choice stylepick s-${v}" data-seg="style" data-val="${v}" data-def="glass"><i><u></u><u></u></i>${l}</button>`).join('')}</div>`;

const tile=(i,n,c,sub)=>`<button class="tile" data-go="${n}">${chip(i,c)}<span><b>${n}</b>${sub?`<small>${sub}</small>`:''}</span></button>`;
const SUB={'Wi-Fi':'Otthon','Bluetooth':'1 eszköz','Megjelenés':'Téma, ablakok','Háttérkép':'Kép az asztalon','Asztal és dokk':'Ikonok, méret','Kijelző':'Fényerő, betűméret','Hang':'Hangszóró, mikrofon','Energia':'Akkumulátor 82%','Értesítések':'Mi ugorhat fel','Tárhely':'148 GB szabad','Alkalmazások':'Telepített programok','Alapértelmezett appok':'Mi mivel nyíljon','Egér és érintőpad':'Sebesség, görgetés','Nyelv és billentyűzet':'Magyar','Dátum és idő':'Automatikus','Fiókok':'Noel','Frissítés':'Naprakész','Névjegy':'Aevum 0.1'};

const PAGES={
'Kezdőlap':()=>`<div class="hello"><i>N</i><span><h2>Szia, Noel!</h2><small>Minden naprakész. Mit szeretnél beállítani?</small></span></div>`+
  SET_GROUPS.map(g=>`<h3>${g}</h3><div class="tiles">${SET.filter(s=>s[3]===g).map(([i,n,c])=>tile(i,n,c,SUB[n])).join('')}</div>`).join(''),
'Wi-Fi':()=>group(row('Wi-Fi','Bekapcsolva',sw('wifi','1')))+'<h3>Hálózatok</h3>'+group(row('Otthon','Csatlakoztatva, erős jel',btn('Részletek'),svg('wifi')),row('Vendég','Jelszóval védett',btn('Csatlakozás','Csak látványterv, nincs valódi hálózat.'),svg('wifi')),row('Szomszéd_5G','Jelszóval védett',btn('Csatlakozás','Csak látványterv, nincs valódi hálózat.'),svg('wifi'))),
'Bluetooth':()=>group(row('Bluetooth','Látható más eszközöknek',sw('bt','1')))+'<h3>Saját eszközök</h3>'+group(row('Fejhallgató','Csatlakoztatva, 70%',btn('Elfelejtés')),row('Egér','Párosítva',btn('Csatlakozás')))+'<h3>Új eszköz</h3>'+group(row('Eszköz hozzáadása','Kapcsold be a párosítási módot az eszközön',btn('Keresés','Keresés… (csak látványterv)',false))),
'Megjelenés':()=>modeChoices()+'<h3>Ablakstílus</h3>'+styles()+'<h3>Stílus</h3>'+group(row('Kiemelőszín','',accents()),row('Üveg sűrűsége','Kisebb érték: jobban átlátszik',range('tint',15,85,50,'Üveg sűrűsége')),row('Elmosás','',range('blur',0,60,30,'Elmosás'))),
'Háttérkép':()=>`<div class="choices">${[['aevum','Hullám','url(wallpapers/light.jpg),linear-gradient(160deg,#58a6e0,#1c4fe0)'],['dawn','Hajnal','linear-gradient(160deg,#a9c8ff,#f4c4e0,#ffc7a1)'],['mint','Menta','linear-gradient(160deg,#dff6ee,#8fd8d0,#4a9ee0)']].map(w=>`<button class="choice" data-wallpick="${w[0]}"><i style="background-image:${w[2]}"></i>${w[1]}</button>`).join('')}<button class="choice" data-toast="Itt nyílna a saját képválasztó."><i class="own">${svg('plus')}</i>Saját kép…</button></div>`,
'Asztal és dokk':()=>group(row('Dokk mérete','',range('dock',40,62,50,'Dokk mérete')),row('Nagyítás a dokkon','Az ikon megnő, ha fölé viszed az egeret',sw('magnify','1')),row('Dokk elrejtése','',seg('dockhide','smart',[['never','Soha'],['smart','Ha útban van'],['always','Mindig']])),row('Kuka a dokkon','',sw('trashdock','1')))+'<h3>Ablakok</h3>'+group(row('Ablakgombok helye','',`<span class="seg"><button data-side="left">Bal</button><button data-side="right">Jobb</button></span>`),row('Másodpercek az órán','',sw('seconds','0'))),
'Kijelző':()=>group(row('Fényerő','',percent('bright',30,100,100,'Fényerő')),row('Betű és elemek mérete','Ha kicsinek találod a szöveget',seg('text','1',[['1','Normál'],['1.15','Nagy'],['1.3','Nagyobb']])))+'<h3>Színek</h3>'+group(row('Telítettség','Élénkebb vagy visszafogottabb színek',percent('sat',50,200,100,'Telítettség')),row('Éjszakai fény','Este melegebb, kímélőbb színek',sw('night','0')))+'<h3>Kép</h3>'+group(row('Felbontás','Ajánlott: 1920 × 1080',choose('res',['1920 × 1080','1680 × 1050','1280 × 720'])),row('Frissítési ráta','',choose('hz',['144 Hz','60 Hz'])),row('Méretezés','',choose('scale',['100%','125%','150%']))),
'Hang':()=>'<h3>Kimenet</h3>'+group(row('Eszköz','',choose('out',['Hangszórók','Fejhallgató'])),row('Hangerő','',percent('vol',0,100,60,'Hangerő')),row('Próbahang','Hallod?',btn('Lejátszás','Itt szólalna meg a próbahang.')))+'<h3>Bemenet</h3>'+group(row('Mikrofon','',choose('mic',['Beépített mikrofon','Fejhallgató mikrofonja'])),row('Érzékenység','',percent('gain',0,100,70,'Érzékenység')))+group(row('Rendszerhangok','',sw('sounds','1'))),
'Energia':()=>group(row('Akkumulátor: 82%','Kb. még sokáig elég',meter([['',82,'#1f9d55']]).replace('class="disk"','class="disk batt"')))+'<h3>Mód</h3>'+group(row('Teljesítmény','',seg('perf','bal',[['save','Takarékos'],['bal','Kiegyensúlyozott'],['max','Teljesítmény']])))+'<h3>Ha nem használod</h3>'+group(row('Képernyő lekapcsolása','',choose('dim',['5 perc után','10 perc után','30 perc után','Soha'])),row('Alvás','',choose('suspend',['15 perc után','30 perc után','1 óra után','Soha'])),row('Bekapcsológomb','',choose('pwr',['Megkérdezi','Alvás','Leállítás']))),
'Értesítések':()=>group(row('Ne zavarj','Nem ugrik fel semmi, a listában megmarad',sw('dnd','0')),row('Teljes képernyőnél elrejtés','Játék és videó közben',sw('quietfull','1')))+'<h3>Alkalmazások</h3>'+group(...['mail','web','store'].map(k=>row(APPS[k][0],'',sw('n-'+k,'1'),appIcon(k)))),
'Tárhely':()=>group(row('108 GB foglalt a 256 GB-ból','',''),`<div class="row">${meter([['Rendszer',12,'#64748b'],['Appok',14,'#4f6bed'],['Képek',9,'#f07b12'],['Egyéb',7,'#8b5cf6']])}</div>`)+'<h3>Felszabadítás</h3>'+group(row('Kuka','1,2 GB',btn('Ürítés')),row('Letöltések','4,8 GB',btn('Átnézés')),row('Régi mentések','A legutóbbi kettő megmarad',btn('Törlés'))),
'Alkalmazások':()=>group(...[['web','Firefox','312 MB'],['music','VLC','96 MB'],['photos','GIMP','420 MB'],['mail','Thunderbird','280 MB']].map(a=>row(a[1],a[2],btn('Eltávolítás',a[1]+': itt kérne megerősítést.'),appIcon(a[0]))))+group(row('Új alkalmazás keresése','',`<button class="btn" data-open="store">Áruház</button>`)),
'Alapértelmezett appok':()=>group(row('Weboldalak','',choose('d-web',['Firefox','Chromium'])),row('Levelek','',choose('d-mail',['Thunderbird','Levelek'])),row('Képek','',choose('d-img',['Képek','GIMP'])),row('Videók és zene','',choose('d-av',['VLC','Zene'])),row('PDF fájlok','',choose('d-pdf',['Dokumentumnéző','Firefox']))),
'Egér és érintőpad':()=>'<h3>Egér</h3>'+group(row('Mutató sebessége','',range('mspeed',0,100,50,'Mutató sebessége')),row('Fő gomb','',seg('mbtn','l',[['l','Bal'],['r','Jobb']])),row('Egérgyorsítás','Játékhoz érdemes kikapcsolni',sw('accel','1')))+'<h3>Érintőpad</h3>'+group(row('Koppintás kattintáshoz','',sw('tap','1')),row('Természetes görgetés','A tartalom az ujjadat követi',sw('natural','1'))),
'Nyelv és billentyűzet':()=>group(row('A rendszer nyelve','Váltás után újra kell indítani',choose('lang',['Magyar','English'])))+'<h3>Billentyűzetkiosztások</h3>'+group(row('Magyar','Alapértelmezett',btn('Eltávolítás')),row('Angol (USA)','Váltás: Meta+Alt+K',btn('Eltávolítás')),row('Kiosztás hozzáadása','',btn('Hozzáadás'))),
'Dátum és idő':()=>group(row('Automatikus beállítás','Az internetről',sw('ntp','1')),row('Időzóna','',choose('tz',['Budapest','London','New York'])),row('24 órás formátum','',sw('h24','1')),row('A hét első napja','',choose('week',['Hétfő','Vasárnap']))),
'Fiókok':()=>`<div class="hello"><i>N</i><span><h2>Noel</h2><small>Rendszergazda</small></span></div>`+group(row('Profilkép','',btn('Módosítás')),row('Jelszó','',btn('Megváltoztatás')),row('Automatikus bejelentkezés','Induláskor nem kér jelszót',sw('autologin','0')))+'<h3>Más felhasználók</h3>'+group(row('Új felhasználó','Például családtagnak',btn('Hozzáadás'))),
'Frissítés':()=>group(row('A rendszer naprakész','Minden frissítés előtt automatikus mentés készül.',btn('Keresés','Nincs új frissítés.',false)),row('Automatikus frissítés','Magától letölti, telepítés előtt szól',sw('autoup','1')))+'<h3>Ha valami elromlott</h3>'+group(row('Előző állapot visszaállítása','A legutóbbi frissítés előtti rendszer',btn('Visszaállítás','A valódi rendszerben ez a legutóbbi mentést állítaná vissza.'))),
'Névjegy':()=>group(row('Aevum 0.1','Látványterv. Arch alap, KWin és saját shell.','<button class="btn alt" data-act="welcome">Üdvözlő megnyitása</button>','<img src="logo/aevum-mark.svg" alt="" width="44" height="44">'))+'<h3>Ez a gép</h3>'+group(row('Processzor','',`<span>8 mag</span>`),row('Memória','',`<span>16 GB</span>`),row('Videókártya','',`<span>AMD Radeon</span>`))+'<h3>Rendszerképernyők bemutatása</h3>'+group(row('Telepítő','A nyelvtől az újraindításig','<button class="btn alt" data-act="install">Megnyitás</button>'),row('Indítás és bejelentkezés','','<button class="btn alt" data-act="boot">Lejátszás</button>'),row('Zárképernyő','','<button class="btn alt" data-act="lock">Zárolás</button>'))};

/* search in the sidebar: every word must be found in the name or the keywords */
const fold=t=>t.toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g,'');
document.addEventListener('input',e=>{
  if(!e.target.matches('[data-setq]'))return;
  const side=e.target.closest('.side'),q=fold(e.target.value).split(/\s+/).filter(Boolean);
  $$('[data-go]',side).forEach(b=>{const s=SET.find(x=>x[1]===b.dataset.go),text=fold(s[1]+' '+s[4]);b.hidden=!q.every(w=>text.includes(w))});
  $$('h3',side).forEach(h=>h.hidden=!!q.length);
});
document.addEventListener('keydown',e=>{
  if(e.key!=='Enter'||!e.target.matches('[data-setq]'))return;
  const b=$$('[data-go]',e.target.closest('.side')).find(b=>!b.hidden);b&&b.click();
});
document.addEventListener('click',e=>{const b=e.target.closest('[data-seg]');if(b){store.set(b.dataset.seg,b.dataset.val);apply()}});
document.addEventListener('change',e=>{const t=e.target;if(t.dataset.pick)store.set(t.dataset.pick,t.value)});
