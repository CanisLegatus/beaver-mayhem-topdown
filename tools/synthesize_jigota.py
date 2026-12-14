"""Original seeded DSP; no external samples or third-party assets."""
import wave
from pathlib import Path
import numpy as np
S=44100
rng=np.random.default_rng(763781)
def tm(d):return np.arange(int(d*S))/S
def chir(t,f,g,d):return np.sin(2*np.pi*(f*t+(g-f)*t*t/(2*d)))
def band(t,lo,hi):
    n=len(t)
    f=np.fft.rfftfreq(n,1/S)
    x=np.fft.rfft(rng.normal(size=n))
    hi_filter=1/(1+(f/hi)**6)
    lo_filter=1-1/(1+(f/lo)**6)
    y=np.fft.irfft(x*hi_filter*lo_filter,n)
    return y/(np.std(y)+1e-8)
def env(t,atk,dec):return np.minimum(t/atk,1)*np.exp(-t/dec)
def place(x,y,at,g=1):
    i=round(at*S)
    z=min(len(y),len(x)-i)
    if z>0:x[i:i+z]+=g*y[:z]
def modal(t,modes,atk=.002):
    return sum(a*np.sin(2*np.pi*f*t+p)*env(t,atk,d) for f,a,d,p in modes)
def sound(name,x,db):
    n=min(len(x)//5,round(.055*S))
    x[-n:]*=.5+.5*np.cos(np.linspace(0,np.pi,n))
    x[:45]*=np.linspace(0,1,45)
    x=np.tanh(.94*x/(max(abs(x))+.00001))
    x*=10**(db/20)/max(abs(x))
    with wave.open(str(Path(__file__).parent/(name+'.wav')),'wb') as w:
        w.setparams((1,2,S,0,'NONE','not compressed'))
        w.writeframes((x*32767).astype('<i2').tobytes())
    print(name,len(x)/S,db,round(20*np.log10(np.std(x)),1))
def modes(*triples):return [(*q,rng.uniform(0,2*np.pi)) for q in triples]

t=tm(1.47)
x=np.exp(-((t-.43)/.23)**2)*(.19*band(t,150,4700)+.29*band(t,32,590)+.31*chir(t,33,119,1.02))
z=tm(.91)
place(x,modal(z,modes((46,.65,.26),(69,.40,.25),(101,.17,.22),(147,.13,.34),(239,.08,.19)))+.11*band(z,250,5600)*env(z,.002,.048),.57)
sound('entry',x,-3.0)

t=tm(.29)
x=chir(t,111,42,.29)*env(t,.004,.046)*.46+band(t,290,3000)*env(t,.002,.017)*.22
for a,g in ((.019,.34),(.041,.15),(.087,.11)):
    z=tm(.09)
    place(x,band(z,750,6500)*env(z,.002,.019),a,g)
sound('step',x,-20.0)

t=tm(.52)
x=band(t,260,8500)*np.exp(-((t-.14)/.082)**2)*.24
x+=chir(t,1250,335,.43)*np.exp(-((t-.17)/.084)**2)*.17
x+=band(t,38,580)*np.exp(-((t-.105)/.061)**2)*.19
sound('throw',x,-9.0)

t=tm(.95)
x=band(t,165,2800)*env(t,.021,.097)*.29+chir(t,248,52,.91)*env(t,.013,.11)*.19
for i in range(13):
    z=tm(.20); at=.032+i*.037+rng.uniform(0,.026)
    place(x,chir(z,rng.uniform(220,1000),rng.uniform(90,420),.18)*env(z,.003,.026),at,.16*np.exp(-i*.17))
sound('miss',x,-13.0)

t=tm(2.42)
p=np.minimum(t/2.1,1)
x=(.17*band(t,35,300)+.079*band(t,390,3100))*p**1.25
x+=(chir(t,40,130,2.1)*.23+chir(t,58,189,2.1)*.13)*p**1.9
for i in range(31):
    a=1.99*(i/32)**.70+rng.uniform(-.015,.035)
    z=tm(.17)
    y=modal(z,modes((rng.uniform(730,2000),.24,.018),(rng.uniform(180,390),.31,.019)))+.16*band(z,810,6900)*env(z,.002,.022)
    place(x,y[::-1],max(a,0),.43+.75*i/32)
x*=np.clip((2.13-t)/.11,0,1)
z=tm(.39)
place(x,chir(z,86,33,.28)*env(z,.003,.087)*.83+.18*band(z,32,2600)*env(z,.002,.059),2.02)
sound('rewind',x,-3.0)

t=tm(2.18)
# Bell has separated, slowly beating, deliberately inharmonic partials.
x=modal(t,modes((126,.33,.52),(249,.58,1.00),(301,.45,.83),(396,.42,.69),(510,.19,.53),
                  (625,.29,.58),(787,.14,.41),(1037,.12,.34),(1349,.07,.29),(1813,.054,.20),(2640,.021,.088)))
x+=.38*chir(t,75,31,.29)*env(t,.004,.128)+.09*band(t,320,6100)*env(t,.002,.026)
z=tm(1.36)
roar=(.50*chir(z,41,62,.80)+.28*chir(z,73,109,1.10)+.37*band(z,48,350))*(.74+.26*np.sin(2*np.pi*23*z))
roar*=env(z,.102,.41)
place(x,roar,.106,.55)
z=tm(.59)
swell=env(z,.061,.14)
scream=chir(z,627,810,.27)+.51*chir(z,1100,1390,.27)+.21*band(z,780,1800)
place(x,swell*scream*(.7+.3*np.sin(2*np.pi*18*z)),.32,.19)
for delay,g in ((.11,.12),(.23,.084),(.38,.063)):
    place(x,x.copy()*np.exp(-t/.56),delay,g)
sound('success',x,-2.0)
