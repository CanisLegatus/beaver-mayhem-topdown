#!/usr/bin/env python3
"""Offline, deterministic mix of the licensed sources in assets/audio/*/credits.

Supply original jp-original.ogg and the numbered public HQ previews.
Requires NumPy, SciPy and FFmpeg; the game ships only small, encoded OGG files.
"""
from pathlib import Path
import subprocess as sp
import sys
import numpy as np
from scipy import signal

ROOT = Path(__file__).resolve().parents[1] / 'assets' / 'audio'
SRC = Path(sys.argv[1])
RATE = 32000


def decode(path, start, duration, channels=1, rate=RATE):
    command = ['ffmpeg', '-v', 'error', '-ss', str(start), '-i', str(path), '-t',
               str(duration), '-ac', str(channels), '-ar', str(rate), '-f', 'f32le', '-']
    return np.frombuffer(sp.check_output(command), dtype='<f4').reshape(-1,channels).copy()


def band(x, lo, hi, rate=RATE):
    return signal.sosfilt(signal.butter(2, [lo, hi], btype='bandpass', fs=rate,
                                       output='sos'), x, axis=0)


def vol(x, rms, peak):
    return x * min(10**(peak/20)/max(1e-10, np.max(np.abs(x))),
                   10**(rms/20)/max(1e-10, np.sqrt(np.mean(x*x))))


def loop(x, width, rate=RATE, correlated=False):
    n = round(width*rate)
    assert len(x)>n*3
    a = np.linspace(0, .5*np.pi, n)[:,None]
    outgoing, incoming = (np.cos(a)**2,np.sin(a)**2) if correlated else (np.cos(a),np.sin(a))
    return np.concatenate([x[n:-n], x[-n:]*outgoing+x[:n]*incoming])


def write(path, x, artist, source, license_uri, title, rate=RATE, quality=3):
    sp.run(['ffmpeg','-hide_banner','-loglevel','error','-y','-f','f32le','-ar',str(rate),
            '-ac',str(x.shape[1]),'-i','-','-c:a','libvorbis','-q:a',str(quality),
            '-metadata',f'ARTIST={artist}','-metadata',f'TITLE={title}',
            '-metadata',f'SOURCE={source}','-metadata',f'LICENSE={license_uri}',
            '-metadata','COMMENT=Edited for Beaver Mayhem; see included source credits.',
            str(ROOT/path)], input=x.astype('<f4').tobytes(), check=True)


BY4='https://creativecommons.org/licenses/by/4.0/'
CC0='https://creativecommons.org/publicdomain/zero/1.0/'

# One complete verse/chorus, opening on the first Japanese vocal phrase.
x=decode(SRC/'jp-original.ogg', 25.56,116.90,2,36000)
x=vol(loop(x,.42,36000,True),-13.0,-1.7)
write('music/menu_jp.ogg',x,'Anonymous','https://commons.wikimedia.org/wiki/File:Jp_themesong_2.ogg',
      'https://creativecommons.org/licenses/by/3.0/','/jp/ Themesong 2 (menu edit)',36000,3)


# Downtown outskirts street tone. Full-source versions prefer 43 seconds.
# Loop fades overlap independently in either half to avoid an audible ticking seam.
for key, sample, start, title in (
    ('day','667048',1.40,'City outskirts, Clayton, New Mexico'),
    ('night','668557',.48,'Small city ambience at night, Santa Elena')):
    source=SRC/f'{sample}-long.mp3'
    data=decode(source,start,46.0,2,24000)
    if len(data)<24000*46:
        raise ValueError(f'Complete 46-second excerpt required from {source}')
    data=band(data,85,4700,24000)
    data=vol(loop(data,min(1.7,len(data)/24000/5),24000),-18.,-3.8)
    write(f'street/horizon_{key}.ogg',data,'felix.blume',
          f'https://freesound.org/people/felix.blume/sounds/{sample}/',CC0,title+' (loop)',24000,2)


# A real rolling/friction source plus a second archive recording's scrape
# and arrester knock. Peaks kept below -3 dBFS *before* the runtime mix.
span=4.12
n=round(span*RATE)
t=np.arange(n)/RATE
b=decode(ROOT/'metro/brake.ogg',.12,span)
yle=decode(SRC/'342892.mp3',4.98,5.15)[:n]
base=band(b,70,2800)[:,0]
abrasion=band(yle,620,4700)[:,0]
low=band(yle,72,920)[:,0]
pressure=np.interp(t,[0.,.20,.8,1.52,2.24,2.91,3.55,3.90,span],
                      [0.,.4,.75,1.,.79,.92,.3,.06,0.])
# A real short metallic hit positioned just before the halt. Emphasize the
# leading contact without brick-wall saturation; a short room tail follows it.
burst=band(decode(SRC/'342892.mp3',3.08,.82),250,6200)[:,0]
u=np.arange(len(burst))/RATE
burst*=np.minimum(1.,u/.014)*np.exp(-u*5.2)*np.minimum(1.,(len(u)-1-np.arange(len(u)))/860.)
clang=np.zeros(n)
for at,gain in ((2.78,1.2),(3.10,.88),(3.38,.49)):
    j=round(at*RATE)
    length=min(n-j,len(burst))
    clang[j:j+length]+=burst[:length]*gain
