// Layout mockup state and rendering.
const P = {
  up:'<path d="m6 15 6-6 6 6"/>', down:'<path d="m6 9 6 6 6-6"/>',
  trash:'<path d="M4 7h16M10 4h4M6 7l1 13h10l1-13M10 11v6M14 11v6"/>',
  wifi:'<path d="M2.5 9a15 15 0 0 1 19 0M5.5 12.5a10 10 0 0 1 13 0M9 16a5 5 0 0 1 6 0"/><circle cx="12" cy="19" r=".8"/>',
  volume:'<path d="M4 9.5v5h4l5 4v-13l-5 4zM16 9a4 4 0 0 1 0 6"/>',
  search:'<circle cx="11" cy="11" r="6.5"/><path d="m16 16 4.5 4.5"/>',
  play:'<path d="M8 5.5v13l10.5-6.5z"/>', pause:'<path d="M7.5 5.5h3v13h-3zM13.5 5.5h3v13h-3z"/>',
  prev:'<path d="M18 6v12l-9-6zM6 6h1.5v12H6z"/>', next:'<path d="M6 6v12l9-6zM16.5 6H18v12h-1.5z"/>'
};
const icon = (n, f) => `<svg class="i${f ? ' fill' : ''}" viewBox="0 0 24 24">${P[n]}</svg>`;
const APPS = [
  ['Fájlok','F','#59b8ff','#1565d8',1], ['Böngésző','B','#ffb14e','#e4572e',1], ['Terminál','>_','#4b5578','#171c33',1],
  ['Gépház','G','#aab4c8','#5b6782',0], ['Zene','♪','#ff7ab2','#b13ad0',1], ['Képek','K','#63e0b4','#0f9d8a',0], ['Áruház','Á','#7c8bff','#3c3fd0',0]
];
const appIc = a => `<i class="app-ic" style="--a:${a[2]};--b:${a[3]};font-style:normal">${a[1]}</i>`;

const BASE = {
  dock:true, dockPos:'bottom', dockSize:50, zoom:true, dockHide:'smart', dots:true,
  task:false, taskPos:'bottom', taskStyle:'icons', taskAlign:'center', taskLook:'full', taskSize:52,
  top:true, appName:true, tray:true, clockOn:true, seconds:false, trash:true,
  startPos:'start', dnd:false, mCover:true, mTitle:true, mArtist:true, mPrev:true, card:'compact', cardTint:true, cardSeek:true,
  media:true, mediaPlace:'auto', mediaSize:'m', mediaDir:'h',
  maxed:false, win:true, playing:true
};
const PRESETS = {
  aevum:{name:'Aevum', desc:'Felső sáv és dokk (a mostani)', set:{}},
  windows:{name:'Tálca', desc:'Windows-szerű, felső sáv nélkül', set:{dock:false, task:true, top:false, taskStyle:'labels', taskAlign:'start'}},
  center:{name:'Lebegő tálca', desc:'Középre igazított ikonok', set:{dock:false, task:true, top:false, taskLook:'float'}},
  both:{name:'Sáv és tálca', desc:'Felül sáv, alul tálca', set:{dock:false, task:true}}
};
let s = {...BASE}, preset = 'aevum', pop = null, more = false;
try { const v = JSON.parse(localStorage.getItem('aevum-layout-2')); if (v) { s = {...BASE, ...v.s}; preset = v.preset; document.documentElement.dataset.theme = v.theme || 'light'; } } catch (e) {}
const save = () => { try { localStorage.setItem('aevum-layout-2', JSON.stringify({s, preset, theme:document.documentElement.dataset.theme})); } catch (e) {} };
const $ = q => document.querySelector(q);
const time = () => new Date().toLocaleTimeString('hu-HU', {hour:'2-digit', minute:'2-digit', ...(s.seconds && {second:'2-digit'})});

// Where the top bar's items live when it is off: taskbar, else a small corner capsule.
const mediaPlace = () => {
  if (!s.media) return 'off';
  let p = s.mediaPlace;
  if (p === 'auto') p = s.top ? 'top' : s.task ? 'task' : s.dock ? 'dock' : 'desk';
  if ((p === 'top' && !s.top) || (p === 'task' && !s.task) || (p === 'dock' && !s.dock)) p = 'desk';
  return p;
};
const playBtns = () => ['prev', s.playing ? 'pause' : 'play', 'next'].map(n =>
  `<button ${n === 'play' || n === 'pause' ? 'data-play' : ''} aria-label="${n}">${icon(n, 1)}</button>`).join('');
