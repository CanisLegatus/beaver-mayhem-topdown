"""Last Vigil underground ossuary; bespoke rib vaults, votive ticket office, shrine/equipment.
All coordinates in metres. Only original cuts, lofts and sweeps exported through the strict Sculta kernel."""
from math import sin,cos,pi,sqrt
class Frame:
    def __init__(self,k,x,y,z,nx=0,nz=1):self.k,self.x,self.y,self.z,self.nx,self.nz=k,x,y,z,nx,nz
    def p(self,u,v,d=0):return (self.x+self.nz*u+self.nx*d,self.y+v,self.z-self.nx*u+self.nz*d)
    def sub(self,u,v,d=0):return Frame(self.k,*self.p(u,v,d),self.nx,self.nz)
    def sh(self,n,rows,mat,th=.032):self.k.sheet(n,[[self.p(*p) for p in row] for row in rows],mat,th)
    def tube(self,n,p,m,r):self.k.rod(n,[self.p(*a) for a in p],m,r)
    def jar(self,n,u,v,d,pr,m,sc=1,sides=8):
        self.k.vessel(n,*self.p(u,v,d),[(a*sc,b*sc) for a,b in pr],m,sides=sides)
    def panel(self,n,u,v,w,h,d,m,cut=.09):
        hw=w*.5;hh=h*.5;r=min(cut,.44*hw,.44*hh)
        self.sh(n,[[ (x,v-hh+off,d),(x,v+hh-off,d)] for x,off in [(u-hw,r),(u-hw+r,0),(u+hw-r,0),(u+hw,r)]],m,.028)
    def cornice(self,n,w,profile,m,th=.026):
        self.sh(n,[[(t*w/2,v,d) for v,d in profile] for t in (-1,1)],m,th)
    def stone(self,n,sections,m):
        # Horizontal cross-sections; clipped corners at the jamb/temple rather than faceted cones on boxes.
        shape=[(-.82,1),(.64,1),(1,.58),(1,-.60),(.71,-1),(-.72,-1),(-1,-.69),(-1,.58)]
        q=[]
        for height,cx,cd,wx,deep in sections:
            row=[self.k.pos(self.p(cx+wx*x,height,cd+deep*z)) for x,z in shape]
            q.append((row[0][2],[(p[0],p[1]) for p in row]))
        self.k.emit(n,'loft('+self.k.fmt(q)+')',m)

def pointed(t):
    # Equilateral lancet, intersection of two arcs; finite tangent at apex, unlike a semicircle.
    return sqrt(max(0,1.44-(abs(t)+.20)**2))/sqrt(1.40)
def arch(f,w,sill,h,base,d,mat='face',sz=.13):
    spring=sill+h*.48;r=h*.52
    def path(t,w,spring,r):return (w*t,spring+r*pointed(t))
    # Make the openings genuine: no fill under the arch, return/wall/panel is separate.
    for s in (-1,1):
        for flavor,offset,d1,d2,th in [('hood_mould',0,d+.11,d+.20,.049),('chamfered_arch',sz*.64,d+.08,d+.12,.035),('soffit_band',sz*1.17,d+.03,d+.07,.030)]:
            W=w-offset;rise=r*(1-offset/max(w,.16)*.42)
            # Voussoir facets have a deliberately visible change in section, a real archivolt or shaft.
            nodes=[(s*W,sill),(s*W,spring-(spring-sill)*.33),(s*W,spring)]
            nodes+= [(s*W*t,spring+rise*pointed(t)) for t in (.985,.94,.85,.72,.56,.40,.22,0)]
            rows=[]
            for j,(x,y) in enumerate(nodes):
                a=nodes[max(0,j-1)];b=nodes[min(len(nodes)-1,j+1)]
                dx,dy=b[0]-a[0],b[1]-a[1];l=sqrt(dx*dx+dy*dy);cx=s*dy/l;cy=-s*dx/l
                sw=sz*.40 if flavor=='hood_mould' else sz*.22
                rows.append([(x-cx*sw,y-cy*sw,d1),(x,y,d2),(x+cx*sw,y+cy*sw,d1)])
            f.sh(flavor,rows,mat if flavor!='soffit_band' else 'iron',min(th,sz*.2,h*.021))
        f.sub(s*w,sill).stone('crocket_base',[(0,0,d,.12,.12),(.08,0,d,.135,.13),(.13,0,d,.10,.10),(.24,0,d,.083,.085)],mat)
        f.sub(s*w,spring-.09).stone('impost',[(0,0,d,.085,.09),(.035,0,d,.124,.12),(.095,0,d,.139,.133),(.118,0,d,.105,.113)],'brass')
def lancet(f,w,h,d,m):
    points=[-.99,-.92,-.71,-.40,0,.40,.71,.92,.99]
    f.sh('leaded_lancet_infill',[[(w*t,.02,d),(w*t,h*.48+h*.51*pointed(t),d)] for t in points],m,.023)
