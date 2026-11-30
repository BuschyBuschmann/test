# Runde 3: Farbvarianten. Erzeugt b3-<variante>-<screen>.html aus den b2-Quellen (unverändert) plus Override-CSS.
import os,re
D=os.path.dirname(os.path.abspath(__file__))
V=[
 dict(slug='karmin',name='Karmin',dark=True,mood='Dunkles, sattes Rot auf warmem Schwarz, Gold nur für Belohnung. Ernsthaft und kraftvoll.',
  page='#121011',card='#1C1A19',raised='#272423',t1='#F3EFEA',t2='#B8B1AA',t3='#8F8882',empty='#77706A',
  fill='#A3122A',on='#FFFFFF',on2='#FFD6DB',ui='#F0475E',ink='#A3122A',reward='#F2B544',led='#F0475E',board='#1C1A19',board2='#2C2826',bt2='#B8B1AA',
  sw=[('Grund','#121011'),('Leitfarbe','#A3122A'),('Rot auf Dunkel','#F0475E'),('Nebenfarbe','#F2B544')]),
 dict(slug='signalrot',name='Signalrot',dark=False,mood='Klares Rot auf viel Weiß, die Tafel wird selbst rot. Direkt und sportlich.',
  page='#F5F4F2',card='#FFFFFF',raised='#EAE8E5',t1='#161515',t2='#4D4A48',t3='#6B6866',empty='#8A8784',
  fill='#D9001B',on='#FFFFFF',on2='#FFFFFF',ui='#D9001B',ink='#D9001B',reward='#D9001B',led='#FFFFFF',board='#D9001B',board2='#B00016',bt2='#FFFFFF',
  sw=[('Grund','#F5F4F2'),('Leitfarbe','#D9001B'),('Tinte','#161515')]),
 dict(slug='nachtblau',name='Nachtblau',dark=True,mood='Kühles Himmelblau auf Nachtblau, Orange aus Mannys Schnabel für Streak und Belohnung.',
  page='#0A111C',card='#121B29',raised='#1B2636',t1='#EEF3F9',t2='#A9B6C7',t3='#7F8DA0',empty='#6A7A8F',
  fill='#3D9BFF',on='#04101F',on2='#16324F',ui='#3D9BFF',ink='#1467C8',reward='#FF8A3D',led='#3D9BFF',board='#121B29',board2='#1F2B3D',bt2='#A9B6C7',
  sw=[('Grund','#0A111C'),('Leitfarbe','#3D9BFF'),('Auf Hell','#1467C8'),('Nebenfarbe','#FF8A3D')]),
 dict(slug='tuerkis',name='Türkis',dark=False,mood='Sattes Türkis auf hellem Grund, dunkle Tafel. Frisch, klar, gesund ohne Kliniklook.',
  page='#F2F5F4',card='#FFFFFF',raised='#E4EAE8',t1='#0F1A18',t2='#43514E',t3='#61706C',empty='#85918E',
  fill='#00A88E',on='#03241E',on2='#03241E',ui='#00796A',ink='#00796A',reward='#00A88E',led='#00A88E',board='#0F1A18',board2='#1E2B28',bt2='#A7B5B1',
  sw=[('Grund','#F2F5F4'),('Leitfarbe','#00A88E'),('Auf Hell','#00796A'),('Tafel','#0F1A18')]),
 dict(slug='himbeere',name='Himbeere',dark=True,mood='Leuchtende Himbeere auf Schwarz. Jung und laut, ohne bunt zu sein.',
  page='#111013',card='#1B191D',raised='#262329',t1='#F4F0F2',t2='#B9B0B6',t3='#8F868D',empty='#7A7178',
  fill='#F0287A',on='#1A0610',on2='#1A0610',ui='#F0287A',ink='#C8115F',reward='#F0287A',led='#F0287A',board='#1B191D',board2='#2A262C',bt2='#B9B0B6',
  sw=[('Grund','#111013'),('Leitfarbe','#F0287A'),('Auf Hell','#C8115F')]),
 dict(slug='dunkelgruen-tanne',name='Dunkelgrün Tanne',dark=True,mood='Kühles Tannengrün auf grünlichem Schwarz, Gold nur für Belohnung. Ruhig, kräftig, nach Rasen bei Flutlicht.',
  page='#0F1211',card='#1A1D1B',raised='#252926',t1='#EFF2EE',t2='#AEB5AF',t3='#868D87',empty='#74786F',
  fill='#145C3F',on='#FFFFFF',on2='#CFEBDD',ui='#3FBF83',ink='#145C3F',reward='#F2B544',led='#3FBF83',board='#1A1D1B',board2='#29302B',bt2='#AEB5AF',
  sw=[('Grund','#0F1211'),('Leitfarbe','#145C3F'),('Grün auf Dunkel','#3FBF83'),('Nebenfarbe','#F2B544')]),
 dict(slug='dunkelgruen-moos',name='Dunkelgrün Moos',dark=True,mood='Warmes Moosgrün auf warmem Schwarz, Kupfer für Belohnung. Erdig, naturnah, gelassen.',
  page='#12120F',card='#1D1C19',raised='#282724',t1='#F2F0EA',t2='#B4B1A8',t3='#8B887F',empty='#787469',
  fill='#4B5A1C',on='#FFFFFF',on2='#E4EBC9',ui='#9DB25A',ink='#4B5A1C',reward='#E8955A',led='#9DB25A',board='#1D1C19',board2='#2C2B27',bt2='#B4B1A8',
  sw=[('Grund','#12120F'),('Leitfarbe','#4B5A1C'),('Grün auf Dunkel','#9DB25A'),('Nebenfarbe','#E8955A')]),
 dict(slug='moos-hell',name='Moos hell',dark=False,mood='Moosgrün auf Weiß, die Tafel wird selbst moosgrün, Kupfer für Belohnung. Hell, erdig, ruhig.',
  page='#FAFAF7',card='#FFFFFF',raised='#EFEEE9',t1='#161614',t2='#4B4A45',t3='#6A6862',empty='#8A877F',
  fill='#4B5A1C',on='#FFFFFF',on2='#E4EBC9',ui='#4B5A1C',ink='#4B5A1C',reward='#E8955A',led='#FFFFFF',board='#4B5A1C',board2='#3B4716',bt2='#FFFFFF',
  sw=[('Grund','#FAFAF7'),('Leitfarbe','#4B5A1C'),('Erhöht','#EFEEE9'),('Nebenfarbe','#E8955A')]),
]
def css_a(v):
    dark=v['dark']
    s=f""":root{{--page:{v['page']};--card:{v['card']};--raised:{v['raised']};--t1:{v['t1']};--t2:{v['t2']};--t3:{v['t3']};--empty:{v['empty']};
--hair:{'rgba(255,255,255,.09)' if dark else 'rgba(20,21,22,.10)'};--board:{v['board']};--board2:{v['board2']};--bt2:{v['bt2']};--led:{v['led']};--bhair:{'rgba(255,255,255,.14)' if not dark else 'rgba(255,255,255,.10)'}}}
.box.now{{background:{v['fill']};color:{v['on']}}}
.btn .sq{{background:{v['fill']};color:{v['on']}}}
.rts{{background:{v['fill']};color:{v['on']}}}.rts span,.rts .wk small{{color:{v['on2']}}}.rts .wk{{color:{v['on']}}}.rts .ic{{background:{v['on']};color:{v['fill']}}}
.box.goald,.pe.done .ic{{color:{v['reward'] if not dark else v['fill']}}}.box.goald .i{{fill:{v['reward'] if not dark else v['fill']}}}
.chip .i{{color:var(--bt2)}}
"""
    if not dark and v['led']=='#FFFFFF':
        s+=f".ph .c{{background:{v['board2']}}}.ph .c.cur{{box-shadow:0 0 0 2px var(--board),0 0 0 4px #FFFFFF}}.chip{{background:{v['board2']}}}.tag{{border-color:rgba(255,255,255,.6);color:#fff}}.top .sub,.score .l,.score .n small,.ph .lab{{color:#FFFFFF}}.pips i{{background:{v['board2']}}}.pips i.t{{box-shadow:inset 0 0 0 1.5px #fff}}\n"
    if dark:
        s+=f""".box.done,.box.goald,.pe.done .ic{{background:var(--t1);color:var(--page)}}
.btn,.cu .go{{background:var(--t1);color:var(--page)}}.btn small{{color:var(--raised)}}
.board{{border-bottom:1px solid var(--hair)}}.nav{{background:var(--card)}}
.box.now{{box-shadow:0 0 0 2px var(--card),0 0 0 4px var(--t1)}}
.seg .on{{background:var(--t1);color:var(--page)}}
"""
    return s
