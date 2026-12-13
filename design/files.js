/* The file manager mockup (files.html): sample data, the window and the states of the review bar. */
const $=(s,r=document)=>r.querySelector(s),$$=(s,r=document)=>[...r.querySelectorAll(s)],root=document.documentElement;
const esc=s=>String(s).replace(/[&<>"]/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c]));

/* icons: 24-unit grid as in app.js */
const P={search:'<circle cx="11" cy="11" r="6.5"/><path d="M16 16l4 4"/>',x:'<path d="M6 6l12 12M18 6L6 18"/>',minus:'<path d="M5 12h14"/>',plus:'<path d="M12 5v14M5 12h14"/>',
left:'<path d="M14.5 6l-6 6 6 6"/>',right:'<path d="M9.5 6l6 6-6 6"/>',up:'<path d="M12 19V5M6 11l6-6 6 6"/>',down2:'<path d="M12 5v14M6 13l6 6 6-6"/>',
grid:'<rect x="4" y="4" width="6.5" height="6.5" rx="2"/><rect x="13.5" y="4" width="6.5" height="6.5" rx="2"/><rect x="4" y="13.5" width="6.5" height="6.5" rx="2"/><rect x="13.5" y="13.5" width="6.5" height="6.5" rx="2"/>',
rows:'<path d="M9 6.5h11M9 12h11M9 17.5h11M4.5 6.5h0M4.5 12h0M4.5 17.5h0"/>',panel:'<rect x="3.5" y="5" width="17" height="14" rx="3"/><path d="M14.5 5v14"/>',
dots:'<circle cx="6" cy="12" r="1.2" fill="currentColor"/><circle cx="12" cy="12" r="1.2" fill="currentColor"/><circle cx="18" cy="12" r="1.2" fill="currentColor"/>',
home:'<path d="M4 11l8-7 8 7v8a1.5 1.5 0 0 1-1.5 1.5H15V15H9v5.5H5.5A1.5 1.5 0 0 1 4 19z"/>',screen:'<rect x="3" y="5" width="18" height="12" rx="2.5"/><path d="M9 20h6M12 17v3"/>',
file:'<path d="M7 3.5h7l4.5 4.5v12.5H7zM14 3.5V8h4.5"/>',down:'<path d="M12 4v11M7.5 11l4.5 4.5L16.5 11M5 20h14"/>',
image:'<rect x="4" y="5" width="16" height="14" rx="3"/><circle cx="9" cy="10" r="1.5"/><path d="M5 18l5-5 3 3 3-3 4 4"/>',
music:'<path d="M9 17.5V6l10-2v11.5"/><circle cx="6.5" cy="17.5" r="2.5"/><circle cx="16.5" cy="15.5" r="2.5"/>',
video:'<rect x="3.5" y="6" width="12" height="12" rx="2.5"/><path d="M15.5 10.5l5-3v9l-5-3z"/>',
trash:'<path d="M4.5 7h15M9.5 7V4.5h5V7M6.5 7l1 12.5h9l1-12.5M10 11v5M14 11v5"/>',
drive:'<rect x="3.5" y="13" width="17" height="6.5" rx="2"/><path d="M5 13l2.5-7.5h9L19 13M16.5 16.3h0"/>',usb:'<rect x="7" y="9" width="10" height="12" rx="2"/><path d="M9 9V3.5h6V9M10.5 6h0M13.5 6h0"/>',
eject:'<path d="M12 5l7 8H5zM5 18.5h14"/>',pin:'<path d="M9 4h6l-1 5 3 3H7l3-3zM12 12v8"/>',
copy:'<rect x="8.5" y="8.5" width="11" height="11" rx="2.5"/><path d="M15.5 8.5V6a2 2 0 0 0-2-2H6a2 2 0 0 0-2 2v7.5a2 2 0 0 0 2 2h2.5"/>',
cut:'<circle cx="7" cy="17" r="2.5"/><circle cx="17" cy="17" r="2.5"/><path d="M8.8 15.2L17 4M15.2 15.2L7 4"/>',
paste:'<rect x="5.5" y="5" width="13" height="15.5" rx="2.5"/><path d="M9 5V3.5h6V5M9 10.5h6M9 14.5h4"/>',
pencil:'<path d="M5 19l1-4L15.5 5.5l3 3L9 18zM13.5 7.5l3 3"/>',zip:'<path d="M6 3.5h12v17H6zM12 3.5v2M12 7.5v2M12 11.5v2"/><rect x="10.5" y="14" width="3" height="3.5" rx="1"/>',
term:'<path d="M5 7l5 5-5 5M12.5 17.5H19"/>',info:'<circle cx="12" cy="12" r="8.5"/><path d="M12 11v5M12 8h0"/>',
folder:'<path d="M3.5 7.5a2 2 0 0 1 2-2h4l2 2.5h7a2 2 0 0 1 2 2V17a2 2 0 0 1-2 2h-13a2 2 0 0 1-2-2z"/>',
newfolder:'<path d="M3.5 7.5a2 2 0 0 1 2-2h4l2 2.5h7a2 2 0 0 1 2 2V17a2 2 0 0 1-2 2h-13a2 2 0 0 1-2-2zM12 11v5M9.5 13.5h5"/>',
check:'<path d="M5 12.5l4.5 4.5L19 7.5"/>',restore:'<path d="M4.5 12a7.5 7.5 0 1 0 2.2-5.3M4.5 4.5V8H8"/>',
open:'<path d="M14 4.5h5.5V10M19.5 4.5L11 13M18 14v4.5a1.5 1.5 0 0 1-1.5 1.5h-11A1.5 1.5 0 0 1 4 18.5v-11A1.5 1.5 0 0 1 5.5 6H10"/>',
pause:'<path d="M9 6v12M15 6v12"/>',play:'<path d="M8 5l11 7-11 7z"/>',tab:'<rect x="3.5" y="6" width="17" height="13" rx="3"/><path d="M3.5 10h17M9.5 6v4"/>',
keys:'<rect x="3" y="6.5" width="18" height="11" rx="2.5"/><path d="M7 10.5h0M10.5 10.5h0M14 10.5h0M17 10.5h0M8 14h8"/>',
eye:'<path d="M2.5 12s3.5-6.5 9.5-6.5 9.5 6.5 9.5 6.5-3.5 6.5-9.5 6.5S2.5 12 2.5 12z"/><circle cx="12" cy="12" r="3"/>',
sort:'<path d="M7 5v14M4 16l3 3 3-3M17 19V5M14 8l3-3 3 3"/>',globe:'<circle cx="12" cy="12" r="8.5"/><path d="M3.5 12h17M12 3.5c3 3 3 14 0 17M12 3.5c-3 3-3 14 0 17"/>',
selall:'<rect x="4" y="4" width="16" height="16" rx="3" stroke-dasharray="3 3.2"/>',gauge:'<path d="M4 16a8 8 0 1 1 16 0M12 16l4-5"/>',warn:'<path d="M12 4l9 16H3zM12 10v4M12 17h0"/>'};
const svg=(n,c='i')=>`<svg class="${c}" viewBox="0 0 24 24">${P[n]}</svg>`;

/* big icons: folders as in app.js, documents with a colored label; real icons come from the icon theme */
const GLYPH={Asztal:'screen',Dokumentumok:'file',Letöltések:'down',Képek:'image',Zene:'music',Videók:'video'};
const folderSvg=g=>`<svg viewBox="0 0 72 60"><path d="M4 12a7 7 0 0 1 7-7h15l7 7h28a7 7 0 0 1 7 7v30a7 7 0 0 1-7 7H11a7 7 0 0 1-7-7z" fill="#2f7ff0"/><path d="M4 22a6 6 0 0 1 6-6h52a6 6 0 0 1 6 6v27a7 7 0 0 1-7 7H11a7 7 0 0 1-7-7z" fill="#72b4ff"/><path d="M10 17h52" stroke="#fff" stroke-opacity=".7" stroke-width="1.5"/>${g?`<g transform="translate(24 24)" fill="none" stroke="#1d66cf" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">${P[g]}</g>`:''}</svg>`;
const DOC={pdf:['#e5484d','PDF'],odt:['#2f6fe0','DOC'],ods:['#1f9d55','XLS'],txt:['#8a94ad','TXT'],zip:['#e09b2d','ZIP'],iso:['#64748b','ISO'],mp3:['#d92f6c','MP3'],svg:['#f07b12','SVG'],bashrc:['#8a94ad','SH']};
const docSvg=x=>{const [c,l]=DOC[x]||['#8a94ad',x.slice(0,3).toUpperCase()];return `<svg viewBox="0 0 72 60"><path d="M22 2h20l14 14v37a5 5 0 0 1-5 5H22a5 5 0 0 1-5-5V7a5 5 0 0 1 5-5z" fill="#fbfcff" stroke="#c3cce0"/><path d="M42 2v9a5 5 0 0 0 5 5h9" fill="#e1e7f4" stroke="#c3cce0"/><path d="M24 14h12M24 20h24M24 26h24M24 32h18" stroke="#c9d1e3" stroke-width="2.2" stroke-linecap="round"/><rect x="21" y="38" width="30" height="13" rx="4" fill="${c}"/><text x="36" y="47.6" text-anchor="middle" font-family="Inter,sans-serif" font-size="8.5" font-weight="700" fill="#fff">${l}</text></svg>`};
const TH={lake:'linear-gradient(180deg,#8fd0ff 0 42%,#3a8de0 42% 68%,#e6cf98 68%)',lake2:'linear-gradient(180deg,#bfe4ff 0 50%,#4f9be8 50% 75%,#f0dcae 75%)',
sunset:'radial-gradient(circle at 50% 62%,#ffe08a 0 9%,transparent 10%),linear-gradient(180deg,#ffb36b,#ff6f7d 55%,#4a2f7a)',forest:'linear-gradient(165deg,#b5e3a1,#3c9a62 60%,#1f5a40)',
night:'radial-gradient(circle at 70% 30%,#fff7c2 0 6%,transparent 7%),linear-gradient(180deg,#0e1a4a,#3a3d8f)',
portrait:'radial-gradient(circle at 50% 40%,#f3c7a5 0 17%,transparent 18%),radial-gradient(ellipse at 50% 100%,#5a6fd0 0 40%,transparent 41%),linear-gradient(160deg,#e9eef8,#c3cde4)',
snow:'linear-gradient(180deg,#cfe0f5,#ffffff 60%,#c9d8ee)',xmas:'radial-gradient(circle at 30% 60%,#ffd36b 0 6%,transparent 7%),radial-gradient(circle at 65% 40%,#ff6b6b 0 6%,transparent 7%),linear-gradient(160deg,#2a6a4a,#123a2c)',
city:'linear-gradient(0deg,#2a3350 0 30%,transparent 30%),linear-gradient(180deg,#7aa7f0,#f6b8c8)',shot:'linear-gradient(transparent 0 14%,rgba(255,255,255,.85) 14% 17%,transparent 17%),linear-gradient(150deg,#58a6e0,#1c4fe0)',
family:'radial-gradient(circle at 36% 46%,#f3c7a5 0 10%,transparent 11%),radial-gradient(circle at 62% 42%,#e8b58f 0 11%,transparent 12%),linear-gradient(180deg,#9fd3ff,#ffe6a8 70%,#8ccf7e 70%)',
video1:'linear-gradient(150deg,#ff8aa8,#7a4ee0)',video2:'linear-gradient(150deg,#4fe3c8,#0a78d0)',logo:'radial-gradient(circle,#fff 0 30%,transparent 31%),linear-gradient(150deg,#6fd0ff,#1565e8)'};

/* sample files: [name, bytes, hours ago, thumbnail, hidden]; a name is a folder when it has its own key */
const K=1024,M=K*K,G=K*M;
const SAMPLE={
'~':[['Asztal',0,30],['Dokumentumok',0,20],['Letöltések',0,1.2],['Képek',0,8],['Zene',0,300],['Videók',0,450],['.config',0,2,0,1],['.bashrc',3400,900,0,1],['jegyzet.txt',1200,3]],
'~/Asztal':[],'~/.config':[],
'~/Dokumentumok':[['Projektek',0,30],['Számlák',0,50],['önéletrajz.pdf',184*K,300],['költségvetés 2027.ods',24*K,20],['bérleti szerződés.pdf',1.4*M,900],['levél a szomszédnak.odt',18*K,72],['receptek.txt',5*K,200]],
'~/Dokumentumok/Projektek':[['aevum logó.svg',8*K,30,'logo'],['ötletek.odt',22*K,31]],
'~/Dokumentumok/Számlák':[['villany 2026-11.pdf',210*K,50],['gáz 2026-11.pdf',198*K,52],['internet 2026-11.pdf',120*K,53]],
'~/Letöltések':[['aevum-0.3-x86_64.iso',2.4*G,1.2],['nyomtató-illesztő.zip',48*M,26],['lencseleves recept.pdf',320*K,74],['családi kép.jpg',3.1*M,5,'family'],['podcast 12. rész.mp3',58*M,100],['oktatóvideó.mp4',412*M,180,'video2']],
'~/Képek':[['Nyaralás 2026',0,400],['Képernyőképek',0,8],['balaton-01.jpg',4.2*M,400,'lake'],['balaton-02.jpg',3.9*M,400,'lake2'],['naplemente.jpg',5.1*M,401,'sunset'],['erdei túra.jpg',4.4*M,700,'forest'],['portré.png',2.2*M,1500,'portrait'],['karácsony.jpg',3.3*M,8800,'xmas'],['éjszaka.jpg',2.9*M,2000,'night'],['tél.jpg',3*M,8000,'snow'],['város.jpg',4*M,3000,'city']],
'~/Képek/Nyaralás 2026':[['strand.jpg',4.1*M,400,'lake'],['móló.jpg',3.8*M,400,'lake2'],['este a parton.jpg',4.6*M,401,'sunset'],['kirándulás.jpg',4.9*M,402,'forest'],['közös kép.jpg',3.7*M,403,'family'],['csillagok.jpg',2.6*M,404,'night']],
'~/Képek/Képernyőképek':[['képernyőkép 2026-12-12.png',820*K,22,'shot'],['képernyőkép 2026-12-13.png',760*K,1,'shot']],
'~/Zene':[['Kedvencek',0,300],['esti dal.mp3',7.2*M,600],['reggeli kávé.mp3',6.4*M,620]],'~/Zene/Kedvencek':[],
'~/Videók':[['születésnap.mp4',1.8*G,2000,'video1'],['kirándulás.mp4',920*M,450,'video2']],
'usb':[['Fotók mentés',0,3000],['előadás.pdf',6.2*M,90]],'usb/Fotók mentés':[['balaton-01.jpg',4.6*M,30,'lake'],['naplemente.jpg',5.1*M,3000,'sunset'],['erdei túra.jpg',4.4*M,3000,'forest']],
'data':[['Filmek',0,4000],['Mentések',0,600]],'data/Filmek':[],'data/Mentések':[]};
const TRASH_SAMPLE=[['régi önéletrajz.pdf',150*K,4000,0,'~/Dokumentumok',30],['képernyőkép 2026-10-01.png',700*K,1700,'shot','~/Képek/Képernyőképek',50],['telepítő.zip',96*M,800,0,'~/Letöltések',120],['homályos.jpg',3.2*M,500,'night','~/Képek',3],['bevásárlólista.txt',800,30,0,'~/Asztal',2]];

let FS,TRASH,tid=0;
const mk=(a,dir)=>({n:a[0],size:a[1]||0,h:a[2]||0,th:a[3]||null,hid:!!a[4],dir});
function loadData(){FS={};for(const k in SAMPLE)FS[k]=SAMPLE[k].map(a=>mk(a,(k+'/'+a[0]) in SAMPLE));
  TRASH=TRASH_SAMPLE.map(a=>Object.assign(mk(a,false),{orig:a[4],del:a[5],id:++tid}))}
loadData();

/* formatting */
const NOW=new Date(2026,11,13,10,24),MON=['jan.','febr.','márc.','ápr.','máj.','jún.','júl.','aug.','szept.','okt.','nov.','dec.'];
const two=n=>String(n).padStart(2,'0');
function when(h){const d=new Date(NOW-h*3600e3),t=`${d.getHours()}:${two(d.getMinutes())}`,days=Math.round((new Date(NOW.getFullYear(),NOW.getMonth(),NOW.getDate())-new Date(d.getFullYear(),d.getMonth(),d.getDate()))/864e5);
  return days===0?`ma ${t}`:days===1?`tegnap ${t}`:d.getFullYear()===NOW.getFullYear()?`${MON[d.getMonth()]} ${d.getDate()}.`:`${d.getFullYear()}. ${MON[d.getMonth()]} ${d.getDate()}.`}
const num=(v,d=v<100?1:0)=>v.toFixed(d).replace('.',',').replace(/,0$/,'');
const size=b=>b<K?`${Math.round(b)} bájt`:b<M?`${Math.round(b/K)} KB`:b<G?`${num(b/M)} MB`:`${num(b/G)} GB`;
const ext=n=>{const i=n.lastIndexOf('.');return i>0?n.slice(i+1).toLowerCase():n.startsWith('.')?n.slice(1):''};
const KIND={jpg:'JPEG-kép',png:'PNG-kép',svg:'SVG-rajz',mp4:'Videó',mp3:'Hangfájl',pdf:'PDF-dokumentum',odt:'Szöveges dokumentum',ods:'Táblázat',txt:'Szövegfájl',zip:'ZIP-tömörítvény',iso:'Lemezkép',bashrc:'Beállításfájl'};
const kind=it=>it.dir?'Mappa':KIND[ext(it.n)]||'Fájl';
const isImg=it=>['jpg','png','svg'].includes(ext(it.n)),isVid=it=>ext(it.n)==='mp4';
const fold=s=>s.normalize('NFD').replace(/[̀-ͯ]/g,'').toLowerCase();

/* places */
const NAMES={'~':'Saját mappa',usb:'USB-kulcs',data:'Adatok',trash:'Kuka'};
const nameOf=p=>NAMES[p]||p.slice(p.lastIndexOf('/')+1);
const parentOf=p=>p.includes('/')?p.slice(0,p.lastIndexOf('/')):null;
const driveOf=p=>p.startsWith('usb')?'usb':p.startsWith('data')?'data':'sys';
const DRIVES={sys:{n:'Ez a gép',i:'drive',total:512*G,used:.61},data:{n:'Adatok',i:'drive',total:1024*G,used:.42,p:'data'},usb:{n:'USB-kulcs',i:'usb',total:32*G,used:.88,p:'usb',eject:1}};
const free=d=>size(DRIVES[d].total*(1-DRIVES[d].used));
const PLACES=[['~','home','#1677ff'],['~/Asztal','screen'],['~/Dokumentumok','file'],['~/Letöltések','down'],['~/Képek','image'],['~/Zene','music'],['~/Videók','video']];
const APP={photos:['Képek','image','#ffc35c','#f0567a'],web:['Böngésző','globe','#4fe3c8','#0a78d0'],music:['Zene','music','#ff8aa8','#d92f6c'],video:['Videók','video','#b08cff','#5b3fd8'],docs:['Dokumentumok','file','#7fd8ff','#2378f0'],text:['Szövegszerkesztő','pencil','#c3ccdd','#5a6685'],gimp:['GIMP','pencil','#c8b99a','#6b5a44'],archive:['Tömörítő','zip','#ffd27a','#e08a12'],office:['Irodai programok','file','#7be0a8','#1f9d55']};
const appIc=k=>{const a=APP[k];return `<span class="app-ic" style="--a:${a[2]};--b:${a[3]}">${svg(a[1])}</span>`};
const appsFor=it=>isImg(it)?['photos','gimp','web']:isVid(it)?['video','web']:ext(it.n)==='mp3'?['music','video']:ext(it.n)==='pdf'?['docs','web']:['odt','ods'].includes(ext(it.n))?['office','text']:['zip','iso'].includes(ext(it.n))?['archive']:['text'];

/* state */
const S={path:'~',hist:['~'],hi:0,view:'grid',sel:new Set(),cur:null,anchor:null,q:'',info:false,hidden:false,sort:'n',asc:true,tabs:null,tab:0,clip:null,
  pins:['~/Dokumentumok/Projektek'],rename:null,undo:null,jobs:[],layer:null,scen:'overview'};
let ITEMS=[];

function listing(){
  let out=[];
  if(S.path==='trash')out=TRASH.map(t=>Object.assign({},t,{p:'trash:'+t.id,at:t.orig}));
  else if(S.q){const q=fold(S.q),walk=d=>{for(const it of FS[d]||[]){if(it.hid&&!S.hidden)continue;const p=d+'/'+it.n;if(fold(it.n).includes(q))out.push(Object.assign({},it,{p,at:d}));if(it.dir)walk(p)}};walk(S.path)}
  else out=(FS[S.path]||[]).filter(it=>S.hidden||!it.hid).map(it=>Object.assign({},it,{p:S.path+'/'+it.n,at:S.path}));
  const key={n:it=>fold(it.n),h:it=>S.path==='trash'?it.del:it.h,k:it=>kind(it),s:it=>it.dir?-1:it.size}[S.sort];
  out.sort((a,b)=>(b.dir-a.dir)||((key(a)<key(b)?-1:key(a)>key(b)?1:0)*(S.asc?1:-1)*(S.sort==='h'?-1:1)));
  return out}
const byP=p=>ITEMS.find(it=>it.p===p);
const selItems=()=>ITEMS.filter(it=>S.sel.has(it.p));
const count=d=>(FS[d]||[]).filter(it=>!it.hid).length;
const total=(p,it)=>it.dir?(FS[p]||[]).reduce((a,c)=>a+total(p+'/'+c.n,c),0):it.size;

/* rendering */
function visual(it,mini){
  if(it.dir)return mini?`<span class="mini">${folderSvg(it.at==='~'&&GLYPH[it.n])}</span>`:`<span class="ic">${folderSvg(it.at==='~'&&GLYPH[it.n])}</span>`;
  if(it.th)return mini?`<span class="mini"><span class="thumb" style="--th:${TH[it.th]}"></span></span>`:`<span class="ic"><span class="thumb${it.th==='portrait'?' tall':''}" style="--th:${TH[it.th]}">${isVid(it)?`<span class="play">${svg('play')}</span>`:''}</span></span>`;
  return mini?`<span class="mini">${docSvg(ext(it.n))}</span>`:`<span class="ic">${docSvg(ext(it.n))}</span>`}

function renderSide(){
  const act=[...PLACES.map(p=>p[0]),...S.pins,'usb','data','trash'].filter(p=>S.path===p||S.path.startsWith(p+'/')).sort((a,b)=>b.length-a.length)[0];
  const place=(p,i,c,extra='')=>`<button class="place${p===act?' sel':''}" data-go="${p}" data-place="${p}"><span class="chip" style="--c:${c}">${svg(i)}</span><span class="t">${esc(nameOf(p))}</span>${extra}</button>`;
  const drive=k=>{const d=DRIVES[k],p=d.p||'';return `<button class="place drive${p&&p===act?' sel':''}" ${p?`data-go="${p}" data-place="${p}"`:'data-sysdrive'} data-drive="${k}"><span class="chip" style="--c:#64748b">${svg(d.i)}</span><span class="t">${d.n}</span><span class="count" title="Összesen ${size(d.total)}">${free(k)} szabad</span>${d.eject?`<span class="eject" data-eject title="Biztonságos eltávolítás">${svg('eject')}</span>`:'<span></span>'}<span class="meter${d.used>.85?' full':''}"><i style="width:${d.used*100}%"></i></span></button>`};
  $('#side').innerHTML=`<h3>Helyek</h3>${PLACES.map(([p,i,c])=>place(p,i,c||'#5b50d6')).join('')}${place('trash','trash','#8a94ad',TRASH.length?`<span class="count">${TRASH.length}</span>`:'')}
    ${S.pins.length?`<h3>Rögzítve</h3>${S.pins.map(p=>place(p,'pin','#0f9f8c')).join('')}`:''}<h3>Meghajtók</h3>${['sys','data','usb'].map(drive).join('')}`}

function crumbs(){
  const c=$('#crumbs');if(c.classList.contains('edit'))return;
  const parts=[];for(let p=S.path;p;p=parentOf(p))parts.unshift(p);
  c.innerHTML=parts.map((p,i)=>`${i?`<span class="sep">${svg('right')}</span>`:''}<button data-go="${p}"${p==='~'?` class="home" title="Saját mappa"`:''}>${p==='~'?(i===parts.length-1&&!S.q?`${svg('home')}Saját mappa`:svg('home')):esc(nameOf(p))}</button>`).join('')+(S.q?`<span class="sep">${svg('right')}</span><button>Keresés: „${esc(S.q)}”</button>`:'')}
function editPath(){const c=$('#crumbs');c.classList.add('edit');c.innerHTML=`<input id="pathIn" value="${esc(S.path.replace(/^~/,'/home/noel').replace(/^usb/,'/run/media/noel/USB-kulcs').replace(/^data/,'/mnt/Adatok'))}" aria-label="Útvonal">`;const i=$('#pathIn');i.focus();i.select();
  const done=ok=>{if(!c.classList.contains('edit'))return;c.classList.remove('edit');if(ok){let v=i.value.trim().replace(/\/+$/,'').replace(/^\/home\/noel/,'~').replace(/^~$/,'~').replace(/^\/run\/media\/noel\/USB-kulcs/,'usb').replace(/^\/mnt\/Adatok/,'data');if(v in FS)go(v);else flash(`Nincs ilyen mappa: ${i.value}`)}crumbs()};
  i.onkeydown=e=>{if(e.key==='Enter')done(true);if(e.key==='Escape'){done(false);$('#files').focus()}e.stopPropagation()};i.onblur=()=>done(false)}

function renderFiles(anim){
  ITEMS=listing();const f=$('#files'),trash=S.path==='trash';
  let html='';
  if(trash&&ITEMS.length)html+=`<div class="banner">${svg('info')}<div><b>Az itt lévő elemek visszaállíthatók.</b><small>A Kukát ürítsd ki, ha végleg meg akarsz szabadulni tőlük. ${ITEMS.length} elem, ${size(ITEMS.reduce((a,it)=>a+it.size,0))}.</small></div><button class="btn danger" data-empty-trash>Kuka ürítése</button></div>`;
  if(!ITEMS.length)html+=S.q?`<div class="empty">${svg('search')}<b>Nincs találat erre: „${esc(S.q)}”</b><span>A(z) ${esc(nameOf(S.path))} mappában és az almappáiban kerestem.</span></div>`
    :trash?`<div class="empty">${svg('trash')}<b>A Kuka üres</b><span>Amit törölsz, ide kerül, és innen még visszaállíthatod.</span></div>`
    :`<div class="empty">${svg('folder')}<b>Ez a mappa üres</b><span>Húzz ide fájlokat, vagy hozz létre egy mappát (Ctrl+Shift+N).</span></div>`;
  else if(S.view==='grid')html+=`<div class="fgrid">${ITEMS.map(it=>`<div class="item${cls(it)}" data-p="${esc(it.p)}" draggable="true" title="${esc(S.q||trash?nameOf(it.at)+' › '+it.n:it.n)}">${visual(it)}${S.rename===it.p?`<input class="rename" value="${esc(it.n)}" aria-label="Új név">`:`<span class="nm">${esc(it.n)}</span>`}</div>`).join('')}</div>`;
  else{const loc=S.q||trash,arrow=k=>S.sort===k?svg(S.asc?'up':'down2'):'';
    html+=`<table class="flist"><thead><tr><th data-sort="n">Név${arrow('n')}</th>${loc?`<th>${trash?'Eredeti hely':'Hely'}</th>`:''}<th data-sort="h">${trash?'Törölve':'Módosítva'}${arrow('h')}</th><th data-sort="k">Típus${arrow('k')}</th><th class="num" data-sort="s">Méret${arrow('s')}</th></tr></thead><tbody>${ITEMS.map(it=>`<tr class="${cls(it).trim()}" data-p="${esc(it.p)}" draggable="true"><td><span>${visual(it,1)}${S.rename===it.p?`<input class="rename" value="${esc(it.n)}" style="text-align:left">`:`<span class="n">${esc(it.n)}</span>`}</span></td>${loc?`<td class="loc">${esc(nameOf(it.at))}</td>`:''}<td>${when(trash?it.del:it.h)}</td><td>${kind(it)}</td><td class="num">${it.dir?`${count(it.p)} elem`:size(it.size)}</td></tr>`).join('')}</tbody></table>`}
  f.innerHTML=html;
  if(anim){f.classList.remove('in');void f.offsetWidth;f.classList.add('in')}
  const r=$('.rename',f);if(r){r.focus();const dot=r.value.lastIndexOf('.');r.setSelectionRange(0,dot>0&&!byP(S.rename).dir?dot:r.value.length);
    r.onkeydown=e=>{e.stopPropagation();if(e.key==='Enter')commitRename(r.value);if(e.key==='Escape'){S.rename=null;render();$('#files').focus()}};r.onblur=()=>S.rename&&commitRename(r.value);r.onmousedown=e=>e.stopPropagation()}}
const cls=it=>(S.sel.has(it.p)?' sel':'')+(S.cur===it.p?' cur':'')+(S.clip?.mode==='cut'&&S.clip.items.some(c=>c.p===it.p)?' cut':'')+(it.hid?' hid':'');

function renderBars(){
  const n=ITEMS.length,sel=selItems(),trash=S.path==='trash',bytes=sel.reduce((a,it)=>a+total(it.p,it),0);
  $('#status').textContent=sel.length?'':`${n} elem${trash?'':` · ${free(driveOf(S.path))} szabad`}`;
  const sb=$('#selbar');sb.classList.toggle('off',!sel.length);
  if(sel.length)sb.innerHTML=`<b>${sel.length} kijelölve <small style="display:inline;font-weight:500">· ${size(bytes)}</small></b>`+(trash?`<button data-act="restore">${svg('restore')}<span>Visszaállítás</span></button><button class="danger" data-act="purge">${svg('trash')}<span>Végleges törlés</span></button>`
    :`<button data-act="copy">${svg('copy')}<span>Másolás</span></button><button data-act="cut">${svg('cut')}<span>Kivágás</span></button>${sel.length===1?`<button data-act="rename">${svg('pencil')}<span>Átnevezés</span></button>`:''}<button data-act="info">${svg('info')}<span>Részletek</span></button><hr><button class="danger" data-act="trash">${svg('trash')}<span>Kukába</span></button>`)+`<button data-act="unselect" aria-label="Kijelölés megszüntetése" title="Esc">${svg('x')}</button>`;
  $('#back').disabled=S.hi===0;$('#fwd').disabled=S.hi>=S.hist.length-1;
  $$('[data-view]').forEach(b=>b.classList.toggle('sel',b.dataset.view===S.view));
  $('#infoBtn').classList.toggle('on',S.info);
  $('#q').placeholder=`Keresés: ${nameOf(S.path)}`;
  $('#find').classList.toggle('on',!!S.q);if($('#q').value!==S.q)$('#q').value=S.q;
  const t=$('#tabs');t.hidden=!S.tabs;
  if(S.tabs)t.innerHTML=S.tabs.map((p,i)=>`<button class="tab${i===S.tab?' sel':''}" data-tab="${i}">${svg(p==='trash'?'trash':'folder')}<span class="t">${esc(nameOf(p))}</span><span class="x" data-close="${i}" title="Lap bezárása (Ctrl+W)">${svg('x')}</span></button>`).join('')+`<button class="add" data-newtab title="Új lap (Ctrl+T)">${svg('plus')}</button>`;
  renderInfo();renderJobs();renderUndo()}

function renderInfo(){
  const box=$('#info');box.hidden=!S.info;$('.fbody').classList.toggle('withinfo',S.info);if(!S.info)return;
  const sel=selItems();
  if(sel.length===1){const it=sel[0],apps=appsFor(it);
    box.innerHTML=`<div class="big" style="${it.th?`--th:${TH[it.th]}`:''}">${it.th?'':it.dir?folderSvg(it.at==='~'&&GLYPH[it.n]):docSvg(ext(it.n))}</div><h4>${esc(it.n)}</h4><dl><dt>Típus</dt><dd>${kind(it)}</dd><dt>Méret</dt><dd>${it.dir?`${count(it.p)} elem, ${size(total(it.p,it))}`:size(it.size)}</dd>${isImg(it)&&ext(it.n)!=='svg'?'<dt>Képméret</dt><dd>4032 × 3024</dd>':''}<dt>${S.path==='trash'?'Törölve':'Módosítva'}</dt><dd>${when(S.path==='trash'?it.del:it.h)}</dd><dt>Hely</dt><dd>${esc(nameOf(it.at))}</dd>${it.dir?'':`<dt>Megnyitja</dt><dd>${APP[apps[0]][0]}</dd>`}</dl><div class="acts">${S.path==='trash'?`<button class="btn" data-act="restore">Visszaállítás</button>`:`<button class="btn" data-act="open">Megnyitás</button>${it.dir?'':`<button class="btn alt" data-act="openwith">Megnyitás ezzel…</button>`}`}</div>`}
  else if(sel.length)box.innerHTML=`<div class="big">${folderSvg()}</div><h4>${sel.length} elem kijelölve</h4><dl><dt>Összesen</dt><dd>${size(sel.reduce((a,it)=>a+total(it.p,it),0))}</dd><dt>Mappák</dt><dd>${sel.filter(i=>i.dir).length}</dd><dt>Fájlok</dt><dd>${sel.filter(i=>!i.dir).length}</dd></dl>`;
  else box.innerHTML=`<div class="big">${S.path==='trash'?`<svg viewBox="0 0 24 24" class="i" style="width:64px;height:64px;opacity:.5">${P.trash}</svg>`:folderSvg(S.path.startsWith('~/')&&!S.path.slice(2).includes('/')&&GLYPH[nameOf(S.path)])}</div><h4>${esc(nameOf(S.path))}</h4><dl><dt>Elemek</dt><dd>${ITEMS.length}</dd><dt>Méret</dt><dd>${size(ITEMS.reduce((a,it)=>a+(S.path==='trash'?it.size:total(it.p,it)),0))}</dd>${S.path==='trash'?'':`<dt>Meghajtó</dt><dd>${DRIVES[driveOf(S.path)].n}</dd><dt>Szabad hely</dt><dd>${free(driveOf(S.path))}</dd>`}</dl><small>Jelölj ki egy elemet a részleteihez. Szóközzel nagyobb előnézet nyílik.</small>`}

function render(anim){renderSide();crumbs();renderFiles(anim);renderBars()}

/* navigation and selection */
function go(p,push=true){if(p===S.path&&!S.q)return;S.q='';if(push){S.hist=S.hist.slice(0,S.hi+1).concat(p);S.hi=S.hist.length-1}S.path=p;S.sel.clear();S.cur=null;S.anchor=null;S.rename=null;
  if(S.tabs)S.tabs[S.tab]=p;if(p==='trash'&&S.view==='grid')S.view='list';render(true);$('#files').focus({preventScroll:true})}
const step=d=>{const i=S.hi+d;if(i<0||i>=S.hist.length)return;S.hi=i;go(S.hist[i],false)};
function select(p,e={}){
  const idx=ITEMS.findIndex(it=>it.p===p);
  if(e.shiftKey&&S.anchor){const a=ITEMS.findIndex(it=>it.p===S.anchor),[lo,hi]=a<idx?[a,idx]:[idx,a];if(!e.ctrlKey)S.sel.clear();ITEMS.slice(lo,hi+1).forEach(it=>S.sel.add(it.p))}
  else if(e.ctrlKey){S.sel.has(p)?S.sel.delete(p):S.sel.add(p);S.anchor=p}
  else{S.sel=new Set([p]);S.anchor=p}
  S.cur=p;refresh()}
function refresh(){renderFiles();renderBars();renderSide()}
function open(it){if(!it)return;if(S.path==='trash')return restore([it]);if(it.dir)return go(it.p);
  if(isImg(it)||isVid(it))return quickLook(it);flash(`Megnyílik ezzel: ${APP[appsFor(it)[0]][0]}`)}

/* rubber band */
let band=null;
function bandStart(e){const f=$('#files'),r=f.getBoundingClientRect();band={x:e.clientX-r.left+f.scrollLeft,y:e.clientY-r.top+f.scrollTop,base:e.ctrlKey?new Set(S.sel):new Set(),el:null};}
function bandMove(e){if(!band)return;const f=$('#files'),r=f.getBoundingClientRect(),x=e.clientX-r.left+f.scrollLeft,y=e.clientY-r.top+f.scrollTop;
  if(!band.el){if(Math.hypot(x-band.x,y-band.y)<5)return;band.el=document.createElement('div');band.el.className='band';f.append(band.el)}
  const L=Math.min(x,band.x),T=Math.min(y,band.y),W=Math.abs(x-band.x),H=Math.abs(y-band.y);Object.assign(band.el.style,{left:L+'px',top:T+'px',width:W+'px',height:H+'px'});
  const sel=new Set(band.base);$$('[data-p]',f).forEach(el=>{const b=el.getBoundingClientRect(),bx=b.left-r.left+f.scrollLeft,by=b.top-r.top+f.scrollTop;
    const hit=bx<L+W&&bx+b.width>L&&by<T+H&&by+b.height>T;el.classList.toggle('sel',hit||band.base.has(el.dataset.p));if(hit)sel.add(el.dataset.p)});band.sel=sel}
function bandEnd(){if(!band)return;if(band.el){band.el.remove();S.sel=band.sel||new Set();S.cur=null;renderBars();renderFiles()}else if(!band.base.size){S.sel.clear();S.cur=null;refresh()}band=null}

/* file operations (sample data only) */
const unique=(dir,n)=>{if(!(FS[dir]||[]).some(it=>it.n===n))return n;const i=n.lastIndexOf('.'),b=i>0?n.slice(0,i):n,x=i>0?n.slice(i):'';for(let k=2;;k++){const c=`${b} (${k})${x}`;if(!FS[dir].some(it=>it.n===c))return c}};
function moveTree(from,to){for(const k of Object.keys(FS))if(k===from||k.startsWith(from+'/')){FS[to+k.slice(from.length)]=FS[k];delete FS[k]}}
function copyTree(from,to){for(const k of Object.keys(FS))if(k===from||k.startsWith(from+'/'))FS[to+k.slice(from.length)]=FS[k].map(it=>({...it}))}
function dropTree(p){for(const k of Object.keys(FS))if(k===p||k.startsWith(p+'/'))delete FS[k]}
function detach(it){FS[it.at]=FS[it.at].filter(x=>x.n!==it.n)}
function place(it,dir,name,mode){const obj={n:name,size:it.size,h:mode==='copy'?0:it.h,th:it.th,hid:it.hid,dir:it.dir};
  FS[dir]=FS[dir].filter(x=>x.n!==name).concat(obj);const to=dir+'/'+name;if(it.dir)(mode==='copy'?copyTree:moveTree)(it.p,to);if(mode!=='copy')detach(it);return to}

function toTrash(items){if(!items.length)return;const ents=items.map(it=>{detach(it);const t=Object.assign({},it,{orig:it.at,del:0,id:++tid});delete t.p;delete t.at;TRASH.unshift(t);return t});
  S.sel.clear();S.cur=null;S.undo={text:`${items.length===1?`„${items[0].n}”`:`${items.length} elem`} a Kukába került`,fn:()=>restore(ents.map(t=>Object.assign({},t,{p:'trash:'+t.id})))};refresh()}
function restore(items){for(const it of items){const t=TRASH.find(x=>'trash:'+x.id===it.p);if(!t)continue;TRASH=TRASH.filter(x=>x!==t);FS[t.orig]=FS[t.orig]||[];
  const n=unique(t.orig,t.n);FS[t.orig].push({n,size:t.size,h:t.h,th:t.th,hid:t.hid,dir:t.dir})}
  S.sel.clear();S.undo=null;refresh();flash(items.length===1?`Visszaállítva ide: ${nameOf(items[0].orig||items[0].at)}`:`${items.length} elem visszaállítva`)}
function purge(items,fromTrash){for(const it of items){if(fromTrash){const t=TRASH.find(x=>'trash:'+x.id===it.p);TRASH=TRASH.filter(x=>x!==t)}else{detach(it);if(it.dir)dropTree(it.p)}}S.sel.clear();S.cur=null;refresh()}
function commitRename(v){const it=byP(S.rename);S.rename=null;v=v.trim();
  if(it&&v&&v!==it.n){if(v.includes('/'))flash('A név nem tartalmazhat „/” jelet.');else if(FS[it.at].some(x=>x.n===v))flash(`Már van „${v}” nevű elem ebben a mappában.`);
    else{const o=FS[it.at].find(x=>x.n===it.n);o.n=v;if(it.dir)moveTree(it.p,it.at+'/'+v);S.sel=new Set([it.at+'/'+v]);S.cur=it.at+'/'+v}}
  render();$('#files').focus()}
function newFolder(){if(S.path==='trash'||S.q)return;const n=unique(S.path,'Új mappa');FS[S.path].push({n,size:0,h:0,dir:true});FS[S.path+'/'+n]=[];const p=S.path+'/'+n;S.sel=new Set([p]);S.cur=p;S.rename=p;render()}
function newFile(){if(S.path==='trash')return;const n=unique(S.path,'Új szövegfájl.txt');FS[S.path].push({n,size:0,h:0,dir:false});const p=S.path+'/'+n;S.sel=new Set([p]);S.cur=p;S.rename=p;render()}

function setClip(mode){const items=selItems();if(!items.length||S.path==='trash')return;S.clip={mode,items,from:S.path};refresh();flash(`${items.length} elem ${mode==='cut'?'kivágva':'másolva'} – illeszd be a helyén (Ctrl+V)`)}
async function paste(){if(!S.clip||S.path==='trash'||S.q)return;const {mode,items,from}=S.clip;
  if(from===S.path){if(mode==='cut')return;for(const it of items){const i=it.n.lastIndexOf('.'),n=unique(S.path,i>0&&!it.dir?`${it.n.slice(0,i)} (másolat)${it.n.slice(i)}`:`${it.n} (másolat)`);place(it,S.path,n,'copy')}return refresh()}
  await transfer(items,S.path,mode==='cut'&&driveOf(from)===driveOf(S.path)?'move':mode==='cut'?'movex':'copy');if(mode==='cut')S.clip=null}
async function transfer(items,dest,mode){
  if(items.some(it=>dest===it.p||dest.startsWith(it.p+'/')))return flash('Egy mappát nem lehet önmagába tenni.');
  if(mode!=='copy'&&items.every(it=>it.at===dest))return;
  const plan=[];let same=null;const clashes=items.filter(it=>(FS[dest]||[]).some(x=>x.n===it.n));let left=clashes.length;
  for(const it of items){let n=it.n;const old=(FS[dest]||[]).find(x=>x.n===n);
    if(old){left--;const a=same||await askConflict(it,old,dest,left);if(!a)return;if(a.all)same=a;if(a.c==='skip')continue;if(a.c==='both')n=unique(dest,n)}plan.push([it,n])}
  if(!plan.length)return;const bytes=plan.reduce((a,[it])=>a+total(it.p,it),0);
  if(mode==='move'||bytes<30*M){plan.forEach(([it,n])=>place(it,dest,n,mode==='copy'?'copy':'move'));S.sel.clear();refresh();flash(`${plan.length} elem ${mode==='copy'?'átmásolva':'áthelyezve'} ide: ${nameOf(dest)}`);return}
  startJob(plan,dest,mode==='copy'?'copy':'move',bytes)}

/* progress of copying */
function startJob(plan,dest,mode,bytes){const j={id:++tid,plan,dest,mode,bytes,p:0,paused:false,done:false};S.jobs.push(j);renderJobs();
  j.timer=setInterval(()=>{if(j.paused)return;j.p=Math.min(1,j.p+.004+Math.random()*.004);if(j.p>=1){clearInterval(j.timer);j.done=true;plan.forEach(([it,n])=>place(it,dest,n,mode));refresh();setTimeout(()=>{S.jobs=S.jobs.filter(x=>x!==j);renderJobs()},4000)}renderJobs()},140)}
function renderJobs(){$('#jobs').innerHTML=S.jobs.map(j=>{const cur=j.plan[Math.min(j.plan.length-1,Math.floor(j.p*j.plan.length))],speed=j.mode==='copy'?38:52,left=Math.max(1,Math.round(j.bytes*(1-j.p)/(speed*M)));
  const r=15,c=2*Math.PI*r;return `<div class="job glass${j.paused?' paused':''}${j.done?' done':''}"><header><svg class="ring" viewBox="0 0 34 34"><circle cx="17" cy="17" r="${r}" fill="none" stroke="var(--line)" stroke-width="3"/><circle cx="17" cy="17" r="${r}" fill="none" stroke="${j.done?'#22a06b':j.paused?'var(--sub)':'var(--accent)'}" stroke-width="3" stroke-linecap="round" stroke-dasharray="${c}" stroke-dashoffset="${c*(1-j.p)}" transform="rotate(-90 17 17)"/>${j.done?`<path d="M11 17.5l4 4 8-8" fill="none" stroke="#22a06b" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>`:''}</svg>
  <div><b>${j.done?`Kész: ${j.plan.length} elem ${j.mode==='copy'?'átmásolva':'áthelyezve'}`:`${j.plan.length} elem ${j.mode==='copy'?'másolása':'áthelyezése'}`}</b><small>ide: ${esc(nameOf(j.dest))}</small></div>
  <div class="ctl">${j.done?`<button data-job-open="${j.id}" title="Megnyitás">${svg('open')}</button>`:`<button data-job-pause="${j.id}" title="${j.paused?'Folytatás':'Szünet'}">${svg(j.paused?'play':'pause')}</button><button data-job-stop="${j.id}" title="Megszakítás">${svg('x')}</button>`}</div></header>
  ${j.done?'':`<div class="bar2" style="--p:${j.p*100}%"><i></i></div><div class="meta"><span>${size(j.bytes*j.p)} / ${size(j.bytes)}</span><span>${j.paused?'Szüneteltetve':`${speed} MB/s · kb. ${left<60?`${left} mp`:`${Math.round(left/60)} perc`} van hátra`}</span></div><div class="now">${esc(cur[1])}</div>`}</div>`}).join('')}

/* undo toast and short messages */
let flashT;
function renderUndo(){const u=$('#undo');if(!S.undo||S.sel.size){if(!u.dataset.flash)u.innerHTML='';return}u.dataset.flash='';u.innerHTML=`<div class="undo">${svg('trash')}<span>${esc(S.undo.text)}</span><button class="btn alt" data-undo>Visszavonás <kbd style="font:500 11px Inter;opacity:.6">Ctrl+Z</kbd></button><button class="x" data-unundo aria-label="Bezárás">${svg('x')}</button></div>`}
function flash(t){const u=$('#undo');S.undo=null;u.dataset.flash='1';u.innerHTML=`<div class="undo top" style="padding-right:16px">${svg('info')}<span>${esc(t)}</span></div>`;clearTimeout(flashT);flashT=setTimeout(()=>{u.dataset.flash='';u.innerHTML=''},2600)}

/* dialogs over the window */
function layer(html,cls='overlay'){const l=$('#layer');l.innerHTML=`<div class="${cls}">${html}</div>`;S.layer=l.firstChild;
  l.firstChild.onmousedown=e=>{if(e.target===l.firstChild)closeLayer()};const b=$('[data-focus]',l)||$('button',l);b&&b.focus();return l.firstChild}
function closeLayer(v){const l=$('#layer');if(l.resolve){l.resolve(v);l.resolve=null}l.innerHTML='';S.layer=null;$('#files').focus({preventScroll:true})}
function confirmDelete(items,fromTrash){if(!items.length)return;const bytes=items.reduce((a,it)=>a+(fromTrash?it.size:total(it.p,it)),0);
  layer(`<div class="dlg" role="alertdialog"><div class="ico">${svg('trash')}</div><h4>${items.length===1?`Véglegesen törlöd: „${esc(items[0].n)}”?`:`Véglegesen törlöd ezt a ${items.length} elemet?`}</h4><p>${fromTrash?'Ezután már nem lehet visszaállítani őket.':'Nem kerülnek a Kukába, ezért nem lehet visszaállítani őket.'} Összesen ${size(bytes)}.</p>${items.length>1?`<div class="list">${items.map(it=>`<div><span>${esc(it.n)}</span><span>${it.dir?'mappa':size(it.size)}</span></div>`).join('')}</div>`:''}<footer><button class="btn alt" data-focus data-close-layer>Mégse</button><button class="btn danger" data-do-purge>Végleges törlés</button></footer></div>`);
  $('[data-do-purge]').onclick=()=>{closeLayer();purge(items,fromTrash)}}
function emptyTrash(){if(!TRASH.length)return;layer(`<div class="dlg" role="alertdialog"><div class="ico">${svg('trash')}</div><h4>Kiüríted a Kukát?</h4><p>A benne lévő ${TRASH.length} elem (${size(TRASH.reduce((a,t)=>a+t.size,0))}) végleg törlődik, és nem lehet visszaállítani.</p><footer><button class="btn alt" data-focus data-close-layer>Mégse</button><button class="btn danger" data-do-empty>Kuka ürítése</button></footer></div>`);
  $('[data-do-empty]').onclick=()=>{closeLayer();TRASH=[];S.sel.clear();refresh()}}
function askConflict(it,old,dest,left){return new Promise(res=>{
  const th=x=>x.th?`--th:${TH[x.th]}`:'--th:var(--fill2)',newer=it.h<old.h;
  const ver=(x,label,isNew)=>`<div class="ver"><div class="th" style="${th(x)}">${x.th?'':`<span style="display:grid;place-items:center;height:100%">${x.dir?folderSvg():docSvg(ext(x.n))}</span>`}<span class="tag${isNew?' new':''}">${isNew?'Újabb':label}</span></div><b>${label}</b><small>${x.dir?'mappa':size(x.size)} · ${when(x.h)}</small></div>`;
  layer(`<div class="dlg wide" role="alertdialog"><div class="ico blue">${svg('copy')}</div><h4>Már van „${esc(it.n)}” nevű ${it.dir?'mappa':'fájl'} a(z) ${esc(nameOf(dest))} mappában</h4><p>Melyiket szeretnéd megtartani?</p>
    <div class="versions">${ver(old,'Ami már ott van',!newer&&old.h<it.h)}${ver(it,'Amit most hozol',newer)}</div>
    <div class="opts"><button class="opt def" data-c="replace" data-focus>${svg('restore')}<div><b>Csere</b><small>A régi ${it.dir?'mappa tartalma felülíródik':'fájl helyére az új kerül'}.</small></div></button><button class="opt" data-c="both">${svg('copy')}<div><b>Mindkettő megtartása</b><small>Az új neve „${esc(unique(dest,it.n))}” lesz.</small></div></button><button class="opt" data-c="skip">${svg('right')}<div><b>Kihagyás</b><small>Ez a ${it.dir?'mappa':'fájl'} nem kerül át.</small></div></button></div>
    ${left>0?`<label class="same"><button class="sw" role="switch" aria-checked="false" id="sameSw"></button>A többi ${left} ütközésnél is ezt</label>`:''}
    <footer><button class="btn alt" data-close-layer>Az egész megszakítása</button></footer></div>`);
  const l=$('#layer');l.resolve=res;
  const sw=$('#sameSw');if(sw)sw.onclick=()=>sw.setAttribute('aria-checked',sw.getAttribute('aria-checked')!=='true');
  $$('[data-c]',l).forEach(b=>b.onclick=()=>{const all=sw&&sw.getAttribute('aria-checked')==='true';l.resolve=null;closeLayer();res({c:b.dataset.c,all})})})}
function quickLook(it){const imgs=ITEMS.filter(x=>!x.dir),i=imgs.findIndex(x=>x.p===it.p);
  const box=layer(`<div class="box glass"><header><div><b>${esc(it.n)}</b><small>${kind(it)} · ${size(it.size)} · ${when(it.h)} · ${i+1}/${imgs.length}</small></div><button class="btn alt" data-act="openql">Megnyitás: ${APP[appsFor(it)[0]][0]}</button><button class="iconbtn" data-close-layer aria-label="Bezárás (Szóköz)">${svg('x')}</button></header>${it.th?`<div class="pic" style="--th:${TH[it.th]}"></div>`:`<div class="pic" style="--th:var(--fill);display:grid;place-items:center"><div style="width:160px">${docSvg(ext(it.n))}</div></div>`}</div>`,'ql');
  box.dataset.p=it.p;S.sel=new Set([it.p]);S.cur=it.p;renderFiles();renderBars()}
function keySheet(){const sec=(h,rows)=>`<div><h5>${h}</h5>${rows.map(([a,k])=>`<div class="k"><span>${a}</span><span><kbd>${k}</kbd></span></div>`).join('')}</div>`;
  layer(`<div class="dlg"><h4>Gyorsbillentyűk</h4><p>Ez az ablak a Ctrl+? vagy az F1 billentyűvel, és a ⋯ menüből nyílik.</p><div class="cols">
  ${sec('Mozgás',[['Vissza','Alt+←'],['Előre','Alt+→'],['Egy szinttel feljebb','Alt+↑'],['Útvonal beírása','Ctrl+L'],['Keresés','Ctrl+F'],['Saját mappa','Alt+Home'],['Frissítés','F5']])}
  ${sec('Kijelölés és szerkesztés',[['Megnyitás','Enter'],['Előnézet','Szóköz'],['Mindet kijelöli','Ctrl+A'],['Másolás','Ctrl+C'],['Kivágás','Ctrl+X'],['Beillesztés','Ctrl+V'],['Átnevezés','F2'],['Visszavonás','Ctrl+Z']])}
  ${sec('Törlés és mappák',[['Kukába','Delete'],['Végleges törlés','Shift+Delete'],['Új mappa','Ctrl+Shift+N'],['Részletek','Alt+Enter']])}
  ${sec('Nézet',[['Rács','Ctrl+1'],['Részletes lista','Ctrl+2'],['Nagyobb ikonok','Ctrl++'],['Kisebb ikonok','Ctrl+−'],['Rejtett fájlok','Ctrl+H'],['Részletek panel','Alt+P']])}
  ${sec('Lapok',[['Új lap','Ctrl+T'],['Mappa új lapon','Ctrl+Enter'],['Lap bezárása','Ctrl+W'],['Következő lap','Ctrl+Tab'],['Előző lap','Ctrl+Shift+Tab']])}
  ${sec('Egérrel',[['Több elem','Ctrl+kattintás'],['Tartomány','Shift+kattintás'],['Kijelölő keret','húzás üres helyről'],['Másolás húzással','Ctrl+húzás'],['Mappa új lapon','középső gomb']])}
  </div><footer><button class="btn" data-close-layer data-focus>Rendben</button></footer></div>`,'keys')}

/* context menus */
function menu(items,x,y,el=$('#menu')){
  el.innerHTML=items.map((m,i)=>m==='-'?'<hr>':`<button role="menuitem" data-mi="${i}" class="${m.def?'def ':''}${m.danger?'danger ':''}"${m.dis?' disabled':''}>${m.check!==undefined?`<span class="check">${m.check?svg('check'):''}</span>`:m.app?appIc(m.app):m.i?svg(m.i):'<span class="check"></span>'}<span class="lbl">${esc(m.t)}</span>${m.k?`<kbd>${m.k}</kbd>`:''}${m.sub?svg('right'):''}</button>`).join('');
  el.hidden=false;const w=el.offsetWidth,h=el.offsetHeight;el.style.left=Math.max(6,Math.min(x,innerWidth-w-6))+'px';el.style.top=Math.max(6,Math.min(y,innerHeight-h-6))+'px';
  el.classList.remove('on');void el.offsetWidth;
  $$('[data-mi]',el).forEach(b=>{const m=items[b.dataset.mi];
    b.onmouseenter=()=>{if(el.id==='menu'){$$('button',el).forEach(x=>x.classList.remove('open'));if(m.sub){b.classList.add('open');const r=b.getBoundingClientRect();menu(m.sub,r.right+4,r.top-6,$('#submenu'))}else $('#submenu').hidden=true}};
    b.onclick=e=>{e.stopPropagation();if(m.sub){const r=b.getBoundingClientRect();b.classList.add('open');return menu(m.sub,r.right+4,r.top-6,$('#submenu'))}closeMenus();m.fn&&m.fn()}})}
const closeMenus=()=>{$('#menu').hidden=$('#submenu').hidden=true};
function openWith(it){return [...appsFor(it).map((k,i)=>({t:APP[k][0]+(i?'':' (alapértelmezett)'),app:k,fn:()=>flash(`Megnyílik ezzel: ${APP[k][0]}`)})),'-',{t:'Másik alkalmazás…',i:'grid',fn:()=>flash('Itt a saját „Mivel nyissam meg?” ablakunk nyílik (shell/chooser).')}]}
function itemMenu(e,it){
  if(!S.sel.has(it.p))select(it.p);const sel=selItems(),one=sel.length===1;
  if(S.path==='trash')return menu([{t:'Visszaállítás',i:'restore',def:1,fn:()=>restore(sel)},{t:'Részletek',i:'info',k:'Alt+Enter',fn:()=>{S.info=true;renderBars()}},'-',{t:'Végleges törlés',i:'trash',danger:1,k:'Shift+Del',fn:()=>confirmDelete(sel,true)}],e.clientX,e.clientY);
  menu([{t:one?'Megnyitás':`${sel.length} elem megnyitása`,i:'open',def:1,k:'Enter',dis:!one&&sel.some(x=>x.dir),fn:()=>open(it)},
    ...(it.dir?[{t:'Megnyitás új lapon',i:'tab',k:'Ctrl+Enter',fn:()=>newTab(it.p)}]:one?[{t:'Megnyitás ezzel',i:'grid',sub:openWith(it)}]:[]),
    ...(S.q?[{t:'Mutasd a mappájában',i:'folder',fn:()=>{const p=it.p;go(it.at);select(p)}}]:[]),'-',
    {t:'Kivágás',i:'cut',k:'Ctrl+X',fn:()=>setClip('cut')},{t:'Másolás',i:'copy',k:'Ctrl+C',fn:()=>setClip('copy')},...(it.dir?[{t:'Beillesztés ide',i:'paste',dis:!S.clip,fn:()=>S.clip&&transfer(S.clip.items,it.p,driveOf(S.clip.from)===driveOf(it.p)&&S.clip.mode==='cut'?'move':S.clip.mode==='cut'?'movex':'copy')}]:[]),
    {t:'Átnevezés',i:'pencil',k:'F2',dis:!one,fn:()=>{S.rename=it.p;renderFiles()}},'-',
    {t:'Tömörítés ZIP-fájlba',i:'zip',fn:()=>{const n=unique(it.at,(one?it.n.replace(/\.[^.]+$/,''):'Archívum')+'.zip');FS[it.at].push({n,size:sel.reduce((a,x)=>a+total(x.p,x),0)*.7,h:0});refresh();flash(`Elkészült: ${n}`)}},
    ...(it.dir?[{t:S.pins.includes(it.p)?'Levétel az oldalsávról':'Rögzítés az oldalsávon',i:'pin',fn:()=>{S.pins=S.pins.includes(it.p)?S.pins.filter(p=>p!==it.p):S.pins.concat(it.p);renderSide()}},{t:'Megnyitás a Terminálban',i:'term',fn:()=>flash('Megnyílik a Terminál ebben a mappában.')}]:[]),'-',
    {t:'Részletek',i:'info',k:'Alt+Enter',fn:()=>{S.info=true;renderBars()}},'-',{t:'Áthelyezés a Kukába',i:'trash',danger:1,k:'Delete',fn:()=>toTrash(selItems())}],e.clientX,e.clientY)}
function sortSub(){return [...[['n','Név'],['h','Módosítás ideje'],['k','Típus'],['s','Méret']].map(([k,t])=>({t,check:S.sort===k,fn:()=>{S.sort=k;refresh()}})),'-',{t:'Növekvő',check:S.asc,fn:()=>{S.asc=true;refresh()}},{t:'Csökkenő',check:!S.asc,fn:()=>{S.asc=false;refresh()}}]}
function bgMenu(e){
  S.sel.clear();S.cur=null;refresh();
  if(S.path==='trash')return menu([{t:'Kuka ürítése',i:'trash',danger:1,dis:!TRASH.length,fn:emptyTrash},'-',{t:'Rendezés',i:'sort',sub:sortSub()}],e.clientX,e.clientY);
  menu([{t:'Új mappa',i:'newfolder',k:'Ctrl+Shift+N',fn:newFolder},{t:'Új fájl',i:'file',sub:[{t:'Üres szövegfájl',i:'file',fn:newFile},{t:'Szöveges dokumentum',app:'office',fn:newFile},{t:'Táblázat',app:'office',fn:newFile}]},
    {t:S.clip?`Beillesztés (${S.clip.items.length} elem)`:'Beillesztés',i:'paste',k:'Ctrl+V',dis:!S.clip,fn:paste},'-',
    {t:'Nézet',i:'grid',sub:[{t:'Rács',check:S.view==='grid',k:'Ctrl+1',fn:()=>setView('grid')},{t:'Részletes lista',check:S.view==='list',k:'Ctrl+2',fn:()=>setView('list')},'-',{t:'Rejtett fájlok',check:S.hidden,k:'Ctrl+H',fn:toggleHidden}]},
    {t:'Rendezés',i:'sort',sub:sortSub()},{t:'Mindet kijelöli',i:'selall',k:'Ctrl+A',fn:selectAll},'-',
    {t:'Megnyitás a Terminálban',i:'term',fn:()=>flash('Megnyílik a Terminál ebben a mappában.')},{t:'Mappa részletei',i:'info',fn:()=>{S.info=true;renderBars()}}],e.clientX,e.clientY)}
function placeMenu(e,el){const p=el.dataset.place,dk=el.dataset.drive;
  if(el.hasAttribute('data-sysdrive'))return menu([{t:'Tárhely a Gépházban',i:'gauge',def:1,fn:sysDrive}],e.clientX,e.clientY);
  if(p==='trash')return menu([{t:'Megnyitás',i:'open',def:1,fn:()=>go('trash')},'-',{t:'Kuka ürítése',i:'trash',danger:1,dis:!TRASH.length,fn:emptyTrash}],e.clientX,e.clientY);
  menu([{t:'Megnyitás',i:'open',def:1,fn:()=>go(p)},{t:'Megnyitás új lapon',i:'tab',fn:()=>newTab(p)},
    ...(S.pins.includes(p)?['-',{t:'Levétel az oldalsávról',i:'pin',fn:()=>{S.pins=S.pins.filter(x=>x!==p);renderSide()}}]:[]),
    ...(dk&&DRIVES[dk].eject?['-',{t:'Biztonságos eltávolítás',i:'eject',fn:eject}]:[])],e.clientX,e.clientY)}
function moreMenu(e){const r=e.currentTarget.getBoundingClientRect();menu([{t:'Új mappa',i:'newfolder',k:'Ctrl+Shift+N',fn:newFolder},{t:'Új lap',i:'tab',k:'Ctrl+T',fn:()=>newTab(S.path)},'-',
  {t:'Rejtett fájlok',check:S.hidden,k:'Ctrl+H',fn:toggleHidden},{t:'Rendezés',i:'sort',sub:sortSub()},'-',{t:'Gyorsbillentyűk',i:'keys',k:'Ctrl+?',fn:keySheet}],r.right-232,r.bottom+6)}
const sysDrive=()=>flash('Megnyílik a Gépház Tárhely oldala.');
const eject=()=>flash('Az USB-kulcs biztonságosan eltávolítható.');
const setView=v=>{S.view=v;refresh()};
const toggleHidden=()=>{S.hidden=!S.hidden;refresh();flash(S.hidden?'A rejtett fájlok látszanak':'A rejtett fájlok el vannak rejtve')};
const selectAll=()=>{S.sel=new Set(ITEMS.map(it=>it.p));refresh()};
function newTab(p){if(!S.tabs){S.tabs=[S.path];S.tab=0}S.tabs.push(p);S.tab=S.tabs.length-1;S.hist=[p];S.hi=0;S.path='';go(p,false)}
function closeTab(i){if(!S.tabs)return;S.tabs.splice(i,1);if(i<S.tab)S.tab--;if(S.tabs.length<2){const p=S.tabs[0];S.tabs=null;S.tab=0;S.path='';return go(p,false)}S.tab=Math.min(S.tab,S.tabs.length-1);S.path='';go(S.tabs[S.tab],false)}

/* events */
const F=$('#files');
F.addEventListener('mousedown',e=>{if(e.button!==0)return;closeMenus();const t=e.target.closest('[data-p]');if(t){if(!e.ctrlKey&&!e.shiftKey&&S.sel.has(t.dataset.p))return;select(t.dataset.p,e);return}
  if(e.target.closest('th,.banner,.rename'))return;bandStart(e);e.preventDefault();F.focus({preventScroll:true})});
F.addEventListener('click',e=>{const t=e.target.closest('[data-p]');if(t&&!e.ctrlKey&&!e.shiftKey&&S.sel.size>1&&S.sel.has(t.dataset.p)&&!band)select(t.dataset.p)});
addEventListener('mousemove',bandMove);addEventListener('mouseup',bandEnd);
F.addEventListener('dblclick',e=>{const t=e.target.closest('[data-p]');if(t)open(byP(t.dataset.p))});
F.addEventListener('auxclick',e=>{const t=e.target.closest('[data-p]');if(e.button===1&&t&&byP(t.dataset.p).dir)newTab(t.dataset.p)});
F.addEventListener('contextmenu',e=>{e.preventDefault();const t=e.target.closest('[data-p]');t?itemMenu(e,byP(t.dataset.p)):bgMenu(e)});
F.addEventListener('click',e=>{const th=e.target.closest('th[data-sort]');if(th){const k=th.dataset.sort;S.asc=S.sort===k?!S.asc:true;S.sort=k;refresh()}if(e.target.closest('[data-empty-trash]'))emptyTrash()});
/* drag and drop onto folders and places */
let dragged=null;
document.addEventListener('dragstart',e=>{const t=e.target.closest?.('[data-p]');if(!t)return;if(!S.sel.has(t.dataset.p))select(t.dataset.p);dragged=selItems();e.dataTransfer.setData('text/plain',dragged.map(x=>x.n).join('\n'));e.dataTransfer.effectAllowed='copyMove'});
const dropTarget=e=>{const t=e.target.closest?.('[data-p],[data-place]');if(!t||!dragged)return null;const p=t.dataset.p||t.dataset.place;if(t.dataset.p&&!byP(p)?.dir)return null;if(dragged.some(x=>x.p===p))return null;return [t,p]};
document.addEventListener('dragover',e=>{const d=dropTarget(e);$$('.drop').forEach(x=>x!==d?.[0]&&x.classList.remove('drop'));if(!d)return;e.preventDefault();d[0].classList.add('drop');e.dataTransfer.dropEffect=e.ctrlKey||driveOf(d[1])!==driveOf(dragged[0].at)?'copy':'move'});
document.addEventListener('drop',e=>{const d=dropTarget(e);$$('.drop').forEach(x=>x.classList.remove('drop'));if(!d)return;e.preventDefault();const items=dragged;dragged=null;
  if(d[1]==='trash')return S.path!=='trash'&&toTrash(items);if(S.path==='trash')return;transfer(items,d[1],e.ctrlKey?'copy':driveOf(d[1])===driveOf(items[0].at)?'move':'copy')});
document.addEventListener('dragend',()=>{dragged=null;$$('.drop').forEach(x=>x.classList.remove('drop'))});

$('#side').addEventListener('click',e=>{if(e.target.closest('[data-eject]')){e.stopPropagation();return eject()}if(e.target.closest('[data-sysdrive]'))return sysDrive();const b=e.target.closest('[data-go]');b&&go(b.dataset.go)});
$('#side').addEventListener('contextmenu',e=>{const b=e.target.closest('.place');if(!b)return;e.preventDefault();placeMenu(e,b)});
$('#crumbs').addEventListener('click',e=>{const b=e.target.closest('[data-go]');if(b)return go(b.dataset.go);if(e.target===$('#crumbs'))editPath()});
$('#back').onclick=()=>step(-1);$('#fwd').onclick=()=>step(1);
$$('[data-view]').forEach(b=>b.onclick=()=>setView(b.dataset.view));
$('#infoBtn').onclick=()=>{S.info=!S.info;renderBars()};
$('#moreBtn').onclick=e=>{e.stopPropagation();moreMenu(e)};
$('#q').oninput=e=>{S.q=e.target.value;S.sel.clear();S.cur=null;renderFiles();renderBars();crumbs()};
$('#q').onkeydown=e=>{if(e.key==='Escape'){S.q='';refresh();crumbs();F.focus()}if(e.key==='Enter'||e.key==='ArrowDown'){F.focus();ITEMS[0]&&select(ITEMS[0].p)}e.stopPropagation()};
$('#qclear').onclick=e=>{e.preventDefault();S.q='';refresh();crumbs();$('#q').focus()};
$('#selbar').onclick=e=>{const a=e.target.closest('[data-act]')?.dataset.act;a&&act(a)};
$('#info').onclick=e=>{const a=e.target.closest('[data-act]')?.dataset.act;a&&act(a)};
$('#tabs').onclick=e=>{const c=e.target.closest('[data-close]');if(c)return closeTab(+c.dataset.close);if(e.target.closest('[data-newtab]'))return newTab(S.path);const t=e.target.closest('[data-tab]');if(t){S.tab=+t.dataset.tab;S.hist=[S.tabs[S.tab]];S.hi=0;S.path='';go(S.tabs[S.tab],false)}};
$('#tabs').onauxclick=e=>{const t=e.target.closest('[data-tab]');if(e.button===1&&t)closeTab(+t.dataset.tab)};
$('#jobs').onclick=e=>{const b=e.target.closest('button');if(!b)return;const id=+(b.dataset.jobPause||b.dataset.jobStop||b.dataset.jobOpen),j=S.jobs.find(x=>x.id===id);if(!j)return;
  if(b.dataset.jobPause){j.paused=!j.paused;renderJobs()}else if(b.dataset.jobStop){clearInterval(j.timer);S.jobs=S.jobs.filter(x=>x!==j);renderJobs();flash('A másolás megszakítva, semmi nem került át.')}else go(j.dest)};
$('#undo').onclick=e=>{if(e.target.closest('[data-undo]'))S.undo?.fn();if(e.target.closest('[data-unundo]')){S.undo=null;renderUndo()}};
$('#layer').onclick=e=>{if(e.target.closest('[data-close-layer]'))closeLayer(null);if(e.target.closest('[data-act=openql]')){closeLayer();flash('Megnyílik az alapértelmezett alkalmazásban.')}};
document.addEventListener('mousedown',e=>{if(!e.target.closest('.fm-menu'))closeMenus()});
F.addEventListener('scroll',closeMenus);
function act(a){const sel=selItems();({copy:()=>setClip('copy'),cut:()=>setClip('cut'),rename:()=>{S.rename=sel[0].p;renderFiles()},info:()=>{S.info=true;renderBars()},trash:()=>toTrash(sel),
  restore:()=>restore(sel),purge:()=>confirmDelete(sel,true),unselect:()=>{S.sel.clear();S.cur=null;refresh()},open:()=>open(sel[0]),openwith:()=>{const r=$('[data-act=openwith]').getBoundingClientRect();menu(openWith(sel[0]),r.left,r.bottom+6)}})[a]?.()}

/* keyboard */
function columns(){const els=$$('.item',F);if(els.length<2)return 1;const t=els[0].offsetTop;let n=0;for(const el of els){if(el.offsetTop!==t)break;n++}return n}
function move(d,e){if(!ITEMS.length)return;let i=ITEMS.findIndex(it=>it.p===S.cur);i=i<0?0:Math.max(0,Math.min(ITEMS.length-1,i+d));select(ITEMS[i].p,{shiftKey:e.shiftKey});$(`[data-p="${CSS.escape(ITEMS[i].p)}"]`,F)?.scrollIntoView({block:'nearest'})}
document.addEventListener('keydown',e=>{
  if(!(e.target===document.body||e.target.closest('#win')))return;
  if(e.target.matches('input')&&e.target.id!=='q')return;
  const k=e.key,c=e.ctrlKey||e.metaKey;
  if(S.layer){if(k==='Escape'||(k===' '&&S.layer.classList.contains('ql'))){e.preventDefault();closeLayer(null)}
    else if(S.layer.classList.contains('ql')&&(k==='ArrowRight'||k==='ArrowLeft')){const imgs=ITEMS.filter(x=>!x.dir),i=imgs.findIndex(x=>x.p===S.layer.dataset.p),n=imgs[(i+(k==='ArrowRight'?1:-1)+imgs.length)%imgs.length];quickLook(n)}return}
  if(e.target.id==='q')return;
  if(k==='Escape'){closeMenus();if(S.sel.size){S.sel.clear();S.cur=null;refresh()}return}
  if(c&&k.toLowerCase()==='f'){e.preventDefault();return $('#q').focus()}
  if(c&&k.toLowerCase()==='l'){e.preventDefault();return editPath()}
  if((c&&(k==='?'||k==='/'))||k==='F1'){e.preventDefault();return keySheet()}
  if(e.altKey&&k==='ArrowLeft')return step(-1);if(e.altKey&&k==='ArrowRight')return step(1);
  if(e.altKey&&k==='ArrowUp'){const p=parentOf(S.path);return p&&go(p)}
  if(e.altKey&&k==='Home')return go('~');
  if(e.altKey&&k.toLowerCase()==='p'){S.info=!S.info;return renderBars()}
  if(e.altKey&&k==='Enter'){S.info=true;return renderBars()}
  if(k==='Backspace')return step(-1);
  if(c&&k==='1')return e.preventDefault(),setView('grid');if(c&&k==='2')return e.preventDefault(),setView('list');
  if(c&&k.toLowerCase()==='h')return e.preventDefault(),toggleHidden();
  if(c&&k.toLowerCase()==='t')return e.preventDefault(),newTab(S.path);
  if(c&&k.toLowerCase()==='w'&&S.tabs)return e.preventDefault(),closeTab(S.tab);
  if(c&&k==='Tab'&&S.tabs){e.preventDefault();S.tab=(S.tab+(e.shiftKey?-1:1)+S.tabs.length)%S.tabs.length;S.hist=[S.tabs[S.tab]];S.hi=0;const p=S.tabs[S.tab];S.path='';return go(p,false)}
  if(c&&e.shiftKey&&k.toLowerCase()==='n')return e.preventDefault(),newFolder();
  if(c&&k.toLowerCase()==='a')return e.preventDefault(),selectAll();
  if(c&&k.toLowerCase()==='c')return setClip('copy');if(c&&k.toLowerCase()==='x')return setClip('cut');if(c&&k.toLowerCase()==='v')return paste();
  if(c&&k.toLowerCase()==='z'){return S.undo&&S.undo.fn()}
  if(c&&(k==='+'||k==='='||k==='-')){e.preventDefault();const v=parseInt(getComputedStyle(F).getPropertyValue('--cell'))||108;F.style.setProperty('--cell',Math.max(88,Math.min(168,v+(k==='-'?-20:20)))+'px');return}
  if(k==='F5')return e.preventDefault(),render(true);
  if(k==='F2'&&S.cur&&S.path!=='trash'){S.rename=S.cur;return renderFiles()}
  if(k==='Delete'){const sel=selItems();if(!sel.length)return;return S.path==='trash'||e.shiftKey?confirmDelete(sel,S.path==='trash'):toTrash(sel)}
  if(k==='Enter'){const it=byP(S.cur);if(c&&it?.dir)return newTab(it.p);return open(it)}
  if(k===' '){e.preventDefault();const it=byP(S.cur);return it&&!it.dir?quickLook(it):null}
  const cols=S.view==='grid'?columns():1;
  if(k==='ArrowRight'&&S.view==='grid')return e.preventDefault(),move(1,e);if(k==='ArrowLeft'&&S.view==='grid')return e.preventDefault(),move(-1,e);
  if(k==='ArrowDown')return e.preventDefault(),move(cols,e);if(k==='ArrowUp')return e.preventDefault(),move(-cols,e);
  if(k==='Home')return move(-1e6,e);if(k==='End')return move(1e6,e);
  /* type-ahead: jump to the first name starting with the letters typed */
  if(k.length===1&&!c&&!e.altKey){clearTimeout(typeT);typed+=fold(k);typeT=setTimeout(()=>typed='',900);const it=ITEMS.find(x=>fold(x.n).startsWith(typed));it&&select(it.p)}});
let typed='',typeT;

/* states of the review bar */
const reset=()=>{clearTimeout(S.later);closeMenus();closeLayer();S.jobs.forEach(j=>clearInterval(j.timer));Object.assign(S,{sel:new Set(),cur:null,anchor:null,q:'',info:false,tabs:null,tab:0,clip:null,rename:null,undo:null,jobs:[],hidden:false,sort:'n',asc:true,view:'grid'});
  loadData();$('#undo').dataset.flash='';$('#undo').innerHTML='';F.style.removeProperty('--cell');$$('.band.demo').forEach(b=>b.remove())};
const at=(p,view='grid')=>{S.view=view;S.hist=[p];S.hi=0;S.path='';go(p,false)};
const pick=(...names)=>{S.sel=new Set(names.map(n=>S.path+'/'+n));S.cur=S.path+'/'+names[names.length-1];S.anchor=S.cur;refresh()};
const rectOf=p=>$(`[data-p="${CSS.escape(p)}"]`,F).getBoundingClientRect();
const SCEN=[
 ['overview','Áttekintés',()=>at('~/Képek')],
 ['grid','Rács',()=>at('~')],
 ['list','Lista',()=>at('~/Letöltések','list')],
 ['select','Kijelölés',()=>{at('~/Képek');pick('balaton-01.jpg','balaton-02.jpg','naplemente.jpg','erdei túra.jpg');
   const a=rectOf('~/Képek/balaton-01.jpg'),b=rectOf('~/Képek/erdei túra.jpg'),r=F.getBoundingClientRect(),el=document.createElement('div');el.className='band demo';
   Object.assign(el.style,{left:a.left-r.left+F.scrollLeft+30+'px',top:a.top-r.top+F.scrollTop+20+'px',width:b.right-a.left-46+'px',height:b.bottom-a.top-34+'px'});F.append(el)}],
 ['menuFile','Menü: fájl',()=>{at('~/Képek');pick('naplemente.jpg');const r=rectOf('~/Képek/naplemente.jpg');itemMenu({clientX:r.left+r.width*.6,clientY:r.top+r.height*.5},byP('~/Képek/naplemente.jpg'));
   const b=$$('#menu button').find(x=>x.textContent.startsWith('Megnyitás ezzel'));b&&b.onmouseenter()}],
 ['menuBg','Menü: háttér',()=>{at('~/Dokumentumok');const r=F.getBoundingClientRect();bgMenu({clientX:r.left+r.width*.45,clientY:r.top+250});const b=$$('#menu button').find(x=>x.textContent.startsWith('Nézet'));b&&b.onmouseenter()}],
 ['menuDrive','Menü: meghajtó',()=>{at('usb');const el=$('[data-drive=usb]'),r=el.getBoundingClientRect();placeMenu({clientX:r.left+r.width*.6,clientY:r.top+r.height*.5},el)}],
 ['copy','Másolás',()=>{at('~/Videók');S.clip=null;startJob(FS['~/Videók'].map(it=>[Object.assign({},it,{p:'~/Videók/'+it.n,at:'~/Videók'}),it.n]),'usb','copy',2.7*G);S.jobs[0].p=.38;
   (startJob([[Object.assign({},FS['~/Letöltések'][0],{p:'~/Letöltések/aevum-0.3-x86_64.iso',at:'~/Letöltések'}),'aevum-0.3-x86_64.iso']],'data/Mentések','copy',2.4*G),S.jobs[1].p=.71,S.jobs[1].paused=true,renderJobs())}],
 ['conflict','Névütközés',()=>{at('~/Képek');S.clip={mode:'copy',from:'usb/Fotók mentés',items:FS['usb/Fotók mentés'].map(it=>Object.assign({},it,{p:'usb/Fotók mentés/'+it.n,at:'usb/Fotók mentés'}))};paste()}],
 ['trashed','Kukába',()=>{at('~/Letöltések','list');pick('nyomtató-illesztő.zip','lencseleves recept.pdf');toTrash(selItems())}],
 ['delete','Végleges törlés',()=>{at('~/Letöltések','list');pick('aevum-0.3-x86_64.iso','oktatóvideó.mp4');confirmDelete(selItems(),false)}],
 ['trash','Kuka',()=>{at('trash','list');const it=ITEMS.find(x=>x.n==='telepítő.zip');S.sel=new Set([it.p]);S.cur=it.p;refresh()}],
 ['empty','Üres mappa',()=>at('~/Asztal')],
 ['rename','Átnevezés',()=>{at('~/Dokumentumok');pick('levél a szomszédnak.odt');S.rename=S.cur;renderFiles()}],
 ['search','Keresés',()=>{at('~','list');S.q='balaton';refresh();crumbs()}],
 ['tabs','Fülek',()=>{at('~/Dokumentumok');newTab('~/Képek/Nyaralás 2026');newTab('~/Letöltések');S.tab=1;S.path='';go('~/Képek/Nyaralás 2026',false)}],
 ['preview','Részletek panel',()=>{at('~/Képek');S.info=true;pick('naplemente.jpg')}],
 ['ql','Gyorsnézet',()=>{at('~/Képek/Nyaralás 2026');pick('este a parton.jpg');quickLook(byP('~/Képek/Nyaralás 2026/este a parton.jpg'))}],
 ['keys','Gyorsbillentyűk',()=>{at('~/Dokumentumok');keySheet()}]];

const NOTES={
overview:`<h2>Fájlok – áttekintés</h2><p>Az <b>AppWindow</b> felépítése: oldalsáv teljes magasságban, mellette a fejléc és a tartalom. A fejlécben a cím helyén az <b>útvonal</b> áll (Saját mappa › Képek), mellette a <b>keresés</b>, a nézetváltó, a részletek panel és a ⋯ menü.</p>
<p>Kijelölésnél alul <b>műveletsáv</b> jelenik meg (Másolás, Kivágás, Átnevezés, Kukába): az átlagos felhasználó jobb kattintás nélkül is megtalálja, amit keres. A bal alsó sarokban az állapotsor: elemek, kijelölés mérete, szabad hely.</p>
<h2 style="margin-top:14px">Javaslatok</h2><ul>
<li><b>Fülek:</b> alapból nincsenek; Ctrl+T, a középső gomb vagy a menü nyit újat. A fülsor csak két lapnál jelenik meg, így az egyszerű használatot nem zavarja.</li>
<li><b>Előnézet:</b> a Szóköz nagy előnézetet nyit (képek, videók, PDF), a nyilakkal lapozható. Mellette kapcsolható <b>részletek panel</b> (Alt+P), ami a külön „Tulajdonságok” ablakot is kiváltja.</li>
<li><b>Gyorsbillentyűk:</b> a Windowséi (Ctrl+C/X/V/Z, F2, Delete, Alt+←/↑, Ctrl+L), mellettük Ctrl+1/2 a nézethez, Ctrl+H a rejtett fájlokhoz, Ctrl+? a listához.</li>
<li><b>A rendszermeghajtóra</b> kattintva a Gépház Tárhely oldala nyílik, a gyökérmappák nem látszanak (útvonal beírásával elérhetők).</li>
<li><b>Ikonok:</b> a mappák és fájltípusok a Colloid témából jönnek, a képeknek és videóknak bélyegkép. A terv rajzai csak helykitöltők.</li></ul>
<p>Próbáld ki: kattintás, Ctrl/Shift+kattintás, keret húzása, jobb kattintás, húzás mappára vagy az oldalsávra, Delete, F2, Szóköz, Ctrl+?.</p>`,
grid:`<h2>Rács nézet</h2><p>A Saját mappa. A szabványos mappák ikonján jel van (Letöltések, Képek…), a rejtett fájlok alapból nem látszanak (Ctrl+H).</p><p>Az ikonok mérete Ctrl+plusz/mínusz billentyűvel változik. A nevek legfeljebb két sorban férnek el, a teljes név a buborékban.</p><p>A fájlnév első betűinek beírására a kijelölés odaugrik.</p>`,
list:`<h2>Részletes lista</h2><p>Oszlopok: Név, Módosítva, Típus, Méret. A fejlécre kattintva rendez, újabb kattintással megfordítja. A mappák mindig elöl vannak, a méretük helyén az elemszám.</p><p>A dátum emberi alakban: „ma 9:12”, „tegnap 18:02”, „dec. 2.”.</p><p><b>Javaslat:</b> a nézetet mappánként megjegyzi (a Képekben rács, a Letöltésekben lista).</p>`,
select:`<h2>Kijelölés</h2><p>Kattintás, Ctrl+kattintás (hozzáad vagy elvesz), Shift+kattintás (tartomány), húzás üres helyről (keret). A kijelölt elem áttetsző kiemelőszínű hátteret kap, az aktuális (billentyűzettel mozgatott) vékony keretet.</p><p>A lenti <b>műveletsáv</b> megmutatja a kijelölés számát és a gyakori műveleteket; a bal alsó sarokban a kijelölés összmérete. Esc megszünteti.</p><p>A listában az egymás alatti kijelölt sorok egy összefüggő sávvá olvadnak.</p>`,
menuFile:`<h2>Jobb kattintás fájlon</h2><p>Sorrend: megnyitás (félkövér, mert dupla kattintás is ezt teszi), „Megnyitás ezzel” almenü az ajánlott appokkal és a saját „Mivel nyissam meg?” ablakkal; aztán vágólap, átnevezés, tömörítés, részletek, végül pirossal a Kukába.</p><p>Minden ponton ott a gyorsbillentyű, így a menü tanít is. Mappánál: megnyitás új lapon, rögzítés az oldalsávon, megnyitás a Terminálban.</p>`,
menuBg:`<h2>Jobb kattintás üres helyen</h2><p>Új mappa, új fájl (üres szövegfájl, dokumentum, táblázat), beillesztés (a vágólapon lévő elemek számával), nézet, rendezés, mindent kijelöl, megnyitás a Terminálban, a mappa részletei.</p><p>A Kukában itt csak az ürítés és a rendezés van.</p>`,
menuDrive:`<h2>Meghajtók</h2><p>Az oldalsáv alján a meghajtók a foglaltságuk sávjával és a szabad hellyel. 85% fölött a sáv borostyánszínű. A cserélhető meghajtón kiadás gomb (biztonságos eltávolítás), a jobb kattintásos menüben is.</p><p>A rendszermeghajtó („Ez a gép”) a Gépház Tárhely oldalát nyitja: az átlagember ott látja, mi foglalja a helyet.</p><p><b>Javaslat:</b> a gép bedugott, de nem csatolt meghajtója is itt legyen, kattintásra csatolódik; titkosítottnál a saját jelszókérőnk.</p>`,
copy:`<h2>Másolás folyamatjelzője</h2><p>Nem külön ablak: kártya az ablak jobb alsó sarkában, a futó műveletek egymás fölött. Látszik a cél, a kör és a sáv, a másolt és a teljes méret, a sebesség, a hátralévő idő és az épp másolt fájl. Szünet és megszakítás gomb; a végén zöld pipa és „Megnyitás”.</p><p>Kis (30 MB alatti) művelet nem kap kártyát, csak rövid üzenetet.</p><p><b>Javaslat:</b> ha az ablakot bezárják, a művelet fut tovább, és a shell értesítésként mutatja (ehhez a shell a <code>JobViewServer</code> is lehetne, így a többi program folyamatjelzője is a miénk – lásd TODO 8.).</p>`,
conflict:`<h2>Névütközés</h2><p>A két változat egymás mellett: bélyegkép, méret, dátum, az újabb zöld címkét kap. Három nagy, magyarázott gomb: <b>Csere</b>, <b>Mindkettő megtartása</b> (az új név is látszik), <b>Kihagyás</b>. Több ütközésnél kapcsoló: „A többi N ütközésnél is ezt”.</p><p>Ugyanabba a mappába másolva nincs kérdés: „név (másolat).jpg” keletkezik.</p>`,
trashed:`<h2>Kukába helyezés</h2><p>A Delete nem kérdez: az elem a Kukába kerül, és alul megjelenik a <b>Visszavonás</b> (Ctrl+Z). Így nincs fölösleges párbeszédablak, a tévedés mégis egy kattintással javítható.</p>`,
delete:`<h2>Végleges törlés</h2><p>Csak Shift+Delete-re, a Kukából törléskor és ürítéskor jön elő. A gépház megerősítő ablakának (<code>ConfirmOverlay</code>) mintájára: cím kérdésként, egy mondat a következményről, több elemnél a lista méretekkel. Az alapértelmezett gomb a „Mégse”, a piros gomb pontosan megnevezi a műveletet.</p>`,
trash:`<h2>Kuka</h2><p>Részletes listában nyílik: Név, Eredeti hely, Törölve, Méret. Felül sáv a magyarázattal és a <b>Kuka ürítése</b> gombbal. A műveletsávon Visszaállítás és Végleges törlés; dupla kattintás visszaállít. Visszaállításkor az eredeti mappába kerül, névütközésnél új nevet kap.</p><p>Az oldalsávon a Kuka mellett az elemszám. A dokk Kukája ide nyit.</p><p><b>Javaslat:</b> a Gépházban kapcsoló: „30 napnál régebbi elemek automatikus törlése”.</p>`,
empty:`<h2>Üres mappa</h2><p>Középen halvány ikon és egy mondat arról, mit lehet itt tenni. Keresésnél és üres Kukánál ugyanez a minta, saját szöveggel.</p>`,
rename:`<h2>Átnevezés</h2><p>F2 vagy a menü: helyben, a név mezővé válik, a kiterjesztés nincs kijelölve (nehezebb véletlenül elrontani). Enter rögzít, Esc elveti. Ha már van ilyen név, vagy „/” van benne, rövid üzenet jön, ablak nélkül.</p><p>Az új mappa (Ctrl+Shift+N) is így születik: „Új mappa”, rögtön átnevezhetően.</p>`,
search:`<h2>Keresés</h2><p>A fejléc keresője (Ctrl+F) az aktuális mappában és az almappáiban keres gépelés közben, ékezet nélkül is („balaton” = „Balaton”). A találati listában „Hely” oszlop van, a menüben „Mutasd a mappájában”. Esc kilép.</p><p><b>Javaslat:</b> később a fájlok tartalmában is kereshetne (indexelő), de csak ha a gépet nem lassítja.</p>`,
tabs:`<h2>Fülek</h2><p>Csak akkor látszanak, ha legalább két lap van nyitva; az utolsó előtti bezárásakor eltűnnek. Új lap: Ctrl+T, + gomb, középső gomb mappán, vagy a menü. Bezárás: Ctrl+W, a lap × gombja vagy középső gomb. Lapra húzott fájl abba a mappába kerül.</p><p>A lapoknak külön előzményük van (vissza/előre).</p>`,
preview:`<h2>Részletek panel</h2><p>A fejléc panelgombja vagy Alt+P nyitja, a „Részletek” menüpont és az Alt+Enter is. Nagy előnézet, típus, méret, képméret, dátum, hely, melyik app nyitja meg. Ez váltja ki a külön „Tulajdonságok” ablakot.</p><p>Több elemnél összesítés, semmi kijelöléskor a mappa adatai.</p><p><b>Javaslat:</b> az engedélyek (ki olvashatja) csak egy „Speciális” lenyíló alatt.</p>`,
ql:`<h2>Gyorsnézet</h2><p>Szóköz: nagy előnézet az ablak fölött, a nyilakkal lapozható a mappa fájljai között, Szóköz vagy Esc bezárja. Képhez, videóhoz, PDF-hez, szöveghez. A gomb a megnyitó app nevét mondja.</p>`,
keys:`<h2>Gyorsbillentyűk</h2><p>Ctrl+?, F1 vagy a ⋯ menü nyitja. A Windowsról ismerős kiosztás, hogy átszokáskor ne kelljen újat tanulni; a menük minden pontjánál is ott a billentyű.</p><p>A Backspace is vissza lép (Windows-szokás), a Ctrl+Enter mappát új lapon nyit.</p>`};

function review(){
  $('#review').innerHTML=`<span class="seg" id="themeSeg"><button data-theme-set="light">Világos</button><button data-theme-set="dark">Sötét</button></span><span class="seg" id="styleSeg"><button data-style-set="glass">Üveg</button><button data-style-set="mixed">Vegyes</button><button data-style-set="solid">Tömör</button></span><hr>`+SCEN.map(([id,t])=>`<button data-scen="${id}">${t}</button>`).join('');
  $('#review').onclick=e=>{const b=e.target.closest('button');if(!b)return;if(b.dataset.themeSet){root.dataset.theme=b.dataset.themeSet;syncReview()}else if(b.dataset.styleSet){root.dataset.style=b.dataset.styleSet;syncReview()}else if(b.dataset.scen)scen(b.dataset.scen)}}
function syncReview(){$$('[data-theme-set]').forEach(b=>b.classList.toggle('sel',b.dataset.themeSet===root.dataset.theme));$$('[data-style-set]').forEach(b=>b.classList.toggle('sel',b.dataset.styleSet===root.dataset.style));$$('[data-scen]').forEach(b=>b.classList.toggle('sel',b.dataset.scen===S.scen))}
function scen(id){reset();S.scen=id;const s=SCEN.find(x=>x[0]===id);s[2]();$('#notes').innerHTML=NOTES[id]||'';syncReview();try{history.replaceState(null,'','#'+id)}catch(e){}}

/* icons in the static markup */
$$('[data-i]').forEach(el=>el.innerHTML=svg(el.dataset.i));
$('#back').innerHTML=svg('left');$('#fwd').innerHTML=svg('right');
if(location.search.includes('still'))document.head.insertAdjacentHTML('beforeend','<style>*,*::before,*::after{animation:none!important;transition:none!important}</style>');
const want=new URLSearchParams(location.search).get('theme');
root.dataset.style=new URLSearchParams(location.search).get('style')||'mixed';
root.dataset.theme=want||(matchMedia('(prefers-color-scheme: dark)').matches?'dark':'light');
review();scen(SCEN.some(s=>s[0]===location.hash.slice(1))?location.hash.slice(1):'overview');