def candle(f,u,v,d,sc=.9,seed=0):
    # Refilled wax tapers distort with pooled wax; flame shape bends and is not spherical.
    f.jar('votive_saucer',u,v,d,[(0,.045),(.015,.083),(.034,.083),(.044,.067)],'brass',sc)
    H=.139+.040*sin(seed*4.77)
    f.jar('burning_tallow',u,v+.031*sc,d,[(0,.046),(.029,.049),(H*.61,.038),(H*.86,.039),(H,.033)],'sign',sc)
    g=f.sub(u,v+(.031+H)*sc,d)
    g.stone('leaning_flame',[(.001,0,0,.011*sc,.012*sc),(.024*sc,.003,0,.018*sc,.017*sc),(.046*sc,.001,0,.012*sc,.011*sc),(.084*sc,.011*sc,0,.003*sc,.003*sc)],'glow')
def skull(f,sc=1):
    # Orbital cavities are true open loops in front of recessed dark bone, not black dots stuck onto a ball.
    def part(n,sections,m):f.stone(n,[(a*sc,b*sc,c*sc,d*sc,e*sc) for a,b,c,d,e in sections],m)
    part('cranial_vault',[(.12,0,-.040,.135,.087),(.23,0,-.058,.214,.127),(.33,0,-.052,.233,.158),(.412,-.004,-.074,.190,.141),(.467,-.008,-.076,.105,.097),(.478,-.011,-.078,.031,.041)],'face')
    part('alveolar_maxilla',[(.023,0,.046,.091,.050),(.079,0,.049,.125,.061),(.13,0,.053,.138,.059),(.164,0,.045,.099,.047)],'face')
    part('jawbone',[(0,0,.018,.106,.066),(.021,0,.027,.123,.07),(.045,0,.026,.13,.06)],'sign')
    for s in (-1,1):
        # Longitudinal orbital ring squash and heavy brow. Rear surface tucked behind at d=-.015.
        rings=[(.032,.237,.129),(.086,.257,.152),(.155,.254,.133),(.202,.222,.102),(.172,.168,.117),(.098,.147,.138),(.057,.158,.146),(.032,.197,.158),(.032,.237,.129)]
        inner=[(.052,.230,.137),(.095,.238,.148),(.146,.236,.13),(.172,.216,.122),(.153,.184,.128),(.102,.17,.138),(.079,.174,.148),(.061,.201,.153),(.052,.230,.137)]
        for a,b in [(0,4),(4,8)]:
            f.sh('orbital_rim', [[(s*rings[q][0]*sc,rings[q][1]*sc,rings[q][2]*sc),(s*inner[q][0]*sc,inner[q][1]*sc,inner[q][2]*sc)] for q in range(a,b+1)],'face',.023*sc)
        f.sh('socket_recess',[[(s*x*sc,.168*sc,.089*sc),(s*x*sc,(.22+.017*cos(x*36))*sc,.093*sc)] for x in (.065,.095,.127,.159)],'dark',.009*sc)
        part('zygomatic_arch',[(.063,s*.155,.008,.022,.035),(.11,s*.164,.040,.026,.040),(.161,s*.177,.065,.037,.046),(.194,s*.185,.061,.031,.047)],'face')
    part('nasal_bridge',[(.12,0,.111,.020,.023),(.153,0,.124,.016,.024),(.21,0,.124,.034,.033),(.25,0,.093,.037,.027)],'sign')
    for i in range(-2,3):
        part('incisor',[(.035+.003*abs(i),i*.035,.105,.011,.012),(.053,i*.035,.108,.014,.014),(.074,i*.033,.099,.015,.013)],'sign')
def book(f,w=.73,opened=True):
    # Text-block meshes, cover and bronze beveled fore-edge; two asymmetrical stitched signatures.
    for s in (-1,1):
        f.sh('calfskin_binding',[[(s*u*w,h,d) for d in (-.22,.18)] for u,h in [(.012,.035),(.20,.072),(.43,.066),(.52,.037)]],'cloth',.027)
        f.sh('vellum_leaves',[[(s*u*w,h,d) for d in (-.197,.157)] for u,h in [(.018,.056),(.13,.103),(.34,.096),(.47,.066)]],'sign',.025)
        for j in range(3):
            f.sh('inked_rubric', [[(s*.108*w,.108,-.123+j*.101),(s*.108*w,.108,-.11+j*.101)],[(s*.35*w,.103,-.123+j*.101),(s*.35*w,.103,-.11+j*.101)]],'brass' if j==0 else 'iron',.007)
def lectern(f):
    f.stone('lectern_foot',[(.01,0,0,.30,.23),(.07,0,0,.31,.25),(.13,0,0,.22,.16),(.18,0,0,.15,.13)],'face')
    f.stone('carved_lectern_shank',[(.16,0,0,.15,.11),(.27,.012,0,.084,.085),(.63,-.007,0,.068,.073),(.78,0,0,.125,.096),(.85,0,0,.24,.135)],'wood')
    f.cornice('lectern_folio_cradle',.81,[(.84,-.23),(.9,-.22),(.94,-.12),(.88,.19),(.9,.22)],'wood',.024)
    book(f.sub(0,.914,-.014))