def css_d(v):
    dark=v['dark']
    s=f""":root{{--bg:{v['page']};--card:{v['card'] if dark else '#FFFFFF'};--raised:{v['raised']};--t1:{v['t1']};--t2:{v['t2']};--t3:{v['t3']};--coral:{v['fill']};--on:{v['on']};--hair:{'rgba(255,255,255,.09)' if dark else 'rgba(20,20,20,.09)'}}}
.main .k,.main .m{{color:{v['on2']}}}
.segs i{{background:{v['on']};opacity:.3}}.segs i.d{{opacity:1}}
.go2{{background:{('var(--bg)' if dark else 'var(--t1)') if v['on']=='#FFFFFF' else v['on']};color:{'var(--t1)' if (dark and v['on']=='#FFFFFF') else '#FFFFFF'}}}.go2 .i{{color:{v['ui'] if v['on']=='#FFFFFF' and dark else ('#FFFFFF' if v['on']=='#FFFFFF' else v['fill'])}}}
.time .on{{background:var(--t1);color:var(--bg)}}
.wz .bars i.d,.row .ck.d{{background:{v['ui']}}}.row .ck.d{{color:{v['on'] if v['ui']==v['fill'] else '#FFFFFF'}}}.row .ck.n{{box-shadow:inset 0 0 0 2px {v['ui']}}}
.chip .fl .i{{color:{v['reward'] if dark else v['ui']}}}
.back{{background:{'#2A272C' if dark else '#D9D7D3'}}}.back2{{background:{'#38343A' if dark else '#C8C5C0'}}}
.nav{{background:var(--bg)}}
"""
    return s
