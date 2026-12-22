#!/usr/bin/env python3
"""Build a reviewer-only catalogue from exactly 49 x 10 independently written entries."""
import argparse, collections, difflib, hashlib, html, itertools, json, pathlib, re, statistics, sys
HERE = pathlib.Path(__file__).resolve().parent
LAND_USE = dict(beamed_mill='бобровая лесопилка',bunkhouse_lane='рабочие общежития',civic_green='площадь у управы',crew_commons='жилой квартал экипажей',crossroads='перекрёсток и придорожная торговля',dam_town='городок у плотины',engine_hangars='двигательные ангары',farm_terraces='фермерские террасы',forest_edge='опушка',forest_rings='лесные угодья бобров',hill_hamlet='деревня на холме',levee_row='жилая улица вдоль дамбы',medical_campus='медицинский городок',orbital_exchange='центральная площадь SpaceX',pine_suburb='сосновое предместье',reed_clinic='тростниковая лечебница',repair_lane='ремонтные дворы',river_market='речной рынок',safety_ring='охранный периметр',timber_centre='торговый центр лесорубов',timber_yard='лесной склад',tooling_service='инструментальные мастерские',watch_marsh='болотная застава')
def normalized(txt):
    return ' '.join(re.findall('[а-яa-z0-9]+',txt.lower().replace('ё','е')))
def trigrams(txt):
    w=normalized(txt).split()
    return set(zip(w,w[1:],w[2:]))
def check(condition,message):
    if not condition: raise ValueError(message)
def load(p):
    return json.loads(pathlib.Path(p).read_text())