function mediaMini(vertical, rich) {
  const size = s.mediaSize;
  const btn = (n, a) => `<button data-play aria-label="${a}">${icon(n, 1)}</button>`;
  const btns = (size === 's' ? '' : (s.mPrev ? btn('prev', 'Előző') : '') + btn(s.playing ? 'pause' : 'play', 'Lejátszás') + btn('next', 'Következő'));
  const cover = s.mCover || size === 's' ? '<i class="art"></i>' : '';
  const two = rich || size === 'l';
  const text = !vertical && size !== 's' && (s.mTitle || s.mArtist)
    ? `<span class="t${two ? ' two' : ''}">${s.mTitle ? '<b>Éjszakai vonat</b>' : ''}${s.mArtist ? `<small>${two ? '' : ' – '}Minta Zenekar</small>` : ''}</span>` : '';
  return `<div class="med${vertical ? ' v' : ''}${rich && !vertical ? ' rich' : ''}" data-pop="media">${cover}${text}${btns}</div>`;
}
const sysBtn = () => `<button class="k" data-pop="start" aria-label="Indítópult"><img src="logo/aevum-mark.svg" alt=""></button>`;
function status(vertical) {
  let h = '';
  if (s.dnd) h += `<button class="k dnd" data-set="dnd" data-val="false" title="Ne zavarj">⊖${vertical ? '' : ' Ne zavarj'}</button>`;
  if (s.tray) h += `<button class="k" title="Tálcaikon"><i style="width:14px;height:14px;border-radius:50%;background:var(--sub)"></i></button>`;
  h += `<button class="k" data-pop="search" aria-label="Keresés">${icon('search')}</button>`;
  h += `<button class="k status" data-pop="cc" aria-label="Vezérlőközpont">${icon('wifi')}${icon('volume')}${vertical ? '' : '<span>100%</span>'}</button>`;
  if (s.clockOn) h += `<button class="k" data-pop="cal">${vertical ? `<span class="clk">${time().replace(/:/g, '<br>')}</span>` : time()}</button>`;
  return h;
}