def apse(f):
    # A complete funerary wall bay: triptych of leaded stone, recumbent effigy and funerary brass record.
    f.sub(0,1.50).panel('apse_recess_shadow',0,0,4.27,2.88,.045,'iron',.21)
    for u,w,h,foot in [(-1.40,.56,1.88,.49),(0,.73,2.56,.35),(1.40,.56,1.88,.49)]:
        ff=f.sub(u,foot,.08);lancet(ff,w,h,.025,'glass')
        arch(ff,w,0,h,0,.12)
        # Lead tracery gathered into one true pointed canopy; toned glass insets alternate.
        for s in (-1,1):
            ff.sh('lead_tracery',[[ (s*a*w,y*h,.103),(s*a*w+.023,y*h,.103)] for a,y in [(.57,.06),(.56,.49),(.41,.70),(0,.87)]],'brass',.011)
        if abs(u)>1:ff.sub(0,h*.36,.16).jar('reliquary_urn',0,0,0,[(0,.12),(.09,.15),(.20,.13),(.27,.085),(.32,.11),(.37,.15),(.40,.052)],'brass',.87)
    f.stone('sarcophagus_plinth',[(.015,0,.31,1.48,.28),(.12,0,.32,1.52,.31),(.20,0,.32,1.38,.26),(.44,0,.32,1.32,.25),(.52,0,.32,1.47,.31),(.59,0,.32,1.41,.30)],'face')
    # Draped effigy: real shoulders to feet changing silhouette, gravity pleats, raised hood.
    rows=[]
    for u,w,h in [(-1.12,.10,.04),(-1.00,.20,.09),(-.80,.24,.13),(-.47,.205,.16),(-.13,.185,.16),(.20,.24,.20),(.47,.25,.23),(.65,.17,.20),(.73,.09,.11)]:
        rows.append([(u,.62+h*(1-a*a)+.026*sin(a*8+u*4),.33+w*a) for a in [-1,-.76,-.49,-.22,0,.24,.49,.76,1]])
    f.sh('recumbent_burial_shroud',rows,'cloth',.038)
    skull(f.sub(.91,.620,.36),.71)
    for s in (-1,1):
        for j in range(3):candle(f,s*(1.71+j*.094),.14,.28+j*.10,.73,(j+2)*s)
        f.sub(s*1.8,.072,.28).jar('votive_shelf',0,0,0,[(0,.17),(.028,.22),(.067,.20)],'iron')
def stall(f):
    # Narrow carved rails, passenger ticket wicket, slotted free-standing ticket book and keys on the wall.
    ff=f.sub(0,1.055);lancet(ff,.79,1.05,.006,'dark')
    arch(ff,.83,0,1.07,0,.065,'wood',.077)
    for x in (-.58,-.38,0,.38,.58):
        ff.tube('ferruled_wicket_stave',[(x,.10,.079),(x,.57,.079),(x*.91,.72,.079)],'iron',.016)
    ff.cornice('wicket_exchange_tray',1.18,[(.023,.01),(.018,.19),(.03,.24),(.08,.27)],'brass',.020)
    book(f.sub(-.47,1.10,.23),.50)
    # Case containing wax seal/keys (tactile function for the purported ticket office).
    for i in range(3):
        q=f.sub(.44+i*.12,1.34+.055*i,.14)
        q.tube('brass_wicket_key',[(0,0,0),(0,.14,0),(.025,.16,0),(.044,.144,0),(.043,.124,0)],'brass',.009)
        q.tube('key_bit',[(0,.018,0),(.041,.018,0)],'brass',.012)
def pendant(f,drop=.58):
    # Finial & branching hangar fixed to ceiling; raised fixtures preserve 2.6m clear head height.
    f.tube('chandelier_drop',[(0,0,0),(0,-drop+.13,0),(0,-drop,0)],'iron',.021)
    f.jar('chandelier_boss',0,-drop-.10,0,[(0,.041),(.05,.074),(.105,.068),(.15,.040)],'brass')
    for s in (-1,1):
        f.tube('scroll_sconce_arm',[(0,-drop-.04,0),(s*.14,-drop-.13,.02),(s*.30,-drop-.115,.065),(s*.39,-drop+.014,.087)],'iron',.025)
        candle(f,s*.39,-drop+.012,.087,.73,1+s)
def stonebench(f):
    f.cornice('moulded_settle',2.03,[(.40,.10),(.45,.11),(.475,.23),(.465,.57),(.425,.63),(.39,.60)],'wood',.039)
    f.cornice('settle_back',2.01,[(.43,.15),(.55,.14),(.87,.10),(.93,.083),(.95,.11)],'wood',.045)
    for u in (-.77,.77):
        f.sub(u,0,.35).stone('bench_flared_pier',[(.02,0,0,.14,.17),(.07,0,0,.144,.17),(.13,0,0,.087,.12),(.32,0,-.013,.071,.11),(.40,0,-.024,.12,.17)],'face')
    for u in (-.96,.96):f.tube('settle_end_stay',[(u,.44,.49),(u,.61,.48),(u,.68,.39),(u,.69,.17)],'iron',.025)
