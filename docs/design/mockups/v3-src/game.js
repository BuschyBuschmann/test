const M='../../../../app/assets/manny/';
const mimg=(look,pose,h)=>`<img src="${M}${look}/3.0x/${pose}.png" style="height:${h}px;display:block" alt="Manny">`;
const I={
 path:'<svg class="icon" viewBox="0 0 24 24"><circle cx="6" cy="18" r="2.5"/><circle cx="18" cy="6" r="2.5"/><path d="M8.5 18H15a3 3 0 0 0 0-6H9a3 3 0 0 1 0-6h6.5"/></svg>',
 today:'<svg class="icon" viewBox="0 0 24 24"><rect x="4" y="5" width="16" height="15" rx="2"/><path d="M8 3v4M16 3v4M4 10h16M9 15l2 2 4-4"/></svg>',
 chat:'<svg class="icon" viewBox="0 0 24 24"><path d="M5 18l-1 3 4-1.5A8 8 0 1 0 5 18z"/></svg>',
 user:'<svg class="icon" viewBox="0 0 24 24"><circle cx="12" cy="8" r="4"/><path d="M4 21c1-4 4-6 8-6s7 2 8 6"/></svg>',
 users:'<svg class="icon" viewBox="0 0 24 24"><circle cx="9" cy="8" r="3.5"/><path d="M2.5 20c.8-3.5 3.3-5 6.5-5s5.7 1.5 6.5 5M16 4.5a3.5 3.5 0 0 1 0 7M18 15c2 .6 3.2 2.2 3.5 5"/></svg>',
 dumbbell:'<svg class="icon" viewBox="0 0 24 24"><path d="M6 8v8M3 10v4M18 8v8M21 10v4M6 12h12"/></svg>',
 gear:'<svg class="icon" viewBox="0 0 24 24"><circle cx="12" cy="12" r="3"/><path d="M12 3v3M12 18v3M3 12h3M18 12h3M5.6 5.6l2.1 2.1M16.3 16.3l2.1 2.1M5.6 18.4l2.1-2.1M16.3 7.7l2.1-2.1"/></svg>',
 check:'<svg class="icon" viewBox="0 0 24 24"><path d="M5 12l5 5 9-10"/></svg>',
 play:'<svg class="icon" viewBox="0 0 24 24" style="fill:currentColor"><path d="M8 5v14l11-7z"/></svg>',
 lock:'<svg class="icon" viewBox="0 0 24 24"><rect x="5" y="11" width="14" height="9" rx="2"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/></svg>',
 flag:'<svg class="icon" viewBox="0 0 24 24" style="fill:currentColor"><path d="M6 21V4h12l-2.5 4 2.5 4H6"/><path d="M6 21V4" stroke="currentColor" stroke-width="2"/></svg>',
 warn:'<svg class="icon" viewBox="0 0 24 24"><path d="M12 4l9 16H3z"/><path d="M12 10v4M12 17v.5"/></svg>',
 back:'<svg class="icon" viewBox="0 0 24 24"><path d="M15 6l-6 6 6 6"/></svg>',
 chev:'<svg class="icon" viewBox="0 0 24 24"><path d="M9 6l6 6-6 6"/></svg>',
 x:'<svg class="icon" viewBox="0 0 24 24"><path d="M6 6l12 12M18 6L6 18"/></svg>',
};
// Spielobjekte, flach mit Tinten-Kontur (wie Manny-Sticker)
const flame=(s)=>`<svg width="${s}" height="${s}" viewBox="0 0 24 24"><path d="M12 2.5c1 3.5 5.5 5.5 5.5 11a5.5 5.5 0 0 1-11 0c0-2.6 1.3-4.3 2.6-5.4.2 1.7 1 2.8 2 3.2-.6-3.3.4-6.3.9-8.8z" fill="#FFC93C" stroke="#1B2733" stroke-width="1.8" stroke-linejoin="round"/><path d="M12 13.5c1 1.2 2.3 2 2.3 3.6a2.3 2.3 0 0 1-4.6 0c0-1.5 1.3-2.3 2.3-3.6z" fill="#F7901E"/></svg>`;
const ice=(s)=>`<svg width="${s}" height="${s}" viewBox="0 0 24 24"><path d="M12 3l8 4.5v9L12 21l-8-4.5v-9z" fill="#7CC7EA" stroke="#1B2733" stroke-width="1.8" stroke-linejoin="round"/><path d="M12 12v9M12 12l8-4.5M12 12L4 7.5" stroke="#1B2733" stroke-width="1.4"/><path d="M7 9.2l2 1.1" stroke="#fff" stroke-width="1.6" stroke-linecap="round"/></svg>`;
const star=(s,fill='#FFC93C')=>`<svg width="${s}" height="${s}" viewBox="0 0 24 24"><path d="M12 2.8l2.8 5.9 6.4.8-4.7 4.4 1.2 6.4L12 17.2l-5.7 3.1 1.2-6.4L2.8 9.5l6.4-.8z" fill="${fill}" stroke="#1B2733" stroke-width="1.8" stroke-linejoin="round"/></svg>`;
function nav(active,items){
  items=items||[['path','Pfad'],['today','Heute'],['chat','Chats'],['user','Profil']];
  return '<nav class="nav">'+items.map(([k,l])=>`<a class="${k===active?'on':''}"><span class="ib">${I[k]}</span>${l}</a>`).join('')+'</nav>';
}