function topBar() {
  if (!s.top) return '';
  const strip = s.maxed && s.win ? ' strip' : '';
  const a = area(), inset = strip ? 0 : 10;
  return `<div class="bar-x tp${strip}${strip ? ' glass' : ''}" style="left:${a.l + inset}px;right:${a.r + inset}px">
    <div class="cap-x glass">${sysBtn()}${s.appName ? '<b style="padding:0 12px 0 4px">Fájlok</b>' : ''}</div>
    ${mediaPlace() === 'top' ? `<div class="cap-x glass mid">${mediaMini(false)}</div>` : ''}
    <div class="cap-x glass">${status(false)}</div></div>`;
}
function taskBar() {
  if (!s.task) return '';
  const v = s.taskPos === 'left' || s.taskPos === 'right';
  const labels = s.taskStyle === 'labels' && !v;
  const apps = APPS.map((a, i) => {
    if (!a[4] && i > 3) return '';
    const cls = `tk${a[4] ? ' run' : ''}${i === 0 && s.win ? ' act' : ''}${labels && a[4] ? ' labels' : ''}`;
    return `<button class="${cls}" title="${a[0]}" ${i === 0 ? 'data-win' : ''}>${appIc(a)}${labels && a[4] ? `<span class="n">${a[0]}</span>` : ''}</button>`;
  }).join('');
  return `<nav class="bar-x tb glass ${s.taskPos} ${s.taskLook} ${s.taskAlign}" style="--th:${v ? Math.max(48, s.taskSize) : s.taskSize}px">
    <div class="zone">${sysBtn()}</div>
    <div class="zone apps-x">${apps}</div>
    <div class="zone">${mediaPlace() === 'task' ? mediaMini(v) : ''}${s.top ? '' : status(v)}</div></nav>`;
}
function dock() {
  if (!s.dock) return '';
  const pos = s.dockPos;
  const hidden = s.dockHide === 'always' || (s.dockHide === 'smart' && s.maxed && s.win);
  const needStatus = !s.top && !s.task;
  const apps = APPS.map((a, i) => `<button class="ic${a[4] && s.dots ? ' run' : ''}" title="${a[0]}" ${i === 0 ? 'data-win' : ''}>${appIc(a)}</button>`).join('');
  const media = mediaPlace() === 'dock' ? `<i class="sep"></i><div style="align-self:center">${mediaMini(pos !== 'bottom', true)}</div>` : '';
  const launch = `<button class="ic" data-pop="start" title="Indítópult"><i class="app-ic" style="--a:#fff;--b:#dfe8ff"><img src="logo/aevum-mark.svg" style="width:62%" alt=""></i></button>`;
  const trash = s.trash ? '<i class="sep"></i><button class="ic" title="Kuka"><i class="app-ic" style="--a:#fff;--b:#dfe8ff;color:#5b6782">' + icon('trash') + '</i></button>' : '';
  const first = s.startPos === 'start' ? launch + '<i class="sep"></i>' : '';
  const last = s.startPos === 'end' ? '<i class="sep"></i>' + launch : '';
  return `<nav class="bar-x dk glass ${pos}${hidden ? ' hide' : ''}" id="dk" style="--sz:${s.dockSize}px">${first}${apps}${media}${trash}${last}</nav>
    ${hidden ? `<div class="edge" id="edge" style="${pos === 'bottom' ? 'left:0;right:0;bottom:0;height:8px' : pos + ':0;top:0;bottom:0;width:8px'}"></div>` : ''}
    ${needStatus ? `<div class="bar-x cap-x glass" style="position:fixed;right:10px;${pos === 'bottom' ? 'bottom:14px' : 'top:10px'}">${status(false)}</div>` : ''}`;
}
// Screen area left free for windows.
function area() {
  const a = {l:0, r:0, t:0, b:0};
  if (s.top) a.t = s.maxed ? 30 : 46;
  if (s.task) a[{left:'l', right:'r', top:'t', bottom:'b'}[s.taskPos]] += s.taskSize + (s.taskLook === 'float' ? 12 : 0);
  if (s.dock && s.dockHide === 'never') a[{left:'l', right:'r', bottom:'b'}[s.dockPos]] += s.dockSize + 30;
  return a;
}
function windowHtml() {
  if (!s.win) return '';
  const a = area();
  const box = s.maxed ? `left:${a.l}px;top:${a.t}px;right:${a.r}px;bottom:${a.b}px`
    : `left:max(90px,calc(50% - 480px));top:${a.t + 50}px;width:min(540px,52vw);height:min(340px,50vh)`;
  return `<section class="wn glass${s.maxed ? ' max' : ''}" style="${box}"><header><b>Fájlok</b>
    <button style="--c:#f5bf4f" data-win aria-label="Kis méret"></button><button style="--c:#62c554" data-set="maxed" data-val="${!s.maxed}" aria-label="Teljes méret"></button><button style="--c:#ff5f57" data-win aria-label="Bezárás"></button></header>
    <p>Próbaablak. A zöld gombbal teljes méretre válthatsz:<br>a felső sáv csíkká válik, a dokk elrejtőzik.</p></section>`;
}
function floatMedia() {
  if (!s.media || mediaPlace() !== 'desk') return '';
  return `<div class="float-med glass ${s.mediaSize} ${s.mediaDir}" id="fm"><i class="art"></i><div><b>Éjszakai vonat</b><small>Minta Zenekar</small></div>
    ${s.mediaSize === 's' ? '' : '<i class="prog"></i>'}<div class="row-x" style="grid-column:1/-1">${playBtns()}</div></div>`;
}

function popHtml() {
  if (!pop) return '';
  if (pop.id === 'media' && s.card === 'none') return '';
  if (pop.id === 'start') return `<b>Indítópult</b><div class="grid-x">${APPS.map(a => `<div>${appIc(a)}${a[0]}</div>`).join('')}</div>`;
  if (pop.id === 'search') return `<label class="field">${icon('search')}<input placeholder="Keresés vagy parancs"></label>`;
  if (pop.id === 'cc') return ['Wi-Fi', 'Bluetooth', 'Éjszakai fény', 'Ne zavarj'].map((n, i) => `<span class="tile${i < 2 ? ' on' : ''}">${n}</span>`).join('');
  if (pop.id === 'cal') return `<b>2026. december</b><div class="days">${'H K Sze Cs P Szo V'.split(' ').map(d => `<span class="h">${d}</span>`).join('')}<span></span>${Array.from({length:31}, (_, i) => `<span class="${i + 1 === new Date().getDate() ? 'now' : ''}">${i + 1}</span>`).join('')}</div>`;
  return cardHtml();
}
function cardHtml() {
  const seek = s.cardSeek ? '<div class="seek"><small>0:32</small><i class="prog"></i><small>3:39</small></div>' : '';
  const info = '<div class="info"><b>Éjszakai vonat</b><small>Minta Zenekar</small></div>';
  return `<div class="mc ${s.card}${s.cardTint ? ' tint' : ''}"><i class="art"></i>${info}${seek}<div class="ctl">${playBtns()}</div></div>`;
}

