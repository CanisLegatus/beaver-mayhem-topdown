#!/usr/bin/env python3
"""Pack explicit 5-angle character turnarounds into small runtime textures.
Input manifest: list of groups, each with keys, idle, optional stride_a and stride_b.
The artwork is not rotated or stretched. Connected components prevent clipping rows
that do not line up exactly with the nominal grid. One true sprite per cell required.
"""
import argparse,json,math
from pathlib import Path
import numpy as np
from scipy.ndimage import label,find_objects,binary_dilation
from PIL import Image
CELL=192; CONTENT=174

def split(path,rows):
    arr=np.array(Image.open(path).convert('RGBA'));h,w,_=arr.shape
    alpha=arr[:,:,3]; assert (alpha==0).mean()>.2, f'not transparent: {path}'
    labels,n=label(alpha>45); counts=np.bincount(labels.ravel()); objs=find_objects(labels)
    big=[(i+1,o) for i,o in enumerate(objs) if counts[i+1]>2000]
    assert len(big)==rows*5, f'{path}: {len(big)} substantial components, expected {rows*5}'
    result={}
    for i,o in big:
        y,x=o
        col=round((x.start+x.stop)/2/w*5-.5);row=round((y.start+y.stop)/2/h*rows-.5)
        assert 0<=col<5 and 0<=row<rows and (row,col) not in result,(path,row,col)
        # preserve the antialiased edge without including any adjacent cell.
        xs=slice(max(x.start-3,0),min(x.stop+3,w));ys=slice(max(y.start-3,0),min(y.stop+3,h))
        crop=arr[ys,xs].copy(); m=binary_dilation(labels[ys,xs]==i,iterations=3)
        crop[:,:,3]=np.where(m,crop[:,:,3],0)
        crop[crop[:,:,3]<4]=0
        im=Image.fromarray(crop,'RGBA'); result[row,col]=im
    return result

def run(manifest,destination):
    destination.mkdir(parents=True,exist_ok=True);records={}
    for group in manifest:
        keys=group['keys']
        if 'combined' in group:
            all_frames=split(group['combined'],len(keys)*3)
            poses=[{(row,c):all_frames[row*3+pose,c] for row in range(len(keys)) for c in range(5)} for pose in range(3)]
        else:
            poses=[split(group['idle'],len(keys))]
            if 'stride_a' in group and 'stride_b' in group:
                poses += [split(group['stride_a'],len(keys)),split(group['stride_b'],len(keys))]
        for row,key in enumerate(keys):
            frames=Image.new('RGBA',(5*CELL,len(poses)*CELL));heights=[]
            # use one common maximum extent per identity to preserve relative proportions.
            # Each sheet generation can slightly change zoom. Normalize uniformly by
            # a common height with enough room for the widest authored pose.
            widest_ratio=max(p[row,c].width/p[row,c].height for p in poses for c in range(5))
            target_height=CONTENT/max(1.,widest_ratio)
            for pose,art in enumerate(poses):
                for col in range(5):
                    im=art[row,col];scale=target_height/im.height
                    im=im.resize(tuple(max(1,round(v*scale)) for v in im.size),Image.Resampling.LANCZOS)
                    x=col*CELL+(CELL-im.width)//2;y=pose*CELL+(CELL-im.height)//2
                    frames.alpha_composite(im,(x,y));heights.append(im.height)
            filename=key.replace('/','__')+'.webp';frames.save(destination/filename,lossless=True,method=6)
            records[key]={'file':filename,'poses':len(poses),'extent':CONTENT,'height_range':[min(heights),max(heights)]}
    (destination/'manifest.json').write_text(json.dumps(records,indent=2,ensure_ascii=False)+'\n')
    print(f'{len(records)} identities; {sum(x["poses"]*5 for x in records.values())} authored frames')
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('manifest',type=Path);p.add_argument('destination',type=Path)
    a=p.parse_args();run(json.loads(a.manifest.read_text()),a.destination)