def cabinet(f,w=1.5):
    f.panel('chantry_cabinet_back',0,1.21,w,1.96,.02,'wood',.12)
    ff=f.sub(0,.78,.067);arch(ff,w*.41,0,1.29,0,.06,'wood',.074)
    f.cornice('sideboard_shelf',w+.12,[(.59,.05),(.58,.30),(.63,.37),(.68,.35)],'wood',.05)
    # Copies lean in different directions; little ties and shelf labels have actual context.
    for j in range(6):
        u=(j-2.5)*.147;h=.32+.099*sin(j*1.95)
        f.sh('leather_bound_timetable',[[(u-.053,.665,.103),(u+.055,.665,.103)],[(u-.053,.665,.272),(u+.055,.665,.272)],[(u-.045+.035*sin(j),.665+h,.267),(u+.047+.035*sin(j),.665+h,.267)],[(u-.049+.035*sin(j),.665+h+.008,.115),(u+.05+.035*sin(j),.665+h+.008,.115)]],'cloth' if j%3==1 else 'wood',.016)
        f.sh('gilt_spine_band',[[(u-.046,.737,.284),(u+.049,.737,.284)],[(u-.045,.761,.284),(u+.049,.761,.284)]],'brass',.006)
    for s in (-1,1):candle(f,s*w*.42,.699,.24,.84,3+s)
def entry(k):
    desk=Frame(k,-3.55,0,-1.98);stall(desk)
    # Previous generic cover concealed by a layered tripartite ogee pelmet; finial originates in cabinet roof.
    for u,s in [(-.59,.67),(0,1),(.59,.67)]:
        g=desk.sub(u,2.13,-.05);g.sh('wicket_cusp', [[(t*.29*s,.16*s+.29*s*pointed(t),.11),(t*.29*s,.21*s+.29*s*pointed(t),.13)] for t in [-.99,-.8,-.4,0,.4,.8,.99]],'iron',.016)
    h=Frame(k,3.01,0,-7.42);cabinet(h,2.05);lectern(h.sub(-1.04,0,1.04))
    for z in (-5.1,.55):pendant(Frame(k,0,3.56,z),.51)
    # An ossuary rose at the entrance. Cut lead rosette with continuous stone outside the panes.
    rosa=Frame(k,-4.88,1.70,.47,1,0);rosace(rosa,.85)
    for u in (-1.14,1.14):candle(rosa,u,-.82,.18,.98,8+round(u))
    rosa.cornice('chantry_candle_ledge',2.76,[(-.92,.025),(-.86,.24),(-.80,.24),(-.81,.035)],'face',.04)
def rosace(f,r):
    # Eight lobes in a pressure-reinforced cast frame instead of a texture; each petal a shaped inset behind lead trim.
    f.panel('stone_rose_recess',0,0,2.10*r,2.10*r,.025,'iron',.45*r)
    for j in range(8):
        a=2*pi*j/8
        def rot(x,y,d):
            return ((cos(a)*x-sin(a)*y)*r,(sin(a)*x+cos(a)*y)*r,d)
        shape=[(.12,.007),(.24,.065),(.52,.13),(.75,.11),(.815,.044)]
        f.sh('mulberry_glass_light',[[rot(x,-y,.085),rot(x,y,.085)] for x,y in shape],'glass',.019)
        for t in (-1,1):
            f.sh('rose_lead_mullion',[[rot(x,t*y,.110),rot(x,t*(y+.027),.110)] for x,y in shape],'brass',.016)
    for lo,hi in [(0,8),(8,16),(16,24),(24,32)]:
        f.sh('rose_rolled_arch', [[(r*size*cos(j*pi/16),r*size*sin(j*pi/16),d) for size,d in [(.84,.113),(.92,.165),(.98,.119)]] for j in range(lo,hi+1)],'face',.043)
def shaft(k):
    # Processional staircase, alternate civic lantern / wall burial; continuous rails by shared shell.
    for s in (-1,1):
        for j,z in enumerate([5.63,9.81,13.70]):
            y=-(z-4)*6.4/12;f=Frame(k,s*2.045,y,z,-s,0);g=f.sub(0,1.57)
            if (j+(s==1))%2==0:
                g.panel('ossuary_ledger_stone',0,.23,.90,.74,.015,'face',.14)
                for q in range(3):
                    g.sh('incised_epitaph', [[(-.26,.15+q*.079,.046),(-.26,.17+q*.079,.046)],[(.21-q*.026,.15+q*.079,.046),(.21-q*.026,.17+q*.079,.046)]],'iron',.008)
                g.sub(0,.02,.055).jar('sepulchral_cup',0,0,.05,[(0,.044),(.07,.068),(.14,.08),(.175,.10)],'brass')
            else:
                g.panel('sconce_plate',0,.14,.58,.72,.015,'iron',.15)
                g.tube('sconce_bracket',[(0,.11,.015),(0,.01,.17),(0,.05,.25)],'brass',.03)
                candle(g,0,.055,.25,1.05,j)
        # High rib flare above handled descent; contrasting material from ordinary walls.
        for z in [6.8,11.0,15.2]:
            y=-(z-4)*6.4/12;f=Frame(k,0,y,z)
            f.sh('ogive_stair_rib', [[(s*u,h,-.052),(s*u,h+.03,.045)] for u,h in [(2.03,1.62),(1.99,2.57),(1.71,2.93),(1.29,3.12),(.73,3.30),(.075,3.49)]],'wood',.084)