// Settings panel: [key, label, options | 'sw' | [min,max], disabled]
const seg = (k, l, o, off) => `<div class="opt${off ? ' dim' : ''}"><span>${l}</span><span class="seg">${o.map(([v, t]) => `<button data-set="${k}" data-val="${v}" class="${String(s[k]) === v ? 'sel' : ''}">${t}</button>`).join('')}</span></div>`;
const sw = (k, l, off) => `<div class="opt${off ? ' dim' : ''}"><span>${l}</span><button class="sw" role="switch" aria-checked="${s[k]}" aria-label="${l}" data-set="${k}" data-val="${!s[k]}"></button></div>`;
const rng = (k, l, a, b) => `<div class="opt"><span>${l}</span><input type="range" min="${a}" max="${b}" value="${s[k]}" data-range="${k}" style="--p:${(s[k] - a) / (b - a) * 100}%"></div>`;
function panel() {
  const v = s.taskPos === 'left' || s.taskPos === 'right';
  const bar = s.dock ? 'dock' : s.task ? 'task' : 'none';
  // The chosen bar's main settings only.
  const main = s.dock ? '<h3>Dokk</h3><div class="sec">' + seg('dockPos', 'Hely', [['left','Balra'],['bottom','Alul'],['right','Jobbra']]) + rng('dockSize', 'Ikonméret', 36, 72) + seg('dockHide', 'Elrejtés', [['never','Soha'],['smart','Ha ablak van ott'],['always','Mindig']]) + '</div>'
    : s.task ? '<h3>Tálca</h3><div class="sec">' + seg('taskPos', 'Hely', [['bottom','Alul'],['top','Felül'],['left','Balra'],['right','Jobbra']]) + (v ? '' : `<div class="opt"><span>Nevek az ikonok mellett</span><button class="sw" role="switch" aria-checked="${s.taskStyle === 'labels'}" aria-label="Nevek az ikonok mellett" data-set="taskStyle" data-val="${s.taskStyle === 'labels' ? 'icons' : 'labels'}"></button></div>`) + seg('taskLook', 'Forma', [['full','Teljes széles'],['float','Lebegő']]) + '</div>' + (v ? '<p class="hint">Nevek csak felső vagy alsó tálcán férnek el.</p>' : '')
    : '<p class="hint">Az appokat az indítópultból (Meta billentyű) nyithatod meg, ablakot Alt+Tabbal válthatsz.</p>';
  const rare = (s.dock ? seg('startPos', 'Indítópult gombja', [['start','Elöl'],['end','Végén'],['none','Nincs']]) + sw('zoom', 'Nagyítás az egér alatt') + sw('dots', 'Futó appok jelölése') + sw('trash', 'Kuka a dokkon') : '')
    + (s.task ? seg('taskAlign', 'Ikonok', [['start','Elöl'],['center','Középen']]) + rng('taskSize', 'Vastagság', 40, 68) : '')
    + (s.top ? sw('appName', 'Aktív app neve') : '') + sw('tray', 'Tálcaikonok') + sw('clockOn', 'Óra');
  const inside = s.dock ? 'Nagyítás, Kuka, óra és egyebek' : s.task ? 'Ikonok helye, vastagság, óra és egyebek' : s.top ? 'Aktív app neve, tálcaikonok és óra' : 'Tálcaikonok és óra';
  return `<h3>Kész elrendezések</h3><div class="presets">${Object.entries(PRESETS).map(([k, p]) => `<button data-preset="${k}" class="${preset === k ? 'sel' : ''}">${p.name}<small>${p.desc}</small></button>`).join('')}</div>
  <h3>Appsáv</h3><div class="sec"><div class="opt"><span>Típus</span><span class="seg">${[['dock','Dokk'],['task','Tálca'],['none','Egyik sem']].map(([v, t]) => `<button data-bar="${v}" class="${bar === v ? 'sel' : ''}">${t}</button>`).join('')}</span></div></div>
  ${main}
  <h3>Felső sáv</h3><div class="sec">${sw('top', 'Felső sáv mutatása')}${s.clockOn ? sw('seconds', 'Másodpercek az órán') : ''}</div>
  ${!s.top ? `<p class="hint">${s.task ? 'Az óra, a tálcaikonok, a kereső és a vezérlőközpont a tálcára került.' : 'Az óra, a tálcaikonok, a kereső és a vezérlőközpont egy kis kapszulába került a sarokban.'}</p>` : ''}
  <div class="sec more"><button class="fold" data-more aria-expanded="${more}"><span><b>További beállítások</b><small>${inside}</small></span>${icon(more ? 'up' : 'down')}</button>${more ? rare : ''}</div>
  ${s.dock || s.task ? `<h3>Rögzített alkalmazások</h3><div class="sec">${APPS.filter(a => a[4]).map(a => `<div class="opt"><span>${a[0]}</span><span>↑ ↓ ×</span></div>`).join('')}</div>` : ''}
  <p class="hint">Az ablakgombok oldala a Gépház Megjelenés oldalán van.</p>
  <h3>Zenevezérlő (a Gépházban: Zenelejátszó oldal)</h3><div class="sec">${sw('media', 'Zenevezérlő mutatása')}${s.media ? seg('mediaPlace', 'Hely', [['auto','Automatikus'],['top','Felső sáv'],['task','Tálca'],['dock','Dokk'],['desk','Asztalon']]) + seg('mediaSize', 'Méret', [['s','Csak borító'],['m','Közepes'],['l','Széles']]) + sw('mCover', 'Borító', s.mediaSize === 's') + sw('mTitle', 'Cím', s.mediaSize === 's') + sw('mArtist', 'Előadó', s.mediaSize === 's') + sw('mPrev', 'Előző gomb', s.mediaSize === 's') + seg('mediaDir', 'Tájolás', [['h','Fekvő'],['v','Álló']], mediaPlace() !== 'desk') : ''}</div>
  ${s.media ? '<h3>Lenyíló lejátszó (kattints a zenevezérlőre)</h3><div class="sec">' + seg('card', 'Forma', [['compact','Kompakt'],['tall','Álló'],['big','Nagy'],['none','Nincs']]) + sw('cardSeek', 'Tekerősáv') + sw('cardTint', 'Színe a borítóból') + '</div>' : ''}
  <p class="hint">„Asztalon”: a lejátszó nem a sávban ül, hanem külön kis ablakként az asztalon, egérrel bárhova húzható.</p>
  <h3>Próba</h3><div class="sec">${sw('dnd', 'Ne zavarj')}${sw('win', 'Nyitott ablak')}${sw('maxed', 'Teljes méretű ablak', !s.win)}</div>`;
}

