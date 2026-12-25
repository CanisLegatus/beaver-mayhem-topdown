"""Author the reusable hand-folded guard-room dripper, in metres (glTF Y up)."""
import json
import math
import random
import struct
from pathlib import Path

N = 72
COLORS = {
    'Parchment outside': ((.82, .72, .53, 1), .92),
    'Parchment lining': ((.91, .82, .62, 1), .87),
    'Compressed folded lip': ((.98, .87, .66, 1), .78),
    'Warm kraft support': ((.87, .76, .56, 1), .83),
    'Roaster ink': ((.22, .102, .065, 1), .86),
    'Medium-roast grounds': ((.28, .126, .059, 1), .98),
    'Dark roast specks': ((.17, .062, .028, 1), .99),
    'Toasted roast specks': ((.43, .22, .107, 1), .97),
}
parts = {name: [] for name in COLORS}

def tri(m, a, b, c):
    parts[m].append((a, b, c))

def quad(m, a, b, c, d):
    tri(m, a, b, c)
    tri(m, a, c, d)

def ring(rad, y, depth, offset=0):
    out = []
    for i in range(N):
        a = i * math.tau / N
        pleat = (1 if i % 4 == 0 else -.78 if i % 4 == 2 else .06) * depth
        r = rad + pleat + .0007 * math.sin(3*a + .4)
        out.append(((r+offset)*math.cos(a), y + math.cos(2*a+.5)*.0008, (r+offset)*math.sin(a)*.87))
    return out

radii = [.010, .013, .021, .028, .032, .034, .035]
heights = [-.027, -.023, -.013, .001, .015, .034, .039]
depths = [.00055, .0008, .0014, .00185, .00225, .00205, .0007]
out = [ring(*r) for r in zip(radii, heights, depths)]
inside = [ring(r, y+.00046, d*.85, -.00062) for r,y,d in zip(radii,heights,depths)]
for n in range(N):
    k = (n+1) % N
    for j in range(len(radii)-1):
        a,b = out[j],out[j+1]
        quad('Parchment outside',a[n],b[n],b[k],a[k])
        a,b=inside[j],inside[j+1]
        quad('Parchment lining',a[n],a[k],b[k],b[n])
    quad('Compressed folded lip',out[-1][n],inside[-1][n],inside[-1][k],out[-1][k])
    tri('Parchment lining',(0,-.026,0),inside[0][k],inside[0][n])
    tri('Parchment outside',(0,-.028,0),out[0][n],out[0][k])
    # Heat-sealed crimp line beneath the cut edge.
    low=ring(.0336,.0365,.0004)[n]
    high=ring(.0340,.0374,.0004)[n]
    if n%4<2:
        low2=ring(.0336,.0365,.0004)[k]
        high2=ring(.0340,.0374,.0004)[k]
        quad('Parchment lining',low,high,high2,low2)

def strip(m, section, side, bottom_offset=.00055):
    # Die-cut folded ear: mounting seam, ridge, cup-rim saddle and outside hook.
    sections=[((side*x,y-bottom_offset,-z), (side*x,y-bottom_offset,z),
               (side*x,y,z),(side*x,y,-z)) for x,y,z in section]
    for a,b in zip(sections,sections[1:]):
        for n in range(4):
            k=(n+1)%4
            quad(m,a[n],a[k],b[k],b[n])
    for s in (sections[0],sections[-1]):
        quad(m,s[0],s[1],s[2],s[3])

for side in [-1,1]:
    strip('Warm kraft support', [
        (.023,.018,.014),(.030,.016,.018),(.033,.014,.017),
        (.040,.004,.014),(.044,.002,.013),(.048,.001,.012),
        (.051,-.002,.010),(.053,-.007,.0085),(.052,-.014,.0065),
    ], side)
    for dx,w in [(0,.00110),(.0024,.00075),(.0043,.0009)]:
        strip('Roaster ink',[(.034+dx,.013-dx*1.35,.0075),(.034+w+dx,.013-(w+dx)*1.35,.0075)],side,.00013)
    # A tactile pull-tab at both top seams, separate folded paper.
    strip('Warm kraft support',[(.030,.025,.013),(.035,.026,.008),(.039,.031,.006),(.0395,.036,.004)],side,.00037)

