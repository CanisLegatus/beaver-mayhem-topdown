"""Offline search for ordinary shuffled Klondike/Yukon deals. Unknown ≠ loss.
The generated bank is independently replayed by Godot, not trusted as moves.
"""
from functools import lru_cache
import sys, json, concurrent.futures, pathlib
def deck(seed):
    a=list(range(52));x=seed%2147483646+1
    for i in range(51,0,-1):
        m=i+1;lim=2147483646//m*m
        while True:
            x=x*48271%2147483647;u=x-1
            if u<lim:break
        j=u%m;a[i],a[j]=a[j],a[i]
    return a
def solve(args):
    kind,seed,cap=args
    a=deck(seed);t=[];h=tuple(range(7))
    for i in range(7):
        n=(i+1 if kind!="yukon" or i==0 else i+5)
        t.append(tuple(a[:n]));a=a[n:]
    start=(tuple(t),h,tuple(a),(),(0,0,0,0));parents={start:None};openq=[start]
    def alt(a,b):return a//13%2 != b//13%2
    for depth in range(180):
        nq=[]
        for old in openq:
            t,h,stock,waste,f=old
            def add(t,h,st,wa,f,act):
                q=(tuple(t),tuple(h),st,wa,tuple(f))
                if q in parents:return
                parents[q]=(old,act)
                # reward empty work spaces, revealed cards, and accessible aces
                score=5.1*sum(f)-12*sum(h)+sum(2.4 for p in t if not p)
                for p in t:
                    if p and p[-1]%13==f[p[-1]//13]:score+=2.8
                    for i in range(1,len(p)):
                        if p[i-1]%13==1+p[i]%13 and alt(p[i-1],p[i]):score+=.16
                score+=.000001*(hash(q)%10000)
                nq.append((score,q))
            if sum(f)==52:
                path=[]
                while parents[old] is not None:
                    old,act=parents[old];path.append(act)
                return kind,seed,list(reversed(path))
            if stock:
                n=min(len(stock),3 if kind=="draw3" else 1)
                add(t,h,stock[:-n],waste+stock[-n:][::-1],f,f"draw:stock:waste:{n}:-1")
            elif waste:
                add(t,h,waste[::-1],(),f,f"recycle:waste:stock:{len(waste)}:-1")
            for j,p in enumerate(t+(waste,)):
                if not p:continue
                src="t"+str(j) if j<7 else "waste"
                movable=[len(p)-1]
                if j<7:
                    for idx in range(len(p)-2,h[j]-1,-1):
                        if kind!="yukon" and not(p[idx]%13==p[idx+1]%13+1 and alt(p[idx],p[idx+1])):break
                        movable.append(idx)
                for idx in movable:
                    c=p[idx];r=c%13;n=len(p)-idx;tt=list(t);hh=list(h);ww=waste
                    if j<7:
                        tt[j]=p[:idx];hh[j]=min(h[j],max(0,idx-1))
                    else:ww=p[:idx]
                    if n==1 and f[c//13]==r:
                        ff=list(f);ff[c//13]+=1
                        add(tt,hh,stock,ww,ff,f"move:{src}:f{c//13}:1:{c}")
                    for k,d in enumerate(t):
                        if k==j:continue
                        if not d:
                            if r!=12 or (idx==0 and j<7):continue
                        elif not (d[-1]%13==r+1 and alt(d[-1],c)):continue
                        ts=tt[:];ts[k]=d+p[idx:]
                        add(ts,hh,stock,ww,f,f"move:{src}:t{k}:{n}:{c}")
        if not nq:break
        nq.sort(key=lambda i:i[0],reverse=True);openq=[q for _,q in nq[:cap]]
    return kind,seed,None
if __name__=="__main__":
    root=pathlib.Path(__file__).resolve().parents[3]
    target=root/".classic-search-intermediate.json"
    try:out=json.loads(target.read_text())
    except FileNotFoundError:out={k:[] for k in ("draw1","draw3","yukon")}
    jobs=[(k,i,24) for i in range(int(sys.argv[1]) if len(sys.argv)>1 else 48) for k in out]
    with concurrent.futures.ProcessPoolExecutor(max_workers=2) as ex:
        for k,seed,path in ex.map(solve,jobs):
            if path and not any(x["seed"]==seed for x in out[k]):
                out[k].append(dict(seed=seed,ids=path));target.write_text(json.dumps(out,separators=(",",":"))+"\n",encoding="utf-8")
                print(k,seed,len(path),flush=True)


    keys=["t"+str(i) for i in range(7)]+["f"+str(i) for i in range(4)]+["stock","waste"]
    encoded={}
    for k,rows in out.items():
        encoded[k]=[]
        for row in rows:
            packed=""
            for aid in row["ids"]:
                kind,src,dst,n,_=aid.split(":")
                packed+=chr(65+keys.index(src))+chr(65+keys.index(dst))+chr(65+int(n))
            encoded[k].append([row["seed"],packed])
    (root/"scripts/cards/classic/shuffle_bank.gd").write_text("extends RefCounted\n# Offline search, independent legal replay in tests/cards/classic/run.gd.\nconst ROWS="+json.dumps(encoded,separators=(",",":"))+"\n")