let fmPos = null;
function render() {
  $('#desk').innerHTML = windowHtml() + topBar() + taskBar() + dock() + floatMedia();
  const body = $('#cfgBody'), y = body.scrollTop;
  body.innerHTML = panel(); body.scrollTop = y;
  $('#theme').textContent = document.documentElement.dataset.theme === 'dark' ? 'Világos' : 'Sötét';
  $('#fold').textContent = 'Elrejtés';
  // Keep the panel clear of a bar on the right edge (unless it was dragged).
  const cfg = $('#cfg');
  if (!cfg.style.left) cfg.style.right = 14 + area().r + (s.dock && s.dockPos === 'right' ? s.dockSize + 24 : 0) + 'px';
  const fm = $('#fm');
  if (fm) { if (fmPos) Object.assign(fm.style, {left:fmPos.x + 'px', top:fmPos.y + 'px', bottom:'auto'}); else fm.style.left = area().l + (s.dock && s.dockPos === 'left' ? s.dockSize + 40 : 20) + 'px'; drag(fm, fm, (x, y) => fmPos = {x, y}); }
  if (pop && pop.id === 'media' && s.card === 'none') pop = null;
  $('#pops').innerHTML = pop ? `<div class="pp glass ${pop.id === 'media' ? 'm-' + s.card : ''}" id="pp">${popHtml()}</div>` : '';
  if (pop) place();
  const edge = $('#edge'), dk = $('#dk');
  if (edge) { edge.onmouseenter = () => dk.classList.remove('hide'); dk.onmouseleave = () => dk.classList.add('hide'); }
  if (dk && s.zoom) magnify(dk);
  save();
}
// Popup next to the button that opened it, kept inside the screen.
function place() {
  const p = $('#pp'), r = pop.rect, w = p.offsetWidth, h = p.offsetHeight;
  const below = r.bottom + h + 16 < innerHeight;
  let x = r.left + r.width / 2 - w / 2, y = below ? r.bottom + 10 : r.top - h - 10;
  if (r.left < 90 && r.top > 60 && r.bottom < innerHeight - 90) { x = r.right + 10; y = r.top; }
  if (r.right > innerWidth - 90 && r.top > 60 && r.bottom < innerHeight - 90) { x = r.left - w - 10; y = r.top; }
  p.dataset.kind = pop.id;
  p.style.left = Math.max(8, Math.min(x, innerWidth - w - 8)) + 'px';
  p.style.top = Math.max(8, Math.min(y, innerHeight - h - 8)) + 'px';
}
function magnify(dk) {
  const items = [...dk.querySelectorAll('.ic')], v = !dk.classList.contains('bottom');
  dk.onmousemove = e => items.forEach(b => {
    const r = b.getBoundingClientRect(), d = Math.abs(v ? e.clientY - (r.top + r.height / 2) : e.clientX - (r.left + r.width / 2));
    const z = s.dockSize * (1 + .4 * Math.max(0, 1 - d / 130));
    b.style.width = b.style.height = z + 'px';
  });
  const leave = dk.onmouseleave;
  dk.onmouseleave = () => { items.forEach(b => b.style.width = b.style.height = ''); if (leave) leave(); };
}
function drag(handle, el, done) {
  handle.onpointerdown = e => {
    if (e.target.closest('button')) return;
    const r = el.getBoundingClientRect(), dx = e.clientX - r.left, dy = e.clientY - r.top;
    handle.setPointerCapture(e.pointerId);
    handle.onpointermove = m => { const x = m.clientX - dx, y = m.clientY - dy; Object.assign(el.style, {left:x + 'px', top:y + 'px', right:'auto', bottom:'auto'}); done && done(x, y); };
    handle.onpointerup = () => handle.onpointermove = null;
  };
}
document.addEventListener('click', e => {
  const t = q => e.target.closest(q);
  let el;
  if (t('[data-more]')) more = !more;
  else if (t('[data-play]')) s.playing = !s.playing;
  else if ((el = t('[data-bar]'))) { s.dock = el.dataset.bar === 'dock'; s.task = el.dataset.bar === 'task'; preset = null; fmPos = null; pop = null; }
  else if ((el = t('[data-preset]'))) { preset = el.dataset.preset; s = {...BASE, win:s.win, maxed:s.maxed, ...PRESETS[preset].set}; fmPos = null; pop = null; }
  else if ((el = t('[data-set]'))) { const v = el.dataset.val; s[el.dataset.set] = v === 'true' ? true : v === 'false' ? false : v; if (!['maxed','win','dnd'].includes(el.dataset.set)) preset = null; fmPos = null; if (!/^card/.test(el.dataset.set)) pop = null; }
  else if (t('[data-win]')) { s.win = !s.win; }
  else if ((el = t('#desk [data-pop]')) && !(el.dataset.pop === 'media' && t('button'))) { const id = el.dataset.pop; pop = pop && pop.id === id ? null : {id, rect:el.getBoundingClientRect()}; }
  else if (t('#theme')) document.documentElement.dataset.theme = document.documentElement.dataset.theme === 'dark' ? 'light' : 'dark';
  else if (t('#fold')) $('#cfg').classList.add('off');
  else if (t('#show')) $('#cfg').classList.remove('off');
  else if (t('#pp') || t('#cfg')) return;
  else pop = null;
  render();
});
document.addEventListener('input', e => {
  const k = e.target.dataset.range; if (!k) return;
  s[k] = +e.target.value; preset = null;
  e.target.style.setProperty('--p', (s[k] - e.target.min) / (e.target.max - e.target.min) * 100 + '%');
  // Redraw only the desktop so the slider keeps the pointer.
  $('#desk').innerHTML = windowHtml() + topBar() + taskBar() + dock() + floatMedia(); save();
});
document.addEventListener('change', e => { if (e.target.dataset.range) render(); });
addEventListener('keydown', e => { if (e.key === 'Escape') { pop = null; render(); } });
drag($('#cfgHead'), $('#cfg'));
render();