def build(inputs,dst):
    roster=load(HERE/'roster.json')
    districts=roster['districts']; by={d['district']:[] for d in districts}
    check(len(by)==49, 'not exactly 49 political districts')
    counts=collections.Counter(); titles={}; bodies={}
    for src in inputs:
        batch=load(src)
        check(isinstance(batch,list),f'{src}: expected array')
        for d in batch:
            z=d['district']; title=d['title'].strip(); text=d['text'].strip()
            check(z in by,f'{z}: unknown district')
            check(2<=len(title)<=100 and 60<=len(text)<=1600,f'{z} {title}: length {len(text)}')
            check(not re.search(r'TODO|PLACEHOLDER|Lorem ipsum|заглушка|\{\w+\}',text+' '+title,re.I),f'{z}: placeholder')
            for key,book in ((normalized(title),titles),(normalized(text),bodies)):
                check(key and key not in book, f'{z} {title}: duplicate of {book.get(key)}');book[key]=z
            # Reordering source files never reassigns read progress; preserve this ID when editing a title.
            prefix='r.memory.'+z[5:].replace('-','.')+'.'
            ident=d.get('id',prefix+hashlib.sha256(normalized(title).encode()).hexdigest()[:12])
            check(re.fullmatch(re.escape(prefix)+'[a-z0-9]+',ident),f'{z}: bad ID {ident}')
            by[z].append(dict(id=ident,district=z,title=title,text=text))
    check(all(len(rows)==10 for rows in by.values()),'uneven/incomplete: '+str({z:len(rows) for z,rows in by.items() if len(rows)!=10}))
    allrows=[s for rows in by.values() for s in rows]; check(len({s['id'] for s in allrows})==490,'duplicate IDs'); grams=[trigrams(s['text']) for s in allrows]; overlaps=[]
    for a,b in itertools.combinations(range(len(allrows)),2):
        inter=len(grams[a]&grams[b])
        if inter:
            ratio=inter/max(1,min(len(grams[a]),len(grams[b])))
            if ratio>=.22: overlaps.append((round(ratio,3),allrows[a]['id'],allrows[b]['id']))
    dst.mkdir(parents=True,exist_ok=True)
    (dst/'stories.json').write_text(json.dumps(allrows,ensure_ascii=False,indent=2)+'\n')
    faction={'beaver':'бобры','spacex':'SpaceX','redneck':'лесорубы','neutral':'нейтралы','outcast':'изгои'}
    md=['# Beaver Mayhem · Что здесь помнят?','','Авторский каталог на утверждение. 49 районов × 10 историй. Имя на карте может повторяться, поэтому используем координату сектора: буквы А–Ж с запада на восток, цифры 1–7 с севера на юг. Начальная фракция указывает культуру времени написания, не текущего владельца.','']
    chunks=[];nav=[]
    esc=html.escape
    for d in districts:
        z=d['district']; co='АБВГДЕЖ'[d['x']]+str(d['y']+1); group=faction[d['initial_faction']];label=d['label'];land=LAND_USE[d['profile']]
        md+=['## '+co+' · '+label,'',f'{land.capitalize()}. Начальная территория: {group}.','']
        nav.append(f'<a href="#{z}" title="{esc(label)}">{co}</a>')
        entry=[]
        for i,s in enumerate(by[z],1):
            md += [f"**{i}. {s['title']}**",'',s['text'],'']
            entry.append(f'<article><h3>{i:02} · {esc(s["title"])}</h3><p>{esc(s["text"])}</p></article>')
        chunks.append(f'<section id="{z}" data-faction="{esc(group)}"><header>{co} / {esc(group)} / {esc(land)}</header><h2>{esc(label)}</h2>{"".join(entry)}</section>')
    (dst/'Районные истории.md').write_text('\n'.join(md))
    page='''<!doctype html><html lang="ru"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>Что здесь помнят? · Beaver Mayhem</title><style>
    *{box-sizing:border-box}body{margin:0 auto;max-width:780px;padding:1.2rem;background:#20291f;color:#f5f0d9;font:17px/1.55 system-ui}h1{font:700 clamp(38px,7vw,68px)/1.03 Georgia;margin:.4em 0}h2{font:700 2.4em/1.1 Georgia;margin:.18em 0 .65em}h3{font-size:1.04em;color:#e1c98d;margin:0}p{margin:.5em 0 1.3em}header,small{font-size:.82em;letter-spacing:.055em;color:#b8c5ac}section{border-top:1px solid #6b7961;padding:1.8rem 0}article{padding:.8rem 0;border-top:1px solid #43513e}nav{display:grid;grid-template-columns:repeat(7,1fr);gap:3px;margin:1.2rem 0}nav a{color:#dfead4;text-align:center;background:#324330;padding:.36em}label{display:block}input{width:100%;margin:.5rem 0;padding:.65rem;background:#152313;color:white;border:1px solid #83947b;border-radius:4px}aside{color:#c6ccb7}a{color:#e1cd8d}</style>
    <body><header>BEAVER MAYHEM / АВТОРСКИЙ КАТАЛОГ</header><h1>Что здесь помнят?</h1><p>490 местных историй для 49 районов. На утверждение, не часть выпущенной игры.</p><aside>Выбери район на сетке: на западе А, на востоке Ж, север сверху. В игре названия повторяются. Фракция в заголовке – первоначальный владелец, а не обязательный нынешний.</aside><nav>'''+''.join(nav)+'''</nav><label>Найти район, фракцию, историю или предмет <input id="q" type="search" placeholder="Например: фонарь"></label><output id="count" aria-live="polite"></output>'''+''.join(chunks)+'''<script>
    const ss=[...document.querySelectorAll('section')],q=document.querySelector('#q');function run(){const term=q.value.trim().toLocaleLowerCase('ru');let count=0;ss.forEach(s=>{const whole=(s.querySelector('header').textContent+' '+s.querySelector('h2').textContent).toLocaleLowerCase('ru').includes(term);let n=0;s.querySelectorAll('article').forEach(a=>{a.hidden=!(whole||a.textContent.toLocaleLowerCase('ru').includes(term));if(!a.hidden)n++});s.hidden=!n;count+=n;});document.querySelector('#count').textContent='Историй: '+count;}q.addEventListener('input',run);document.querySelector('nav').addEventListener('click',()=>{q.value='';run()});run();</script></body></html>'''
    (dst/'Районные истории.html').write_text(page)
    report={'districts':len(by),'stories':len(allrows),'distinct_titles':len(titles),'distinct_texts':len(bodies),'words_min_median_max':[f([len(s['text'].split()) for s in allrows]) for f in (min,statistics.median,max)],'near_text_pairs_review':sorted(overlaps,reverse=True),'content_sha256':hashlib.sha256((dst/'stories.json').read_bytes()).hexdigest()}
    (dst/'corpus_check.json').write_text(json.dumps(report,indent=2,ensure_ascii=False)+'\n')
    print(report)
if __name__=='__main__':
    ap=argparse.ArgumentParser();ap.add_argument('inputs',nargs='+');ap.add_argument('--output',type=pathlib.Path,default=HERE/'catalog');args=ap.parse_args();build(args.inputs,args.output)
