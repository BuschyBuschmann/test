// Manny v3: flach, als Vektor gezeichnet (im App-Code CustomPainter oder SVG).
// look: 'brille' | 'ohne'; pose: 'steht' | 'jubelt'
function manny(size, look, pose){
  const g = look==='brille'
    ? '<g><rect x="40" y="45" width="18" height="12" rx="3" fill="#1C1B19"/><rect x="62" y="45" width="18" height="12" rx="3" fill="#1C1B19"/><path d="M58 50h4" stroke="#1C1B19" stroke-width="2.5"/><path d="M44 48h7" stroke="rgba(255,255,255,.35)" stroke-width="1.5" stroke-linecap="round"/><path d="M66 48h7" stroke="rgba(255,255,255,.35)" stroke-width="1.5" stroke-linecap="round"/></g>'
    : '<circle cx="50" cy="52" r="4" fill="#1C1B19"/><circle cx="70" cy="52" r="4" fill="#1C1B19"/><circle cx="51.3" cy="50.7" r="1.2" fill="#fff"/><circle cx="71.3" cy="50.7" r="1.2" fill="#fff"/>';
  const right = pose==='jubelt'
    ? '<path d="M100 72 C112 58 118 40 113 28 C104 40 97 56 94 68Z" fill="#1C1B19"/>'
    : '<path d="M102 70 C114 84 114 100 108 108 C102 100 98 88 96 78Z" fill="#1C1B19"/>';
  return `<svg width="${size}" height="${size*140/120}" viewBox="0 0 120 140" role="img" aria-label="Manny">
  <path d="M18 70 C6 84 6 100 12 108 C18 100 22 88 24 78Z" fill="#1C1B19"/>${right}
  <path d="M60 8 C88 8 104 40 104 78 C104 112 86 130 60 130 C34 130 16 112 16 78 C16 40 32 8 60 8Z" fill="#1C1B19"/>
  <path d="M60 30 C78 30 86 44 86 60 C92 76 92 96 86 110 C80 122 70 126 60 126 C50 126 40 122 34 110 C28 96 28 76 34 60 C34 44 42 30 60 30Z" fill="#F6F5F1"/>
  ${g}
  <path d="M54 61 L66 61 L60 70Z" fill="#D9A13B"/>
  <g transform="rotate(-28 46 104)"><rect x="32" y="100.5" width="30" height="7" rx="1.5" fill="#E8622C"/></g>
  <g transform="rotate(28 46 104)"><rect x="32" y="100.5" width="30" height="7" rx="1.5" fill="#E8622C" opacity=".85"/></g>
  <ellipse cx="46" cy="131" rx="11" ry="5" fill="#D9A13B"/><ellipse cx="74" cy="131" rx="11" ry="5" fill="#D9A13B"/>
</svg>`;}
const I = {
 path:'<svg class="icon" viewBox="0 0 24 24"><path d="M6 20V4M6 4h4M6 9h7M6 14h4M6 20h10"/></svg>',
 today:'<svg class="icon" viewBox="0 0 24 24"><rect x="4" y="5" width="16" height="15" rx="2"/><path d="M8 3v4M16 3v4M4 10h16M9 15l2 2 4-4"/></svg>',
 chat:'<svg class="icon" viewBox="0 0 24 24"><path d="M5 18l-1 3 4-1.5A8 8 0 1 0 5 18z"/></svg>',
 user:'<svg class="icon" viewBox="0 0 24 24"><circle cx="12" cy="8" r="4"/><path d="M4 21c1-4 4-6 8-6s7 2 8 6"/></svg>',
 check:'<svg class="icon" viewBox="0 0 24 24"><path d="M5 12l5 5 9-10"/></svg>',
 clock:'<svg class="icon" viewBox="0 0 24 24"><circle cx="12" cy="12" r="8"/><path d="M12 8v4l3 2"/></svg>',
 home:'<svg class="icon" viewBox="0 0 24 24"><path d="M4 11l8-6 8 6v9H4z"/></svg>',
 swap:'<svg class="icon" viewBox="0 0 24 24"><path d="M7 7h12l-3-3M17 17H5l3 3"/></svg>',
 play:'<svg class="icon" viewBox="0 0 24 24"><path d="M8 5v14l11-7z"/></svg>',
 chev:'<svg class="icon" viewBox="0 0 24 24"><path d="M9 6l6 6-6 6"/></svg>',
 x:'<svg class="icon" viewBox="0 0 24 24"><path d="M6 6l12 12M18 6L6 18"/></svg>',
 warn:'<svg class="icon" viewBox="0 0 24 24"><path d="M12 4l9 16H3z"/><path d="M12 10v4M12 17v.5"/></svg>',
 search:'<svg class="icon" viewBox="0 0 24 24"><circle cx="11" cy="11" r="6"/><path d="M20 20l-4.5-4.5"/></svg>',
 users:'<svg class="icon" viewBox="0 0 24 24"><circle cx="9" cy="8" r="3.5"/><path d="M2.5 20c.8-3.5 3.3-5 6.5-5s5.7 1.5 6.5 5M16 4.5a3.5 3.5 0 0 1 0 7M18 15c2 .6 3.2 2.2 3.5 5"/></svg>',
 dumbbell:'<svg class="icon" viewBox="0 0 24 24"><path d="M6 8v8M3 10v4M18 8v8M21 10v4M6 12h12"/></svg>',
 gear:'<svg class="icon" viewBox="0 0 24 24"><circle cx="12" cy="12" r="3"/><path d="M12 3v3M12 18v3M3 12h3M18 12h3M5.6 5.6l2.1 2.1M16.3 16.3l2.1 2.1M5.6 18.4l2.1-2.1M16.3 7.7l2.1-2.1"/></svg>',
 plus:'<svg class="icon" viewBox="0 0 24 24"><path d="M12 5v14M5 12h14"/></svg>',
 lock:'<svg class="icon" viewBox="0 0 24 24"><rect x="5" y="11" width="14" height="9" rx="2"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/></svg>',
 flag:'<svg class="icon" viewBox="0 0 24 24"><path d="M6 21V4h11l-2 4 2 4H6"/></svg>',
 msg:'<svg class="icon" viewBox="0 0 24 24"><path d="M4 5h16v11H9l-5 4z"/></svg>',
 note:'<svg class="icon" viewBox="0 0 24 24"><path d="M6 3h9l4 4v14H6z"/><path d="M9 12h7M9 16h5"/></svg>',
};
function nav(active){
  const items=[['path','Pfad'],['today','Heute'],['chat','Chats'],['user','Profil']];
  return '<nav class="nav">'+items.map(([k,l])=>`<a class="${k===active?'on':''}"><span class="ib">${I[k]}</span>${l}</a>`).join('')+'</nav>';
}
