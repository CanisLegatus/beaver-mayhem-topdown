import math, wave, struct, random
R=44100
def make(name,duration,events,peak):
 out=[0.0]*int(R*duration)
 for start,gain,modes in events:
  n=int(start*R)
  for i in range(len(out)-n):
   t=i/R
   out[n+i]+=gain*min(t/.00045,1)*sum(a*math.exp(-t/d)*math.sin(math.tau*f*t+p) for f,a,d,p in modes)
 fade=int(.014*R)
 for i in range(fade):out[-1-i]*=i/fade
 mx=max(map(abs,out))
 p=[int(x*peak/mx*32767) for x in out]
 with wave.open(name+'.wav','wb') as w:
  w.setparams((1,2,R,0,'NONE','not compressed')); w.writeframes(struct.pack('<%dh'%len(p),*p))
 print(name,duration,round(20*math.log10(max(map(abs,p))/32767),2))
def modes(fac, specs, seed):
 rng=random.Random(seed)
 return [(f*fac,a,d,rng.uniform(-.45,.45)) for f,a,d in specs]
frame=[(68,1,.065),(104,.65,.045),(172,.42,.048),(268,.30,.043),(476,.31,.023),(788,.25,.022),(1344,.20,.014),(2741,.16,.012),(4107,.11,.008)]
tooth=[(284,.26,.011),(491,.32,.015),(704,.28,.013),(1163,.39,.010),(1722,.35,.011),(2386,.32,.007),(3861,.24,.004),(5230,.11,.004)]
bell=[(805,.19,.30),(1168,.37,.31),(1569,.17,.19),(2281,.14,.12),(2947,.10,.08),(4112,.08,.04)]
make('start',.51,[(0,1.0,modes(.87,frame,10)),(.031,.45,modes(1.05,tooth,11)),(.097,.6,modes(1.02,frame,12)),(.146,.36,modes(.95,tooth,13)),(.182,.24,modes(1.07,tooth,14)),(.212,.2,modes(.99,tooth,15)),(.241,.14,modes(1.1,tooth,16))],.78)
for i,f in enumerate((.92,1,1.12),1):
 make('tick_'+str(i),.085,[(0,1,modes(f,tooth,i)),(.009+i*.002,.24,modes(f*.91,tooth,20+i))],(.39,.36,.33)[i-1])
make('lock',.98,[(0,1,modes(.90,frame,44)),(.016,.68,modes(1.07,tooth,45)),(.037,.87,modes(1,bell,46)),(.067,.16,modes(.97,frame,47))],.81)
