#!/usr/bin/env python3
"""Trim and normalize real CC0 recordings; no synthesis or generated noise.
Public HQ previews named <key>.mp3 in a supplied directory. The source hashes,
license links and exact crop times are documented in guard/RECORDINGS.md.
"""
import argparse, hashlib, subprocess
from pathlib import Path
import numpy as np
from scipy.signal import butter,sosfilt
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'assets/audio/jobs/guard/foley'
SR=24000
SOURCES={
 'door_brev':('a723d8c6393d6c493e5ea9425855fec480446655551794daca65862e582281c9','Breviceps/457042'),
 'door_kobe':('2c637de58dc01d0cc37a079dc4f467917fca89c83edfc8e9c531303169700831','kobemano/745550'),
 'slam':('88d27c857f807525a65b38ec76c58df39e1f18dc1b4f0a571aa74960484807d2','soundofsong/647649'),
 'gate2':('90f3d53de26249afb827bd6c8e7c4d311534c618fcce98558caf7ff04ab9304e','FOSSarts/740099'),
 'gate3':('8e6df861cf7d7e9153474d095fb5c428237917389d367c4e887643a8d67923aa','jessestephens/46919'),
 'boots':('b9bab8b37789327cc40cf5b05068fc1ba7a21fc65dacdf94250ff7ab9b86ad1b','wolfmagpie/741230'),
 'sash2':('02e3abeba21add467c4d92cea43a08ea5725f5775b9a944bba678614f8118443','ValentinPetiteau/563548'),
 'door_new':('b8391cea473f4eb39a74dd2b01c5925ad6bda71fc24138953c896ef7542a4ec8','Sadiquecat/801839'),
 'gate_open':('483c599533fe90a73bb8fade603121fbf0892acdd2fd958c2a8e2afae58c3b1b','conleec/148630'),
}
# file, recording, start, end, peak. The short swing recordings precede
# the physical contact event (which plays a different dry impulse).
CUTS=[
 ('step_wood_1','boots',1.18,1.49,.62),('step_wood_2','boots',1.83,2.14,.52),
 ('step_wood_3','boots',2.47,2.78,.59),('step_wood_4','boots',3.17,3.48,.65),
 ('step_wood_5','boots',5.41,5.75,.56),('step_wood_6','boots',6.56,6.86,.59),
 ('front_open','door_brev',.07,.59,.65),('front_close_move','door_kobe',23.28,23.70,.47),
 ('front_latch','slam',.052,.65,.82),
 ('rear_open','door_new',5.44,5.97,.61),('rear_close_move','door_new',23.88,24.30,.42),
 ('rear_latch','door_brev',1.49,2.04,.78),
 ('window_open','sash2',24.20,24.73,.54),('window_close_move','sash2',26.95,27.28,.41),
 ('window_latch','sash2',37.04,37.40,.64),
 ('gate_open','gate3',.29,.58,.64),('gate_close_move','gate3',2.69,3.27,.52),
 ('gate_latch','gate3',3.29,3.81,.80),
 ('vehicle_open','gate_open',.59,.94,.62),('vehicle_close_move','gate2',2.14,2.63,.65),
 ('vehicle_latch','gate2',3.91,4.42,.84),
 ('cabinet_open','door_kobe',7.78,8.16,.46),('cabinet_close_move','door_kobe',27.03,27.27,.33),
 ('cabinet_latch','door_kobe',12.23,12.67,.53),
]
def main():
 parser=argparse.ArgumentParser(description=__doc__)
 parser.add_argument('source',type=Path);args=parser.parse_args()
 OUT.mkdir(parents=True,exist_ok=True)
 decoded={}
 for key,(digest,_) in SOURCES.items():
  p=args.source/(key+'.mp3')
  assert hashlib.sha256(p.read_bytes()).hexdigest()==digest,p
  decoded[key]=np.frombuffer(subprocess.check_output(['ffmpeg','-v','error','-i',str(p),'-f','f32le','-ac','1','-ar',str(SR),'pipe:']),dtype='<f4')
 for name,key,start,end,peak in CUTS:
  x=sosfilt(butter(2,[55,10000],btype='bandpass',fs=SR,output='sos'),decoded[key][round(start*SR):round(end*SR)])
  assert len(x)==round(end*SR)-round(start*SR)
  n0,n1=round(.004*SR),round(.035*SR)
  x[:n0]*=np.linspace(0,1,n0);x[-n1:]*=np.linspace(1,0,n1)
  x*=peak/np.max(np.abs(x))
  p=OUT/(name+'.ogg')
  subprocess.run(['ffmpeg','-v','error','-y','-fflags','+bitexact','-ar',str(SR),'-ac','1','-f','f32le','-i','pipe:','-map_metadata','-1','-c:a','libvorbis','-flags:a','+bitexact','-q:a','4',str(p)],input=x.astype('<f4').tobytes(),check=True)
  print(name,len(x)/SR,p.stat().st_size)
if __name__=='__main__':main()
