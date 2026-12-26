"""Original seeded material maps for the guard booth. Run from repository root.
No external imagery. Albedo contains coating, chips and discoloration, not lighting.
"""
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import gaussian_filter,map_coordinates
ROOT=Path("assets/jobs/guard/supply")
SOURCE=Path("tools/guard_sculta/rear_yard_source")
SOURCE.mkdir(parents=True,exist_ok=True)
N=768

def noise(rng,scale,n=N):
    coarse=rng.random((scale,scale)).astype('float32')
    axis=np.arange(n,dtype='float32')*scale/n
    yy,xx=np.meshgrid(axis,axis,indexing='ij')
    return map_coordinates(coarse,[yy,xx],order=3,mode='grid-wrap')
def fbm(rng):
    return sum(noise(rng,s)*w for s,w in [(4,.42),(12,.27),(36,.17),(88,.10),(240,.04)])
def store(name,col,h,rough,strength):
    root=SOURCE if name in ['rear_brick','rear_concrete'] else ROOT
    h=h.astype('float32');dy,dx=np.gradient(h)
    normal=np.stack([-dx*strength,dy*strength,np.ones_like(h)],-1)
    normal/=np.maximum(np.linalg.norm(normal,axis=-1,keepdims=True),1e-6)
    Image.fromarray(np.uint8(np.clip(col,0,255)),'RGB').save(root/(name+'_color.png'),optimize=True)
    Image.fromarray(np.uint8((normal*.5+.5)*255),'RGB').save(root/(name+'_normal.png'),optimize=True)
    Image.fromarray(np.uint8(np.clip(rough*255,0,255)),'L').save(root/(name+'_rough.png'),optimize=True)
def painted(name,base,seed,wear):
    r=np.random.default_rng(seed);a=fbm(r);b=fbm(r);fine=noise(r,240)-.5
    # Sparse old paint flakes, broad faded coating, high-frequency pores.
    chip_field=noise(r,21)*.48+noise(r,69)*.33+noise(r,8)*.19
    chip=(chip_field>wear)
    chip=gaussian_filter(chip.astype(float),.5)
    y,x=np.mgrid[:N,:N];grain=(np.sin(x*2*np.pi*17/N+np.sin(y*2*np.pi*2/N)*.73+noise(r,27)*4.5)*.38+np.sin(x*2*np.pi*5/N+noise(r,13)*2.8)*.23+(noise(r,130)-.5)*.34)
    wood=np.array([139,105,66])+ grain[...,None]*np.array([22,17,14])
    paint=np.array(base)+(a-.5)[...,None]*24+(b-.5)[...,None]*13+fine[...,None]*7
    scratches=Image.new("L",(N,N));d=ImageDraw.Draw(scratches)
    for i in range(110):
        ox,oy=r.integers(10,N-12,2)
        ln=int(r.integers(5,45))
        pts=[(int(ox+j*.16+r.normal(0,.35)),int(oy+j)) for j in range(ln)]
        d.line(pts,fill=int(r.integers(35,145)),width=1)
    scratches=np.asarray(scratches).astype(float)/255
    chip=np.maximum(chip,scratches*.4)
    col=paint*(1-chip[...,None])+wood*chip[...,None]
    rough=.63+(a-.5)*.11+chip*.24
    height=(a-.5)*.035+fine*.006-chip*.023
    store(name,col,height,rough,5.5)
def masonry(name,base,mortar,seed,brick):
    r=np.random.default_rng(seed);f=fbm(r);micro=noise(r,280)-.5
    if brick:
        y,x=np.mgrid[:N,:N];bw=128;bh=64
        row=np.floor(y/bh);xx=(x+(row%2)*bw*.5)%bw;yy=y%bh
        edge=np.minimum.reduce([xx,bw-xx,yy,bh-yy])+(noise(r,120)-.5)*3
        mask=np.clip((edge-2.7)/2.8,0,1)
        rand=r.uniform(-18,20,(12,7)); ix=np.minimum(6,np.floor((x+(row%2)*bw*.5)/bw).astype(int))
        variation=rand[row.astype(int),ix]
        col=(np.array(base)+ (variation+(f-.5)*38+micro*15)[...,None])*mask[...,None]+(np.array(mortar)+(f-.5)[...,None]*22)*(1-mask[...,None]);h=.10*mask+(f-.5)*.025+micro*.014
    else:
        mask=np.zeros_like(f);col=np.array(base)+(f-.5)[...,None]*45+micro[...,None]*16;h=(f-.5)*.07+micro*.016
    rough=.86+(f-.5)*.14;store(name,col,h,rough,7)
painted('rear_door_paint',(100,111,91),45,.71)
painted('rear_cabinet_paint',(122,128,105),82,.735)
masonry('rear_brick',(127,82,61),(153,139,112),101,True)
masonry('rear_concrete',(127,121,106),(0,0,0),303,False)
