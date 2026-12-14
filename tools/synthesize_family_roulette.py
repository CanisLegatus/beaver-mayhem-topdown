import math, wave, struct, random
R=44100; TAU=math.tau
def strike(x,s,g,fac,m):
 for hz,a,d in m:
  f=hz*fac; n=round(s*R); a*=g
  for i in range(min(round(d*R*8),len(x)-n)):
   t=i/R
   x[n+i]+=a*min(t/.00027,1)*math.exp(-t/d)*math.sin(TAU*f*t)
def pcm(name,x,p):
 for i in range(min(220,len(x))): x[-1-i]*=i/220
 scale=p/max(map(abs,x))
 with wave.open(name+'.wav','wb') as w:
  w.setparams((1,2,R,0,'NONE','not compressed')); w.writeframes(struct.pack('<%dh'%len(x),*[round(v*32767*scale) for v in x]))
 print(name,len(x)/R,round(20*math.log10(p),2))
shell=[(52,1,.10),(81,.56,.11),(132,.41,.06),(247,.30,.043),(389,.28,.039),(771,.23,.028),(1127,.21,.023),(2371,.21,.015),(3442,.18,.011)]
gear=[(382,.22,.022),(697,.26,.016),(1205,.44,.012),(1870,.43,.008),(2417,.34,.007),(3529,.31,.005),(4861,.28,.004),(6399,.17,.002)]
bell=[(802,.2,.39),(1187,.48,.31),(1621,.13,.24),(2473,.32,.13),(3450,.11,.08),(4617,.09,.04)]
def part(name,d,p,events):
 x=[0.0]*int(d*R)
 for s,g,f,m in events:strike(x,s,g,f,m)
 pcm(name,x,p)
part('start',.49,.75,[(0,1,.85,shell),(.014,.68,1.04,gear),(.063,.48,1.09,shell),(.09,.58,.84,gear),(.142,.33,1.12,gear),(.172,.25,.985,gear),(.205,.21,1.1,gear)])
for i,f in enumerate((.9,1,1.13),1):
 part('tick_'+str(i),.091,.39,[(0,1,f,gear),(.011,.34,f*.91,gear),(.019,.28,f,shell)])
part('lock',1.22,.84,[(0,1.44,.78,shell),(.005,1.10,.92,gear),(.017,.84,1.13,shell),(.022,.88,1.04,gear),(.034,.98,1,bell),(.048,.48,1.48,gear),(.066,.38,1.23,gear),(.081,.24,1.52,gear),(.117,.18,1.33,gear)])
d=4.; x=[0.0]*int(d*R); phase=0.; phase2=0.
def speed(t):
 return (1-math.exp(-t/.52))*(1-.83*(max(0,(t-2.37)/1.63)**1.26))
for i in range(len(x)):
 t=i/R; v=speed(t)
 f=32+95*v
 phase+=TAU*f/R
 phase2+=TAU*(f*1.056+3)/R
 a=min(1,t/.09)*max(0,min(1,(4-t)/.048))
 pwm=math.sin(phase*6+.68*math.sin(phase))*.20+math.sin(phase*3+.46*math.sin(phase2))*.29
 chassis=(.32*math.sin(phase)+.19*math.sin(phase2)+.18*math.sin(phase*2)+.12*math.sin(phase*.5))
 rasp=math.sin(phase*12+.7*math.sin(phase*.83))*.095+math.sin(phase2*8.01)*.07
 x[i]=a*(.53+.47*v)*(pwm+chassis+rasp)*(.89+.08*math.sin(TAU*t*(7+3*v))+.03*math.sin(TAU*t*16.1))
t=.122; rng=random.Random(173)
while t<3.96:
 v=speed(t); t+=1/(10+39*v)*rng.uniform(.82,1.17)
 if t<3.96:
  strike(x,t,rng.uniform(.09,.22)*(v+.28),rng.uniform(.85,1.18),gear)
  if rng.random()<.30:strike(x,t+.003,.10,rng.uniform(.91,1.22),shell)
pcm('motor',x,.73)