def platform(k):
    Y=-6.4
    for s in (-1,1):
        spine=34.5+.28*s
        f=Frame(k,-4.00,Y-.73,spine,0,s)
        apse(f)
        for x in (-10.37,3.04):
            ff=Frame(k,x,Y-.69,spine,0,s)
            ff.sub(0,1.73).panel('mortuary_endwall',0,0,3.70,2.65,.025,'dark',.15)
            for u in [-1.12,-.36,.40,1.16]:
                gg=ff.sub(u,.40,.10);lancet(gg,.325,2.19,.015,'body');arch(gg,.345,0,2.18,0,.045,'face',.061)
            ff.cornice('service_pipe_corbel',3.65,[(.10,.012),(.16,.18),(.22,.23),(.26,.021)],'iron',.05)
    for z,s in [(15.,1),(54.,-1)]:
        f=Frame(k,-8.65,Y,z+.23*s,0,s);stonebench(f.sub(-1.18,0,.04));stonebench(f.sub(1.13,0,.04))
        ff=f.sub(0,1.93,.017);rosace(ff,.77)
        side=Frame(k,3.94 if s==1 else -2.80,Y,z+.22*s,0,s)
        if s==1:cabinet(side)
        else:lectern(side.sub(.42,0,.47));arch(side,.89,.17,2.29,0,.11)
        # A family of articulated fan vaults. Tendons meet true keystone in the shell's transverse supports.
        for xx in (-11.55,-4.82,1.52):
            cx=xx;cz=z+5.25*s
            for sign in (-1,1):
                for tb in (-1,1):
                    rows=[]
                    for t in [0,.16,.34,.56,.78,1]:
                        x=cx+sign*2.02*(1-t); zz=cz+tb*3.71*(1-t)
                        yy=Y+2.35+1.40*(t**.63)
                        rows.append([(x-.055,yy,zz),(x,yy-.043,zz),(x+.055,yy,zz)])
                    k.sheet('fan_groin_rib',rows,'face',.056)
            if xx==-4.82:pendant(Frame(k,xx,Y+3.74,cz),.53)
        gate=Frame(k,-13.93,Y,16.18 if s==1 else 52.75,1,0)
        arch(gate,1.43,.03,2.94,0,.10,'face',.11)
        for q in (-1,1):
            gate.sub(q*1.42,.96,.08).jar('gate_brazier_stem',0,0,.15,[(0,.06),(.17,.067),(.24,.17),(.32,.23),(.35,.25)],'iron')
            candle(gate,q*1.42,1.31,.23,.96,2)
def facilities(k):
    # Strong contrast with lit surgery-like SpaceX sanitary block: glazed lava stone, aged brass, dusty register.
    wash=Frame(k,6.83,0,-7.30)
    wash.sub(0,1.36).panel('lavatory_polished_slate',0,.21,2.07,1.52,.012,'iron',.14)
    for xx in (-.52,.52):
        f=wash.sub(xx,1.10,.075);lancet(f,.39,1.01,.012,'glass');arch(f,.40,0,1.06,0,.055,'brass',.049)
    # Old cistern feeds led through two elbows, mounted on wet-room back wall (not on doorway).
    end=Frame(k,9.63,0,-1.48,0,-1)
    end.sub(0,1.76).panel('black_cistern_shell',0,0,1.65,.68,.026,'iron',.14)
    for s in (-1,1):
        end.tube('cistern_downpipe',[(s*.52,1.52,.089),(s*.52,1.33,.102),(s*.38,1.22,.13),(s*.38,.86,.13)],'brass',.024)
        end.sub(s*.53,1.77,.11).jar('cistern_neck',0,0,0,[(0,.051),(.063,.057),(.09,.039)],'brass')
    sep=Frame(k,9.02,0,-1.02,0,1);cabinet(sep,1.63);lectern(sep.sub(.97,0,.68))
    table=Frame(k,6.84,0,3.66,0,-1)
    table.cornice('keeper_scriptorium',1.71,[(.78,.06),(.82,.08),(.85,.65),(.83,.71),(.77,.68)],'wood',.052)
    for s in (-1,1):
        table.sub(s*.62,.01,.37).stone('folded_table_trestle',[(0,0,0,.11,.19),(.07,0,0,.12,.18),(.22,0,-.013,.066,.094),(.67,0,-.026,.061,.10),(.78,0,0,.10,.15)],'wood')
    book(table.sub(-.12,.87,.38),.71)
    from annex_hero_props import build
    build(k,"quill",6.34,.86,3.38,1,-1)
    scriptorium_archive(k)
    candle(table,-.56,.86,.39,1.13,3)
    # Handwax and disinfectant jars free standing on a shaped ledge within the janitor closet.
    rack=Frame(k,10.76,0,2.59,-1,0);rack.cornice('soapmakers_rack',1.60,[(.824,.04),(.826,.22),(.839,.29),(.863,.32)],'wood',.03)
    for j in range(4):
        rack.jar('apothecary_flask',-.53+j*.32,.837,.20,[(0,.061),(.030,.085),(.15,.086),(.215,.054),(.24,.034),(.29,.035),(.30,.041)],'glass' if j%2 else 'brass',.83+.08*j)
    rack.tube('wooden_brush_staff',[(-.53,.24,.19),(-.47,.65,.16),(-.39,1.38,.13)],'wood',.018)
    rack.sub(-.53,.21,.17).panel('scrub_brush',0,0,.31,.16,.012,'cloth',.041)
