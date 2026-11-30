// Farbtafel je Variante (Runde 4, satte Farben, optional Farbfläche). Manny: bestehende Grafik, unverändert.
const MANNY='../../../../app/assets/manny/brille/3.0x/normal.png';
function ico(d,c,w=2.4){return `<svg width="26" height="26" viewBox="0 0 24 24" fill="none" stroke="${c}" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round">${d}</svg>`}
function tafel(p){
  const B=p.band, hi=B?p.bandInk:p.t1, hi2=B?p.bandInk2:p.t2, lab=B?p.bandInk2:p.t3;
  const ink=p.dark?p.page:p.line, objInk=p.dark?'#142029':p.line;
  const flame=`<svg width="22" height="22" viewBox="0 0 24 24"><path d="M12 2.5c1 3.5 5.5 5.5 5.5 11a5.5 5.5 0 0 1-11 0c0-2.6 1.3-4.3 2.6-5.4.2 1.7 1 2.8 2 3.2-.6-3.3.4-6.3.9-8.8z" fill="${p.earned}" stroke="${objInk}" stroke-width="1.8" stroke-linejoin="round"/><path d="M12 13.5c1 1.2 2.3 2 2.3 3.6a2.3 2.3 0 0 1-4.6 0c0-1.5 1.3-2.3 2.3-3.6z" fill="#F89028"/></svg>`;
  const ice=`<svg width="22" height="22" viewBox="0 0 24 24"><path d="M12 3l8 4.5v9L12 21l-8-4.5v-9z" fill="${p.freeze}" stroke="${objInk}" stroke-width="1.8" stroke-linejoin="round"/><path d="M12 12v9M12 12l8-4.5M12 12L4 7.5" stroke="${objInk}" stroke-width="1.4"/></svg>`;
  const star=(f,s=30)=>`<svg width="${s}" height="${s}" viewBox="0 0 24 24"><path d="M12 2.8l2.8 5.9 6.4.8-4.7 4.4 1.2 6.4L12 17.2l-5.7 3.1 1.2-6.4L2.8 9.5l6.4-.8z" fill="${f}" stroke="${objInk}" stroke-width="1.8" stroke-linejoin="round"/></svg>`;
  const edge=(c)=>`border:2px solid ${c};box-shadow:0 4px 0 ${c}`;
  const node=(bg,inner,s,lk)=>`<div style="width:${s}px;height:${s}px;border-radius:50%;background:${bg};${edge(lk?p.lockLine:p.line)};display:flex;align-items:center;justify-content:center;flex:none">${inner}</div>`;
  const conn=`<div style="flex:1;height:0;border-top:4px dotted ${p.lockLine};margin:0 2px"></div>`;
  const sw=[['Seite','page'],['Karte','card'],['Erhöht','raised'],['Kontur','line'],['Text 1','t1'],['Text 2','t2'],['Text 3','t3'],['Jetzt tun','go'],['Verdient','earned'],['Erledigt','done'],['Freeze','freeze'],['Gesperrt','lock']].concat(p.band?[['Fläche','band']]:[]);
  const badge=(i,n)=>`<span style="display:inline-flex;align-items:center;gap:6px;height:36px;padding:0 12px 0 8px;border-radius:10px;background:${p.card};${edge(p.line)};font-weight:600;font-size:16px;color:${p.t1}">${i}${n}</span>`;
  return `<div style="width:390px;background:${p.page};color:${p.t1};padding:20px 16px 24px;font-family:'DM Sans',sans-serif;font-variant-numeric:tabular-nums">
   <div style="font-size:22px;line-height:28px;font-weight:600">${p.name}</div>
   <div style="font-size:14px;line-height:20px;color:${p.t2};margin-top:4px;min-height:60px">${p.idee}</div>
   <div style="${B?`background:${B};margin:16px -16px 0;padding:16px 16px 20px`:'margin-top:16px'}"><div style="display:flex;justify-content:space-between;align-items:center">
     <div><div style="font-size:26px;line-height:32px;font-weight:600;color:${hi}">Woche 5</div><div style="font-size:14px;color:${hi2}">Phase 2 · Kreuzband</div></div>
     <div style="display:flex;gap:8px">${badge(flame,'12')}${badge(ice,'2')}</div></div>
   <div style="display:flex;align-items:flex-end;gap:4px;margin-top:20px;height:132px">
     <img src="${MANNY}" style="height:118px;margin-right:4px" alt="Manny">
     <div style="flex:1;display:flex;align-items:center;padding-bottom:28px">
      ${node(p.done,ico('<path d="M5 12l5 5 9-10"/>',objInk),44)}${conn}${node(p.go,ico('<path d="M8 5v14l11-7z" fill="'+(p.goInk)+'"/>',p.goInk,1.5),60)}${conn}${node(p.earned,star(p.earned,26),48)}${conn}${node(p.lock,ico('<rect x="5" y="11" width="14" height="9" rx="2"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/>',p.t3,1.8),44,true)}
     </div></div>
   <div style="display:flex;justify-content:flex-end;gap:0;font-size:12px;line-height:16px;color:${lab};margin-top:-26px;padding-left:104px">
     <span style="flex:1;text-align:left">erledigt</span><span style="flex:1;text-align:center">heute</span><span style="flex:1;text-align:center">Meilenstein</span><span style="flex:1;text-align:right">gesperrt</span></div></div>
   <div style="margin-top:20px;height:56px;border-radius:12px;background:${p.go};color:${p.goInk};${edge(p.line)};display:flex;align-items:center;justify-content:center;font-size:17px;font-weight:600">Training starten</div>
   <div style="margin-top:20px;background:${p.bandCard?p.band:p.card};border:${p.bandCard?'2px solid '+p.line:'1px solid rgba(18,28,38,.10)'};border-radius:16px;padding:14px 16px;display:flex;justify-content:space-between;align-items:center">
     <div><div style="font-size:17px;font-weight:600;color:${p.bandCard?p.bandInk:p.t1}">Wochenziel</div><div style="font-size:14px;color:${p.bandCard?p.bandInk2:p.t2}">2 von 3 Trainingstagen</div><div style="font-size:13px;color:${p.bandCard?p.bandInk2:p.t3}">Mittwoch, 7. Oktober</div></div>
     <div style="display:flex">${star(p.earned,26)}${star(p.earned,26)}${star(p.lock,26)}</div></div>
   <div style="display:grid;grid-template-columns:1fr 1fr 1fr;gap:8px;margin-top:20px">
     ${sw.map(([n,k])=>`<div style="display:flex;gap:8px;align-items:center"><span style="width:28px;height:28px;border-radius:8px;background:${p[k]};border:1.5px solid ${p.dark?'#4B5C6B':'rgba(30,40,50,.25)'};flex:none"></span><div style="font-size:12px;line-height:15px"><div style="color:${p.t1}">${n}</div><div style="color:${p.t3}">${p[k]}</div></div></div>`).join('')}
   </div>
   <div style="margin-top:16px;font-size:12px;line-height:17px;color:${p.t3}">${Object.entries(p.k||{}).map(([a,b])=>a+' '+String(b).replace('.',',')+':1').join(' · ')}</div>
  </div>`;
}