rng = random.Random(48465)
grounds = []
for r, y in ((.002,-.010),(.009,-.010),(.015,-.011),(.020,-.012)):
    grounds.append([(r*math.cos(i*math.tau/N),y+rng.uniform(-.0018,.0018),
                     r*.87*math.sin(i*math.tau/N)) for i in range(N)])
for n in range(N):
    k=(n+1)%N
    tri('Medium-roast grounds',(0,-.010,0),grounds[0][k],grounds[0][n])
    for a,b in zip(grounds,grounds[1:]):
        m=rng.choices(list(COLORS)[-3:],(8,3,2))[0]
        quad(m,a[n],a[k],b[k],b[n])
for n in range(270):
    a=rng.random()*math.tau;r=.019*math.sqrt(rng.random())
    x,z=r*math.cos(a),r*.87*math.sin(a)
    y=-.0105-r*.095+rng.uniform(-.0003,.0013)
    s=rng.uniform(.00028,.00073)
    m=rng.choices(list(COLORS)[-3:],(3,2,2))[0]
    h=(x+s*.21,y+s*.71,z+s*.16)
    a,b,c=(x-s,y,z-s*.51),(x+s,y,z-s*.44),(x+s*.15,y,z+s*.86)
    for v,w in ((a,b),(b,c),(c,a)):tri(m,v,w,h)

def norm(a,b,c):
    u=[b[i]-a[i] for i in range(3)]
    v=[c[i]-a[i] for i in range(3)]
    n=(u[1]*v[2]-u[2]*v[1],u[2]*v[0]-u[0]*v[2],u[0]*v[1]-u[1]*v[0])
    d=math.sqrt(sum(x*x for x in n)) or 1
    return tuple(x/d for x in n)

doc={'asset':{'version':'2.0','generator':'Guard Sculta / drip filter authoring'},
     'scene':0,'scenes':[{'nodes':[0]}],'nodes':[{'name':'HandFoldedDrip','mesh':0}],
     'meshes':[{'name':'PleatedParchmentAndGrounds','primitives':[]}],
     'materials':[],'accessors':[],'bufferViews':[]}
buf=bytearray()
def accessor(rows, bounds=False):
    offset=len(buf)
    for row in rows:buf.extend(struct.pack('<fff',*row))
    view=len(doc['bufferViews'])
    doc['bufferViews'].append({'buffer':0,'byteOffset':offset,'byteLength':len(buf)-offset,'target':34962})
    index=len(doc['accessors'])
    d={'bufferView':view,'componentType':5126,'count':len(rows),'type':'VEC3'}
    if bounds:
        d['min']=[min(r[i] for r in rows) for i in range(3)]
        d['max']=[max(r[i] for r in rows) for i in range(3)]
    doc['accessors'].append(d)
    return index
for m, (color, rough) in COLORS.items():
    vertices=[]; normals=[]
    for a,b,c in parts[m]:
        vertices.extend((a,b,c));normals.extend((norm(a,b,c),)*3)
    mat=len(doc['materials'])
    doc['materials'].append({'name':m,'doubleSided':True,'pbrMetallicRoughness':
                             {'baseColorFactor':color,'metallicFactor':0,'roughnessFactor':rough}})
    doc['meshes'][0]['primitives'].append({'attributes':{'POSITION':accessor(vertices, True),
                                                       'NORMAL':accessor(normals)},'material':mat})
doc['buffers']=[{'byteLength':len(buf)}]
j=json.dumps(doc,separators=(',',':')).encode()
j+=b' '*((-len(j))%4)
out_path=Path(__file__).resolve().parents[2]/'assets/jobs/guard/keeper-drip-filter.glb'
out_path.write_bytes(struct.pack('<4sIIII',b'glTF',2,28+len(j)+len(buf),len(j),0x4e4f534a)+j+
                     struct.pack('<II',len(buf),0x004e4942)+buf)
print(f'{out_path.name}: {sum(map(len,parts.values()))} triangles, {out_path.stat().st_size} bytes')