def decorate(k,room):
    {'entry':entry,'shaft':shaft,'platform':platform,'facilities':facilities}.get(room,lambda k:None)(k)

def processional_organ(f):
    # A portable platform organ: raised wind chest, speaking front pipes, recessed
    # mouths, folding pumping bellows and a keyboard. Bank depth <1 m.
    f.stone('organ_windchest',[(.025,0,0,.98,.30),(.10,0,0,1.02,.33),(.18,0,0,.90,.28),(.44,0,0,.89,.28),(.52,0,.01,1.00,.31),(.59,0,0,.98,.32)],'wood')
    for s in (-1,1):
        f.sub(s*.72,0,0).stone('organ_mullion',[(.51,0,0,.074,.21),(.64,0,0,.088,.25),(1.43,0,0,.07,.19),(1.59,0,0,.099,.20)],'wood')
    for j in range(13):
        u=(j-6)*.136;h=.76+.62*(abs(j-6)/6.)**1.26+.26*(1-abs(j-6)/6.)**4
        bottom=.57;radius=.057+(abs(j-6)/6.)*.012
        f.jar('stopped_diapason',u,bottom,-.06,[(0,radius*.46),(.15,radius*.69),(.225,radius),(.236,radius*1.04),(h-.032,radius),(h,radius*1.12),(h+.019,radius*1.06)],'brass',sides=9)
        f.panel('pipe_mouth',u,bottom+.30,radius*1.32,.097,.012,'dark',.009)
        f.sh('bevelled_upper_lip',[[(u-radius*.62,bottom+.319,.027),(u+radius*.62,bottom+.319,.027)],[(u-radius*.51,bottom+.363,.038),(u+radius*.51,bottom+.363,.038)]],'sign',.006)
    f.cornice('cantilevered_organ_manual',1.72,[(.75,.12),(.76,.39),(.80,.51),(.855,.52),(.884,.14)],'wood',.035)
    for i in range(17):
        u=(i-8)*.080
        f.sh('boxwood_natural',[[(u-.036,.884,.21),(u+.036,.884,.21)],[(u-.036,.862,.466),(u+.036,.862,.466)]],'sign',.012)
        if i%7 not in (2,6) and i<16:
            f.sh('ebonised_sharp',[[(u+.012,.901,.20),(u+.064,.901,.20)],[(u+.012,.893,.362),(u+.064,.893,.362)]],'dark',.019)
    for s in (-1,1):
        for i in range(3): f.jar('organ_register_knob',s*(.78+i*.07),.90,.225,[(0,.018),(.049,.016),(.064,.030),(.079,.029)],'brass',sides=7)
    for j in range(4):
        f.cornice('folded_leather_bellows',1.54,[(.18+.055*j,-.29),(.204+.055*j,-.39),(.228+.055*j,-.29)],'cloth',.012)
    f.cornice('organist_seat',.86,[(.38,.67),(.42,.66),(.45,.71),(.45,.98),(.42,1.0)],'wood',.035)
    for u in (-.31,.31):
        f.sub(u,0,.82).stone('music_bench_feet',[(.02,0,0,.09,.13),(.07,0,0,.09,.13),(.15,0,0,.055,.07),(.37,0,0,.06,.085),(.41,0,0,.09,.10)],'iron')

def station_desk(f):
    # An unglamorous but heavily-used station register: message slots, dispatch bells,
    # incoming and outgoing fare rolls. Separate from the altar and not a wall decal.
    f.stone('register_desk',[(.04,0,0,.68,.25),(.11,0,0,.72,.28),(.19,0,-.02,.64,.22),(.62,0,-.04,.60,.21),(.77,0,0,.71,.30),(.82,0,0,.76,.32)],'wood')
    book(f.sub(-.18,.822,.05),.59)
    for i in range(3):
        g=f.sub(.29+i*.11,.822,-.04)
        g.jar('rolled_vellum_order',0,0,0,[(0,.043),(.022,.048),(.17+i*.017,.046),(.18+i*.017,.052)],'sign',sides=7)
        g.jar('roll_band',0,.073,0,[(0,.047),(.023,.049)],'cloth',sides=7)
    f.jar('call_bell_foot',.48,.826,.18,[(0,.055),(.018,.083),(.034,.083),(.057,.071),(.084,.061),(.101,.032),(.108,.025),(.132,.017),(.142,.032)],'brass',sides=9)
    f.sh('dispatch_ledger_lip',[[(-.61,.835,.299),(.61,.835,.299)],[(-.61,.857,.30),(.61,.857,.30)]],'brass',.01)