def css_b(v):
    s=f""".btn{{background:{v['fill']};color:{v['on']}}}.chip .fl .i{{color:{v['ink']}}}
"""
    if v['dark']:
        s+=f"""body{{background:#0E1726}}.status,.hd{{color:#EEF3F9}}.chip{{color:#102233}}.hd .sub{{color:#A9B6C7}}
.nav{{background:{v['card']};border-top-color:rgba(255,255,255,.09)}}.nav a{{color:{v['t3']}}}.nav a.on{{color:{v['t1']}}}.nav a.on .ib{{background:{v['raised']}}}
"""
    return s
def svg_b(html,v):
    h=html
    # Route und erledigte Knoten in Leitfarbe (Tinte auf Eis), aktueller Knoten und Fahnen in Leitfarbe
    h=h.replace('stroke="#0B4F8A" stroke-width="4"',f'stroke="{v["ink"]}" stroke-width="4"')
    h=h.replace('<g fill="#0B4F8A" stroke="#FFFFFF" stroke-width="2">',f'<g fill="{v["ink"]}" stroke="#FFFFFF" stroke-width="2">')
    h=h.replace('fill="#F28C28" stroke="#17222C" stroke-width="2"/><text x="110" y="471" fill="#17222C">',f'fill="{v["fill"]}" stroke="#17222C" stroke-width="2"/><text x="110" y="471" fill="{v["on"]}">')
    h=h.replace('<path d="M274 462h20l-5 6 5 6h-20" fill="#F28C28"/>',f'<path d="M274 462h20l-5 6 5 6h-20" fill="{v["fill"]}"/>')
    if v['dark']:
        h=h.replace('<stop offset="0" stop-color="#F1F6FA"/><stop offset="1" stop-color="#D3E5F0"/>','<stop offset="0" stop-color="#0E1726"/><stop offset="1" stop-color="#263B53"/>')
        h=h.replace('fill="#C5DCEA"','fill="#30496A"')
        h=h.replace('<stop offset="0" stop-color="#0E5A97"/><stop offset="1" stop-color="#062C52"/>','<stop offset="0" stop-color="#0B3E6B"/><stop offset="1" stop-color="#041A33"/>')
    return h
