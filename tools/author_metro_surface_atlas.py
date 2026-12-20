#!/usr/bin/env python3
"""Build original metro wall, floor, ceiling, and track textures (Pillow + NumPy).
Linear-periodic design, no external art, source values in sRGB. 4 tiles/atlas.
"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

N = 256
u,v = np.meshgrid(np.arange(N)/N,np.arange(N)/N)
tau = 2*np.pi
P = {
 "beaver": ("a16b3f","795134","60412e","675449","33291f","c48b51"),
 "redneck": ("aaa498","864336","52433d","625b4f","322a23","bb9467"),
 "spacex": ("8d9dab","a4b8c5","46596e","555f70","24343f","5edfdf"),
 "neutral": ("767968","7a825c","525c57","525748","303730","b5b69a"),
 "outcast": ("695766","504453","3c323f","443745","201b24","856744"),
}
def rgb(hex_): return np.array([int(hex_[i:i+2],16) for i in [0,2,4]], dtype=float)
def noise(seed,scale):
    rng=np.random.default_rng(seed)
    o=np.zeros_like(u)
    for i in range(25):
        a,b=rng.integers(1,scale+1,size=2)
        o+=np.sin(tau*(u*a+v*b)+rng.random()*tau)
    return o/10
def shade(hex_, value): return rgb(hex_)*value[...,None]
def mix(a,b,t): return a*(1-t[...,None])+b*t[...,None]
def lines(uc,vc,width):
    e=np.minimum(np.minimum(np.mod(uc,1),1-np.mod(uc,1)),np.minimum(np.mod(vc,1),1-np.mod(vc,1)))
    return np.clip(e/(width+.0001),0,1)
def mortar(uc,vc,width):
    s=lines(uc,vc,width)
    bevel=np.maximum(0,(1-abs(s-.74)*5))*np.sin(tau*(u+v)*2)*.10
    return s,bevel
def wood(seed, palette, count, stagger, ratio):
    light,_,_,_,dark,_=map(rgb,palette)
    row=np.floor(v*count); kk=np.floor((u*2+row*stagger)%2)
    knot=np.sin(tau*u*2+row*.7)*.105+np.sin(tau*u*5+row*.88)*.05
    flow=v*(63 if ratio==1 else 112)+.3*np.sin(tau*u*2)+knot
    grain=.18*np.sin(tau*flow)+.10*np.cos(tau*v*139+.91*np.sin(tau*u*3+row))
    strips=.95+.10*np.sin(row*13.9)+.07*np.cos(kk*8.01)+.37*grain+.21*noise(seed,12)
    return mix(np.broadcast_to(dark,(N,N,3)),light*strips[...,None]*ratio,lines(u*2+row*stagger,v*count,.042))
def stone(seed, base,dark, accent, nx,ny, stagger, diagonal=0.):
    y=v*ny; r=np.floor(y)
    x=u*nx+r*stagger+v*diagonal
    c=np.floor(x)%nx
    cut,bevel=mortar(x,y,.045)
    key=np.sin(c*4.5+r*9.811)*.115+np.cos(c*12.01+r*3.13)*.045
    mineral=noise(seed,10); pores=noise(seed+8,92)
    grain=.93+key+mineral*.19+pores*.13+bevel
    return mix(shade(dark,.95+.13*pores),shade(base,grain),cut)
def metal(seed, base, dark, accent, role):
    tray=stone(seed,base,dark,accent,4,4,0)
    x=np.mod(u*4,1);y=np.mod(v*4,1)
    if role==0:
        insignia=(np.abs(x-.16)<.023)&(np.abs(y-.18)<.085) | (np.abs(x-.843)<.023)&(np.abs(y-.832)<.085)
        brushed=.035*np.sin(tau*v*97)+.04*noise(seed+18,100)
        tray+=brushed[...,None]*35
        return mix(tray,shade(accent,.68+.13*noise(seed,12)),insignia*.83)
    stripe=((np.abs(y-.18)<.025)&(x>.06)&(x<.94)) | ((np.abs(y-.82)<.018)&(x>.06)&(x<.94))
    inset=(np.abs(x-.5)<.44)&(np.abs(y-.50)<.27)
    vent=(np.mod(x*12,1)<.25)&(np.abs(x-.5)<.36)&(np.abs(y-.5)<.11)
    tray=mix(tray,shade(dark,1.10+.17*noise(seed,100)),inset*.65+vent*.34)
    return mix(tray,shade(accent,.78+.17*noise(seed,23)),stripe*.76)
def glass_neutral(seed,palette,role):
    f,w,c,t,d,a=palette
    color=[f,w,c,t][role]
    til=stone(seed,color,d,a,6 if role==0 else 8,6 if role==0 else 7,.5 if role==1 else 0)
    ny=6 if role==0 else 7; nx=6 if role==0 else 8
    rr=np.floor(v*ny); kk=np.floor(u*nx+rr*(.5 if role==1 else 0))%nx
    rnd=np.mod(np.sin(kk*127.1+rr*311.7)*43758.54,1)
    off=(rnd<.16)
    dirty=.78+noise(seed+3,4)*.24+noise(seed+10,23)*.19
    water=.60+.37*np.clip(noise(seed+2,7)+.4,0,1.)
    crack=np.abs(np.mod((u*.71+v)*3+.068*np.sin(tau*v*19)+noise(seed+1,19)*.17,1)-.5)<.009
    rust=np.clip(noise(seed+12,7)-.16,0,1)*.52
    til=mix(til*dirty[...,None],shade(d,1.14+.26*noise(seed,27)),off*.90+(~off)*crack*.49)
    return mix(til*water[...,None],shade("984b30",.87+.28*noise(seed,30)),rust)
def jewels(seed,pal,role):
    f,w,c,t,d,a=pal
    if role==0:
        # Long slate tracks and a repeating brass inset rhombus—not a colour swap.
        uu=np.mod(u*4,1);vv=np.mod(v*4,1)
        ring=np.abs(np.abs(uu-.5)+np.abs(vv-.5)-.38)<.018
        edge=(np.abs(uu-.5)+np.abs(vv-.5)<.40)
        til=stone(seed,f,d,a,4,4,0)
        til=mix(til,shade(d,2.1+.36*noise(seed+9,13)),edge*.66)
        return mix(til,shade(a,1.05+.14*noise(seed,21)),ring*.8)
    til=stone(seed,w if role==1 else c,d,a,4,6,.5)
    uu=np.mod(u*2,1);vv=np.mod(v*2,1)
    ogive=np.abs(np.abs(uu-.5)-(.33-.19*vv**2))<.021
    crest=(np.abs(uu-.5)<.022)&(vv>.32)&(vv<.66)
    return mix(til,shade(a,.75+.20*noise(seed,12)),(ogive|crest)*(.5 if role==1 else .27))
def track(seed,pal,space):
    _,_,_,t,d,a=pal
    # Regularly drained slab or dark compact ballast, well below safety paint.
    if space:
        result=metal(seed,t,d,a,2)
        holes=((np.mod(u*48,1)-.5)**2+(np.mod(v*48,1)-.5)**2<.06)
        return mix(result,shade(d,.66+.11*noise(seed,12)),holes*.68)
    rng=np.random.default_rng(seed)
    pix=shade(t,.76+.34*noise(seed+9,16)+.27*noise(seed,103)+rng.random((N,N))*.19)
    im=Image.fromarray(np.uint8(np.clip(pix,0,255))); draw=ImageDraw.Draw(im)
    for _i in range(5100):
        x,y=rng.integers(0,N,2);size=int(rng.integers(1,5)); y2=int(rng.integers(1,size+1))
        value=float(rng.uniform(.49,1.48)); fill=tuple(np.uint8(np.clip(rgb(t)*value,0,255)))
        for dx in (-N,0,N):
            for dy in (-N,0,N):
                if 0<=x+dx+size and x+dx<N and 0<=y+dy+y2 and y+dy<N:
                    draw.polygon([(x+dx,y+dy+y2),(x+dx+1,y+dy),(x+dx+size,y+dy+1),(x+dx+size-1,y+dy+y2)],fill=fill)
    return np.array(im).astype(float)
def render(style,pal,role,seed):
    f,w,c,t,d,a=pal
    if role==3: return track(seed,pal,style=="spacex")
    if style=="beaver":
        return wood(seed,pal,[8,10,7][role],.5,[1.12,.91,.74][role])
    if style=="spacex":
        return metal(seed,[f,w,c][role],d,a,role)
    if style=="neutral":
        return glass_neutral(seed,pal,role)
    if style=="outcast":
        return jewels(seed,pal,role)
    # Different proportions and facing for mill town (terrazzo/brick/truss).
    if role==0:
        terrazzo=stone(seed,f,d,a,5,5,0.)
        fleck=np.clip(noise(seed+5,57)+.1,0,1)*.3
        return mix(terrazzo,shade(a,1.23+.46*noise(seed+11,21)),fleck)
    if role==1:
        return stone(seed,w,d,a,5,13,.5)
    return wood(seed,(c,w,c,t,d,a),10,.5,1.10)
def main():
    out=Path(__file__).resolve().parents[1]/"assets/metro/station_surfaces"
    out.mkdir(parents=True,exist_ok=True)
    for i,(style,pal) in enumerate(P.items()):
        atlas=np.concatenate([render(style,pal,j,37+i*21+j*9) for j in range(4)],1)
        file=out/(style+".png")
        Image.fromarray(np.uint8(np.clip(atlas,0,255))).save(file,optimize=True)
        print(style,file.stat().st_size)
if __name__=="__main__": main()