def ash_housekeeping(f):
    # Handwashing service on the solid masonry pier BETWEEN the two WC doors.
    f.panel('wall_bracket_escutcheon',0,1.32,.48,.89,.018,'iron',.065)
    f.cornice('basalt_soap_ledge',.45,[(1.05,.03),(1.04,.15),(1.056,.22),(1.083,.23)],'face',.028)
    f.jar('soap_flask',-.105,1.07,.12,[(0,.046),(.018,.061),(.10,.061),(.135,.046),(.15,.024),(.185,.024),(.197,.037)],'glass',sides=8)
    f.tube('towel_stay',[(-.19,1.44,.05),(-.19,1.45,.15),(.18,1.45,.15),(.18,1.44,.05)],'brass',.012)
    f.sh('draped_hand_linen', [[(u,h,depth) for u,depth in [(-.12,d),(-.06,d+.018),(.02,d-.009),(.116,d+.014)]] for h,d in [(1.434,.157),(1.368,.18),(1.284,.151),(1.18,.138)]],'sign',.009)
    f.sh('linen_woven_hem',[[(-.12,1.204,.143),(.116,1.204,.158)],[(-.12,1.219,.144),(.116,1.219,.16)]],'cloth',.007)

def chancel_services(k,room):
    if room=='platform':
        f=Frame(k,-5.64,-6.4,18.03)
        processional_organ(f)
        # One reading-pool, an iron cradle for a high red lamp and a matched sheltered seat.
        g=Frame(k,-8.22,-6.4,18.58);stonebench(g)
        g.sub(-1.16,0,.17).stone('votive_lamp_base',[(.02,0,0,.22,.21),(.10,0,0,.22,.21),(.19,0,0,.12,.12),(.30,0,0,.10,.10),(.45,0,0,.05,.06)],'face')
        g.tube('lamp_crook',[(-1.16,.39,.17),(-1.16,1.84,.17),(-1.11,1.98,.17),(-.97,2.035,.17),(-.86,1.99,.17),(-.83,1.88,.17)],'iron',.032)
        g.jar('red_glazed_lantern',-.83,1.38,.17,[(0,.07),(.05,.12),(.13,.135),(.30,.12),(.34,.083)],'glass')
        g.jar('lantern_cap',-.83,1.72,.17,[(0,.14),(.026,.144),(.068,.095),(.13,.044)],'brass')
        r=Frame(k,-5.40,-6.4,50.43,0,-1);station_desk(r);cabinet(r.sub(.02,0,-.35),1.69)
        for u in (-1.71,1.70):
            r.sub(u,0,0).stone('registry_queue_marker',[(.014,0,0,.20,.16),(.07,0,0,.205,.17),(.13,0,0,.13,.12),(.47,0,0,.13,.10),(.59,0,0,.09,.085),(.72,0,0,.075,.09)],'face')
    elif room=='facilities':
        ash_housekeeping(Frame(k,7.99,0,-5.17,-1,0))
        f=Frame(k,7.26,0,-.95)
        # Guild record bureau with pigeonholes rises from its own frame; horizontal trays have depth.
        station_desk(f.sub(0,0,.34))
        f.panel('letter_case_back',0,1.39,1.33,1.12,.018,'wood')
        for h in (1.01,1.28,1.56,1.85): f.cornice('pigeonhole_tray',1.36,[(h,.012),(h,.23),(h+.026,.25)],'wood',.021)
        for j in range(3):
            u=(j-1)*.39;f.sh('message_divider',[[(u,1.02,.025),(u,1.02,.232)],[(u,1.84,.025),(u,1.84,.232)]],'iron',.020)
        for i,(u,h) in enumerate([(-.48,1.30),(.18,1.58),(.49,1.04),(-.17,1.04)]):
            f.sh('station_dispatch_envelope',[[(u-.10,h,.06),(u+.103,h+.012,.06)],[(u-.10,h+.079,.23),(u+.103,h+.092,.23)]],'sign',.016)
        candle(f,.59,.846,.40,1.10,2)
        # Small seated place turned toward the open register.
        seat=f.sub(.20,0,.97);seat.jar('attendants_stool',0,0,0,[(0,.18),(.05,.20),(.11,.13),(.26,.064),(.32,.08),(.39,.20),(.42,.24),(.46,.22)],'wood',sides=9)
        for s in (-1,1):
            f.sub(s*.57,1.95,.055).jar('catalogue_finial',0,0,0,[(0,.04),(.07,.058),(.13,.033),(.18,.014)],'brass',sides=6)

_decorate_original=decorate
def decorate(k,room):
    _decorate_original(k,room)
    chancel_services(k,room)

