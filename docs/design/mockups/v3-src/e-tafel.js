// Farbtafel je Variante (Runde 5: eine Leitfarbe, reduzierte Objektformen). Manny: bestehende Grafik, unverändert.
const MANNY='../../../../app/assets/manny/brille/3.0x/normal.png';
function tafel(p){
  const st=p.form; // 'Sticker' | 'flach' | 'flach mit Ring' | 'Kontur'
  const obj=(bg,ring)=>{
    if(st==='Sticker')return `background:${bg};border:2px solid ${p.line};box-shadow:0 4px 0 ${p.line}`;
    if(st==='Kontur')return `background:${bg};border:2px solid ${ring||p.line}`;
    if(st==='flach mit Ring')return `background:${bg};border:2px solid ${ring||'transparent'}`;
    return `background:${bg};border:2px solid transparent`;
  };
  const sv=(d,c,w=2.4,f='none')=>`<svg width="24" height="24" viewBox="0 0 24 24" fill="${f}" stroke="${c}" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round">${d}</svg>`;
  const CHECK='<path d="M5 12l5 5 9-10"/>',LOCK='<rect x="5" y="11" width="14" height="9" rx="2"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/>',PLAY='<path d="M8 5v14l11-7z"/>';
  const star=(f,s=26,l=p.earnedLine)=>`<svg width="${s}" height="${s}" viewBox="0 0 24 24"><path d="M12 2.8l2.8 5.9 6.4.8-4.7 4.4 1.2 6.4L12 17.2l-5.7 3.1 1.2-6.4L2.8 9.5l6.4-.8z" fill="${f}" stroke="${l}" stroke-width="1.8" stroke-linejoin="round"/></svg>`;
  const flame=`<svg width="20" height="20" viewBox="0 0 24 24"><path d="M12 2.5c1 3.5 5.5 5.5 5.5 11a5.5 5.5 0 0 1-11 0c0-2.6 1.3-4.3 2.6-5.4.2 1.7 1 2.8 2 3.2-.6-3.3.4-6.3.9-8.8z" fill="${p.side||p.lead}" stroke="${p.dark?p.side||p.lead:p.t1}" stroke-width="1.6" stroke-linejoin="round"/></svg>`;
  const ice=`<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="${p.freezeInk}" stroke-width="1.8" stroke-linejoin="round"><path d="M12 3l8 4.5v9L12 21l-8-4.5v-9z"/><path d="M12 12v9M12 12l8-4.5M12 12L4 7.5"/></svg>`;
  const badge=(i,n)=>`<span style="display:inline-flex;align-items:center;gap:6px;height:36px;padding:0 12px 0 10px;border-radius:10px;${st==='Sticker'?`background:${p.card};border:2px solid ${p.line};box-shadow:0 3px 0 ${p.line}`:`background:${p.raised}`};font-weight:600;font-size:16px;color:${p.t1}">${i}${n}</span>`;
  const node=(css,inner,s)=>`<div style="width:${s}px;height:${s}px;border-radius:50%;${css};display:flex;align-items:center;justify-content:center;flex:none">${inner}</div>`;
  const conn=`<div style="flex:1;height:0;border-top:3px dotted ${p.dark?'#3A3F47':'#C9CDD3'};margin:0 2px"></div>`;
  const doneRing=st==='flach mit Ring'?p.lead:(st==='Kontur'?p.line:null);
  const manny=p.disc?`<div style="width:112px;height:112px;border-radius:50%;background:${p.disc};display:flex;align-items:flex-end;justify-content:center;overflow:hidden;flex:none"><img src="${MANNY}" style="height:104px;margin-bottom:-4px"></div>`:`<img src="${MANNY}" style="height:118px">`;
  const sw=[['Seite','page'],['Karte','card'],['Erhöht','raised'],['Text 1','t1'],['Text 2','t2'],['Text 3','t3'],['Leitfarbe','lead']].concat(p.side?[['Nebenfarbe','side']]:[]).concat([['Erledigt','done'],['Gesperrt','lock']]).concat(p.disc?[['Manny-Scheibe','disc']]:[]);
  return `<div style="width:390px;background:${p.page};color:${p.t1};padding:20px 16px 24px;font-family:'DM Sans',sans-serif;font-variant-numeric:tabular-nums">
   <div style="display:flex;justify-content:space-between;align-items:baseline"><div style="font-size:22px;line-height:28px;font-weight:600">${p.name}</div><div style="font-size:13px;color:${p.t3}">Objektform: ${st}</div></div>
   <div style="font-size:14px;line-height:20px;color:${p.t2};margin-top:4px;min-height:80px">${p.idee}</div>
   <div style="display:flex;justify-content:space-between;align-items:center;margin-top:12px">
     <div><div style="font-size:26px;line-height:32px;font-weight:600">Woche 5</div><div style="font-size:14px;color:${p.t2}">Phase 2 · Kreuzband</div></div>
     <div style="display:flex;gap:8px">${badge(flame,'12')}${badge(ice,'2')}</div></div>
   <div style="display:flex;align-items:center;gap:6px;margin-top:20px;height:124px">${manny}
     <div style="flex:1;display:flex;align-items:center">
      ${node(obj(p.done,doneRing),sv(CHECK,p.doneInk),44)}${conn}${node(obj(p.go),sv(PLAY,p.goInk,1.5,p.goInk),60)}${conn}${node(obj(p.dark?p.raised:p.card,st==='flach'?null:p.line)+(st==='flach'?`;background:${p.raised}`:''),star(p.side||p.earned,26),48)}${conn}${node(obj(p.lock,st==='Kontur'?(p.dark?'#3A3F47':'#C9CDD3'):null),sv(LOCK,p.lockInk,1.8),44)}
     </div></div>
   <div style="display:flex;font-size:12px;line-height:16px;color:${p.t3};padding-left:124px;margin-top:-2px">
     <span style="flex:1">erledigt</span><span style="flex:1;text-align:center">heute</span><span style="flex:1;text-align:center">Meilenstein</span><span style="flex:1;text-align:right">gesperrt</span></div>
   <div style="margin-top:20px;height:56px;border-radius:14px;${obj(p.go)};color:${p.goInk};display:flex;align-items:center;justify-content:center;font-size:17px;font-weight:600">Training starten</div>
   <div style="margin-top:16px;background:${p.card};border:1px solid ${p.hair};border-radius:16px;padding:14px 16px">
     <div style="display:flex;justify-content:space-between;align-items:center"><div><div style="font-size:17px;font-weight:600">Wochenziel</div><div style="font-size:14px;color:${p.t2}">2 von 3 Trainingstagen</div></div>
     <div style="display:flex">${star(p.side||p.earned)}${star(p.side||p.earned)}${star(p.dark?p.raised:p.lock,26,p.dark?'#4A505A':'#AEB3BA')}</div></div>
     <div style="height:8px;border-radius:4px;background:${p.raised};margin-top:12px;overflow:hidden"><div style="width:66%;height:100%;background:${p.lead};border-radius:4px"></div></div>
     <div style="font-size:13px;color:${p.t3};margin-top:6px">Mittwoch, 7. Oktober</div></div>
   <div style="display:grid;grid-template-columns:1fr 1fr 1fr;gap:8px;margin-top:20px">
     ${sw.map(([n,k])=>`<div style="display:flex;gap:8px;align-items:center"><span style="width:28px;height:28px;border-radius:8px;background:${p[k]};border:1.5px solid ${p.dark?'#3A3F47':'rgba(14,17,22,.18)'};flex:none"></span><div style="font-size:12px;line-height:15px"><div>${n}</div><div style="color:${p.t3}">${p[k]}</div></div></div>`).join('')}
   </div>
   <div style="margin-top:16px;font-size:12px;line-height:17px;color:${p.t3}">${Object.entries(p.k).map(([a,b])=>a+' '+String(b).replace('.',',')+':1').join(' · ')}</div>
  </div>`;
}
