"""Audit structure of the real shipped volumes, including example card/display contracts.
Run: python tests/cards/library/check_books.py [reference content directory ...].
This validates structure, not truth of a historical claim or legal moves by itself.
"""
from pathlib import Path
import json, sys, re
from collections import Counter
ROOT = Path(__file__).resolve().parents[3]
IDS = 'klondike freecell spider yukon pyramid tripeaks scorpion forty_thieves canfield golf whist bridge preferans holdem five_card_draw durak transfer_durak encyclopedia'.split()
def run(roots):
    problems=[];rows=[]
    for name in IDS:
        hits=[p/(name+'.json') for p in roots if (p/(name+'.json')).is_file()]
        if not hits: problems.append(name+': missing book');continue
        b=json.loads(hits[0].read_text())
        def check(x,msg):
            if not x: problems.append(name+': '+msg)
        check(b.get('id')==name,'ID mismatch')
        check(all(isinstance(b.get(x),str) and b[x].strip() for x in ('title','subtitle','author')),'missing credits')
        check(len({c['id'] for c in b['chapters']})==len(b['chapters']),'duplicate chapter identifiers')
        cids={c['id'] for c in b['chapters']}
        check({'basics','walkthrough','reference'}<=cids,'missing baseline navigation targets')
        if name!='encyclopedia': check({'rules','scoring','strategy'}<=cids,'missing guide navigation targets')
        check(b['sources'] and all(s['url'].startswith('https://') and s['title'].strip() for s in b['sources']),'unattributed source')
        pages=examples=words=0
        for c in b['chapters']:
            check(c['pages'] and isinstance(c['pages'],list), 'empty '+c['id'])
            for pi,p in enumerate(c['pages']):
                pages+=1; where=f"{c['id']}:{pi}"
                check(isinstance(p['text'],str) and bool(re.search('[а-яёА-ЯЁ]',p['text'])),'empty/Russian text '+where)
                words+=len(p['text'].split())
                for ex in p.get('examples',[]):
                    examples+=1
                    check(ex['title'].strip() and ex.get('caption','').strip() and ex['zones'],'unlabelled illustration '+where)
                    check(len({z['id'] for z in ex['zones']})==len(ex['zones']),'duplicate illustration zone '+where)
                    for z in ex['zones']:
                        check(z['label'].strip() and isinstance(z['cards'],list),'unlabelled cards '+where)
                        check(all(type(card) in (int,float) and int(card)==card and -1<=card<=103 for card in z['cards']),'out of pack '+where)
                        check(all(type(pos) in (int,float) and int(pos)==pos and 0<=pos<len(z['cards']) for pos in z.get('face_down',[])),'invalid hidden position '+where)
        check(examples>=2,'needs worked diagrams')
        check((ROOT/'assets/cards/book_covers'/f'{name}.svg').exists(),'missing cover')
        rows.append((name,len(b['chapters']),pages,examples,words))
    return problems,rows
if __name__=='__main__':
    problems,rows=run([Path(p) for p in sys.argv[1:]] or [ROOT/'assets/books/cards'])
    for row in rows: print('%-16s %2d chapters %3d pages %3d diagrams %5d words'%row)
    print('%d books, %d pages, %d diagrams; %d audit findings'%(len(rows),sum(r[2] for r in rows),sum(r[3] for r in rows),len(problems)))
    print('\n'.join(problems))
    sys.exit(bool(problems))

