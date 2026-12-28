#!/usr/bin/env python3
"""Edit genuine CC0/public-domain recordings, never synthesize audio."""
import argparse, hashlib, subprocess
from pathlib import Path
import numpy as np
from scipy.signal import butter,sosfilt
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'assets/audio/jobs/guard/foley'
SR=24000
SOURCES={
 'metalbox.mp3':'7092868b74e2219bd1e73cd16ecf4e2a48e01fc94a1b0f4c6c196eba5985b818',
 'phone_dial.mp3':'2407fab54e720adff6ffdb6f1ec35b81f086bac7dbb9cbbcaa082374ab2b32ca',
 'woodchair.ogg':'4593efa9c75a66a66771a5ea4c8b706940cd43d653923cd342de48755b50d54a',
 'breaker_big.mp3':'0f0b09b546ccc57ecdcb79e0e00ae6f2f29f7b5eb4a55c0300b8cd5b74b85bbc',
 'switch_big.mp3':'fa92881d360d0644c3225bb06df957bdd33e65276302aa8bc97111efd8204ce0',
 'thermostat.mp3':'a3f181296f458e5a25f251cfbe8572d414d3742e2213dba31220fbe0138a09f1',
 'drawer_big.mp3':'82222fe18c2edeef255c92edc3b2f3ff70423342ee1b8bd125e0c177252a5bd5',
 'phone_big.mp3':'9e59de456610e919cd9937e2380476b7d9a71b3c273ec23f25ce371d55c9c7c9',
 'bottle_big.mp3':'5bc27a12435e71b20a7e5b1c656d9e94aaa1cc56b3c5df686343a7ef2bbf285f',
}
CUTS=[
 ('repair_open','metalbox.mp3',.24,.45,.53),
 ('repair_close','metalbox.mp3',1.60,1.90,.64),
 ('chair_sit','woodchair.ogg',3.64,4.22,.63),
 ('chair_stand','woodchair.ogg',1.26,1.80,.53),
 ('breaker_1','breaker_big.mp3',.265,.49,.76),
 ('breaker_2','breaker_big.mp3',4.005,4.24,.75),
 ('breaker_3','breaker_big.mp3',9.345,9.58,.74),
 ('button_1','switch_big.mp3',.25,.44,.60),
 ('button_2','switch_big.mp3',1.25,1.42,.59),
 ('terminal_1','switch_big.mp3',.77,.97,.55),
 ('terminal_2','switch_big.mp3',2.33,2.52,.56),
 ('kettle_switch','thermostat.mp3',0.,.144,.57),
 ('drawer_open','drawer_big.mp3',.15,.67,.62),
 ('drawer_close_move','drawer_big.mp3',2.08,2.40,.48),
 ('drawer_contact','drawer_big.mp3',2.64,2.92,.70),
 ('phone_dial','phone_dial.mp3',4.50,5.02,.58),
 ('phone_hangup','phone_big.mp3',.11,.47,.70),
 # One physical bottle handling click after the pour, before recording ends.
 ('jug_move','bottle_big.mp3',2.5,2.79,.47),
 ('jug_set','bottle_big.mp3',1.0,1.20,.50),
]
def main():
 parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('source',type=Path);args=parser.parse_args()
 decoded={}
 for key,digest in SOURCES.items():
  p=args.source/key;assert hashlib.sha256(p.read_bytes()).hexdigest()==digest,p
  decoded[key]=np.frombuffer(subprocess.check_output(['ffmpeg','-v','error','-i',str(p),'-f','f32le','-ac','1','-ar',str(SR),'pipe:']),dtype='<f4')
 for name,key,start,end,peak in CUTS:
  x=sosfilt(butter(2,[55,10000],btype='bandpass',fs=SR,output='sos'),decoded[key][round(start*SR):round(end*SR)])
  x[:96]*=np.linspace(0,1,96);x[-480:]*=np.linspace(1,0,480)
  x*=peak/np.max(np.abs(x))
  p=OUT/(name+'.ogg')
  subprocess.run(['ffmpeg','-v','error','-y','-fflags','+bitexact','-ar',str(SR),'-ac','1','-f','f32le','-i','pipe:','-map_metadata','-1','-c:a','libvorbis','-flags:a','+bitexact','-q:a','4',str(p)],input=x.astype('<f4').tobytes(),check=True)
  print(name,len(x)/SR,p.stat().st_size)
if __name__=='__main__':main()