edit=np.tanh(2.15*(base*.80+low*.47+abrasion*.92)*pressure+1.35*clang)*.83
edit*=np.minimum(1.,t/.075)*np.minimum(1.,(span-t)/.16)
write('metro/brake_metal.ogg',vol(edit[:,None],-12.5,-3.15),'Work With Sounds / La Fonderie; YleArkisto',
      'https://commons.wikimedia.org/wiki/File:WWS_Metro.ogg ; https://freesound.org/people/YleArkisto/sounds/342892/',
      BY4,'Rail friction and metal arrester (edited)')


# Background wall air uses different recorded information from cabin
# blower. These are dry layers; moving train positioning/levels are runtime.
for leaf, source_name, artist, original_uri, lo, hi, rms in (
 ('tunnel_air_loop','rolling_loop.ogg','PascalHD',
  'https://commons.wikimedia.org/wiki/File:TTC_Subway_Line_1_Ambience_-_Museum_to_Union_(Freesound).ogg',180,1900,-18.0),
 ('cabin_air_loop','escalator_loop.ogg','Work With Sounds / La Fonderie',
  'https://commons.wikimedia.org/wiki/File:WWS_Escalator.ogg',72,510,-20.4)):
    data=decode(ROOT/f'metro/{source_name}',0.,29.)
    shaped=loop(band(data,lo,hi),1.2)
    write(f'metro/{leaf}.ogg',vol(shaped,rms,-5.),artist,original_uri,BY4,leaf.replace('_',' '))


# Fictional SpaceX train traction. Round PWM-like harmonics, little switching
# chatter, with real Tokyo rolling stock atmosphere supplied separately in mix.
# Integer cycles in the power loop yield an exact seamless join.
s=np.arange(12*RATE)/RATE
vib=.065*np.sin(2*np.pi*s/6.)+.02*np.sin(2*np.pi*s/3.)
eq=np.sin(2*np.pi*s*133.+vib)*.20+np.sin(2*np.pi*s*266.+2*vib)*.13
eq+=np.sin(2*np.pi*s*399.+.8+3*vib)*.04+np.sin(2*np.pi*s*66.)*.047
eq*=.92+.08*np.sin(s*2*np.pi*.25)
write('metro/electric_power_loop.ogg',vol(eq[:,None],-17.5,-5.5),'Beaver Mayhem audio',
      'Original procedural traction; no external source',CC0,'Soft electric traction motor')
s=np.arange(round(span*RATE))/RATE
f=212.-138.*np.clip(s/(span-.2),0.,1.)**.70
phase=np.cumsum(f)*(2*np.pi/RATE)
env=np.minimum(1.,s/.23)**1.5*np.maximum(0.,1.-s/span)**.68
regen=(np.sin(phase)*.73+np.sin(2*phase+.20)*.20+np.sin(3*phase+.21)*.05)*env
write('metro/electric_brake.ogg',vol(regen[:,None],-19.,-8.5),'Beaver Mayhem audio',
      'Original procedural regenerative braking; no external source',CC0,'Soft regenerative braking')


# Loose old bodywork responds to uneven rails. Fixed irregular spacing and
# several different extracts avoid a synthetic machine-gun repetition.
rattle_t=np.arange(RATE*14)/RATE
rattle=np.zeros_like(rattle_t)
for i,(when,part,gain) in enumerate(((.30,1.10,.85),(.91,2.38,.54),(1.54,3.55,.76),
 (2.31,7.56,1.),(3.76,4.52,.62),(4.18,1.68,.78),(5.31,3.32,1.1),(5.87,7.84,.49),
 (6.98,5.18,.79),(7.92,1.85,.58),(8.22,6.11,.94),(9.53,7.69,1.1),(10.80,3.66,.49),
 (11.26,2.18,.79),(12.47,6.68,.96),(13.21,4.37,.74))):
    source=band(decode(SRC/'342892.mp3',part,.78),250,2940)[:,0]
    u=np.arange(len(source))/RATE
    hit=np.tanh(source*8.0)*np.minimum(1.,u/.017)*np.exp(-u*(3.3+i%3*.6))
    hit*=np.minimum(1.,(len(u)-1-np.arange(len(u)))/980.)
    first=round(when*RATE);length=min(len(hit),len(rattle)-first)
    rattle[first:first+length]+=hit[:length]*gain
rattle*=np.minimum(1.,rattle_t/.09)*np.minimum(1.,(14.-rattle_t)/.16)
write('metro/body_rattle_loop.ogg',vol(rattle[:,None],-14.8,-3.9),'YleArkisto',
      'https://freesound.org/people/YleArkisto/sounds/342892/',BY4,'Loose carriage body joints (edited)')