def ferry_window(f):
    # Real traceried glass and a continuous veil, designed as a custom triptych: river, lanterns and the ferryman's ferry.
    f.panel('ferrymans_dark_reveal',0,1.71,3.54,2.78,.023,'dark',.18)
    for u,w,h in [(-1.11,.47,1.92),(0,.57,2.37),(1.11,.47,1.92)]:
        g=f.sub(u,.68,.069);lancet(g,w,h,.018,'glass');arch(g,w,0,h,0,.088,'face',.072)
        g.sh('night_glass_purple', [[(-.82*w,.17,.084),(.82*w,.17,.084)],[(-.82*w,.49,.084),(.82*w,.32,.084)]],'cloth',.011)
        for j in range(2):
            v=.26+.12*j
            g.tube('water_glass_lead',[(w*i/5.,v+.048*sin(i*.88+j),.102) for i in range(-4,5)],'brass',.011)
        if abs(u)<.01:
            g.sh('memorial_boat_hull',[[(-.42,.82,.110),(-.28,.64,.110)],[(-.22,.71,.110),(-.19,.60,.110)],[(.18,.70,.110),(.16,.60,.110)],[(.40,.80,.110),(.25,.645,.110)]],'brass',.009)
            g.tube('ferryman_staff',[(-.25,.53,.127),(.13,1.26,.127),(.24,1.44,.127)],'sign',.013)
            g.sh('hooded_figure_in_glass',[[(-.13,.69,.129),(.15,.69,.129)],[(-.068,.94,.129),(.09,.94,.129)],[(-.052,1.02,.129),(.044,1.02,.129)]],'dark',.010)
            g.jar('watchlight',-.23,.88,.13,[(0,.042),(.05,.074),(.15,.050),(.16,.044)],'glow',sides=6)
        else:
            for j in range(2):
                t=g.sub((-.13 if j==0 else .10),.88+.34*j,.088)
                t.sh('amber_fired_glass',[[(0,-.10,.005),(.045,-.06,.005)], [(-.060,-.02,.005),(.06,.018,.005)],[(-.046,.048,.005),(.009,.10,.005)]],'glow',.008)
    f.cornice('window_water_table',3.79,[(.42,0),(.44,.16),(.51,.21),(.56,.21),(.56,.03)],'face',.048)

def processional_band(f):
    # One cut stone runner with linked diamond insets; the broad coloured field rather than another blank concrete floor.
    for shift,width,mat in [(-.92,1.82,'body'),(-.96,.074,'brass'),(.91,.077,'brass')]:
        f.sh('pilgrims_walk_stone',[[ (u,.030,shift),(u,.030,shift+width)] for u in (-11.55,-6.10,-1.30,4.90)],mat,.007)
    for j in range(8):
        u=-10.64+j*2.03
        for sign in (-1,1):
            f.sh('cut_lozenge_marquetry',[[(u-.54,.041,0),(u-.40,.041,0)],[(u,.041,sign*.59),(u,.041,sign*.44)],[(u+.54,.041,0),(u+.40,.041,0)]],'cloth' if j%3!=1 else 'iron',.006)
        f.sh('diamond_cant', [[(u-.15,.044,0),(u,.044,-.12)],[(u,.044,.12),(u+.15,.044,0)]],'brass',.005)

_old_decorate=decorate
def decorate(k,room):
    _old_decorate(k,room)
    if room=='platform':
        ferry_window(Frame(k,-4.72,-6.4,15.23))
        processional_band(Frame(k,0,-6.4,21.48))
        processional_band(Frame(k,0,-6.4,47.54,0,-1))

def scriptorium_archive(k):
    """Raised writing alcove: all articles are wall-mounted above the desk, outside the accessible floor."""
    f=Frame(k,6.84,0,3.83,0,-1)
    f.panel('scriptorium_oak_back',0,1.64,2.31,1.48,.055,'wood',.15)
    for u in (-1.02,0,1.02):
        f.sub(u,0,.07).stone('scriptorium_fretted_post',[(.96,0,0,.047,.059),(1.04,0,0,.058,.071),(1.12,0,0,.039,.043),(2.08,0,0,.036,.044),(2.13,0,0,.057,.062),(2.26,0,0,.019,.023)],'iron')
    for u in (-.545,.545):
        g=f.sub(u,1.55,.105);lancet(g,.455,.79,.018,'glass');arch(g,.433,0,.79,0,.044,'brass',.044)
        for t in (-1,1):
            g.tube('tracery',[(t*.255,.07,.07),(t*.250,.39,.07),(t*.145,.57,.07),(0,.70,.07)],'iron',.016)
        g.jar('roundel',0,.19,.09,[(0,.045),(.032,.068),(.083,.067),(.10,.033)],'brass',1.,9)
    for h in (1.055,1.478):
        f.cornice('chamfered_codex_shelf',2.22,[(h,.05),(h,.25),(h+.013,.275),(h+.048,.27),(h+.062,.058)],'wood',.016)
    for j,u in enumerate([-.935,-.792,-.64,-.39,-.253,-.105,.115,.248,.42,.555,.79,.925]):
        tall=(.285,.321,.254,.293,.337)[j%5]; w=(.052,.063,.050,.065)[j%4]
        g=f.sub(u,1.116,.155);g.stone('codex_bound_spine',[(0,0,0,w,.091),(.013,0,0,w+.006,.097),(tall-.023,0,0,w,.094),(tall-.012,0,0,w+.005,.095),(tall,0,0,w,.087)],('cloth','wood','iron')[j%3])
        for h in (.057,tall-.059):g.panel('spine_gilt_tooling',0,h,w*1.52,.022,.097,'brass',.005)
    for j,(u,sc) in enumerate([(-.92,1.03),(-.74,.71),(.68,.81),(.89,1.15)]):candle(f,u,1.54,.18,sc,j+11)