src={'anzeigetafel-pfad':('b2-anzeigetafel-pfad.html','a'),'eisberg-pfad':('b2-eisberg-pfad.html','b'),'anzeigetafel-heute':('b2-anzeigetafel-heute.html','a'),'kartenstapel-heute':('b2-kartenstapel-heute.html','d')}
import sys
ONLY=sys.argv[1:]
ALL=V
V=[v for v in V if not ONLY or v['slug'] in ONLY]
names=[]
for v in V:
    for scr,(f,k) in src.items():
        h=open(os.path.join(D,f)).read()
        if k=='b': h=svg_b(h,v)
        css={'a':css_a,'b':css_b,'d':css_d}[k](v)
        h=h.replace('</head>',f'<style>/* Variante {v["name"]} */\n{css}</style></head>',1)
        n=f'b3-{v["slug"]}-{scr}'; open(os.path.join(D,n+'.html'),'w').write(h); names.append(n)
    sw=''.join(f'<div class="s"><i style="background:{c}"></i><span>{l}<br><b>{c}</b></span></div>' for l,c in v['sw'])
    imgs=''.join(f'<figure><img src="b3-png/{v["slug"]}-{s}.png"><figcaption>{c}</figcaption></figure>' for s,c in [('anzeigetafel-pfad','Pfad · A Anzeigetafel'),('eisberg-pfad','Pfad · B Eisberg'),('anzeigetafel-heute','Heute · A Anzeigetafel'),('kartenstapel-heute','Heute · D Kartenstapel')])
    open(os.path.join(D,f'b3-tafel-{v["slug"]}.html'),'w').write(f'''<!doctype html><html lang="de"><head><meta charset="utf-8"><link rel="stylesheet" href="fonts.css"><style>
*{{box-sizing:border-box;margin:0;padding:0}}body{{width:1400px;background:#E9E9E6;color:#161616;font-family:"Space Grotesk",sans-serif;padding:36px 40px}}
.hd{{display:flex;justify-content:space-between;align-items:flex-end;gap:24px}}h1{{font-weight:500;font-size:30px;line-height:36px}}p{{font-size:16px;line-height:22px;color:#4B4B4B;margin-top:4px;max-width:640px}}
.sw{{display:flex;gap:16px}}.s{{display:flex;gap:8px;align-items:center;font-size:13px;line-height:17px;color:#4B4B4B}}.s i{{width:36px;height:36px;border-radius:8px;border:1px solid rgba(0,0,0,.14)}}.s b{{font-weight:500;color:#161616}}
.row{{display:flex;gap:20px;margin-top:24px}}figure{{flex:1}}img{{display:block;width:310px;height:671px;border-radius:16px;border:1px solid rgba(0,0,0,.1)}}figcaption{{font-size:14px;color:#4B4B4B;margin-top:8px}}
.foot{{margin-top:16px;font-size:12px;color:#6A6A6A}}</style></head><body>
<div class="hd"><div><h1>{v["name"]} · {"dunkler Grund" if v["dark"] else "heller Grund"}</h1><p>{v["mood"]}</p></div><div class="sw">{sw}</div></div>
<div class="row">{imgs}</div><div class="foot">CuraOne v4c · Farbvariante der v4b-Screens · nach unslop von Damir Sokolovsky (@heydamir), CC BY 4.0 · Manny unverändert</div></body></html>''')
rows=''.join(f'<div class="v"><div class="t"><h2>{v["name"]}</h2><p>{v["mood"]}</p><div class="sw">'+''.join(f'<i style="background:{c}"></i>' for _,c in v['sw'])+'</div></div>'+''.join(f'<img src="b3-png/{v["slug"]}-{s}.png">' for s in ['anzeigetafel-pfad','eisberg-pfad','anzeigetafel-heute','kartenstapel-heute'])+'</div>' for v in V)
OUT='b3-uebersicht.html' if not ONLY else os.environ.get('OUT','b3-vergleich.html')
if ONLY:
    CMP=os.environ.get('CMP','karmin').split(',')
    V=[v for c in CMP for v in ALL if v['slug']==c]+V
    rows=''.join(f'<div class="v"><div class="t"><h2>{v["name"]}</h2><p>{v["mood"]}</p><div class="sw">'+''.join(f'<i style="background:{c}"></i>' for _,c in v['sw'])+'</div></div>'+''.join(f'<img src="b3-png/{v["slug"]}-{s}.png">' for s in ['anzeigetafel-pfad','eisberg-pfad','anzeigetafel-heute','kartenstapel-heute'])+'</div>' for v in V)
open(os.path.join(D,OUT),'w').write(f'''<!doctype html><html lang="de"><head><meta charset="utf-8"><link rel="stylesheet" href="fonts.css"><style>
*{{box-sizing:border-box;margin:0;padding:0}}body{{width:1400px;background:#E9E9E6;color:#161616;font-family:"Space Grotesk",sans-serif;padding:36px 40px}}
h1{{font-weight:500;font-size:28px}}.lead{{font-size:15px;color:#4B4B4B;margin:4px 0 20px}}
.v{{display:flex;gap:16px;align-items:flex-start;background:#fff;border-radius:16px;padding:16px;margin-bottom:16px}}
.t{{width:300px;flex:none}}h2{{font-weight:500;font-size:22px}}.t p{{font-size:14px;line-height:20px;color:#4B4B4B;margin-top:4px}}
.sw{{display:flex;gap:6px;margin-top:12px}}.sw i{{width:28px;height:28px;border-radius:6px;border:1px solid rgba(0,0,0,.14)}}
.v img{{width:226px;height:489px;border-radius:12px;border:1px solid rgba(0,0,0,.1)}}</style></head><body>
<h1>{'CuraOne v4c · fünf Farbvarianten' if not ONLY else os.environ.get('TITLE','CuraOne v4c · Karmin und Dunkelgrün im Vergleich')}</h1><div class="lead">Je Zeile: Pfad A, Pfad Eisberg, Heute A, Heute D in derselben Farbe</div>{rows}</body></html>''')
print(' '.join(names))
