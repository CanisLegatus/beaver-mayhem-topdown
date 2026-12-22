"""Kepler Interchange: original full-scale spacecraft-terminal concept, authored in Sculta.
No dependencies or replacement gameplay scenes. Local drawing axes: u right, v up, d toward viewer."""
from math import sin, cos, pi, sqrt
from dataclasses import dataclass

@dataclass
class Face:
    k: object
    x: float
    y: float
    z: float
    nx: float=0
    nz: float=1
    def p(self,u,v,d=0):
        return (self.x+self.nz*u+self.nx*d,self.y+v,self.z-self.nx*u+self.nz*d)
    def sub(self,u,v,d=0):
        return Face(self.k,*self.p(u,v,d),self.nx,self.nz)
    def strip(self,name,rows,mat,th=.017):
        self.k.sheet(name, [[self.p(*p) for p in row] for row in rows],mat,th)
    def rim(self,name,w,h,corner,outer,depth,mat):
        pts=rect(w,h,corner); inner=rect(w-outer*2,h-outer*2,max(.008,corner-outer))
        for lo,hi in ((0,8),(8,16)):
            self.strip(name,[[(pts[j%16][0],pts[j%16][1],depth-.010),(inner[j%16][0],inner[j%16][1],depth+.01)] for j in range(lo,hi+1)],mat,.024)
    def pad(self,name,w,h,corner,d,mat,convex=0):
        hw=w*.5;hh=h*.5;r=min(corner,h*.40,w*.40);u=hw-r;v=hh-r
        self.strip(name,[[ (sx,-hh+off,d),(sx,-v*.39,d+bow),(sx,v*.55,d+bow),(sx,hh-off,d) ] for sx,off,bow in [(-hw,r,0),(-hw+r*.25,r*.35,convex*.45),(-u,0,convex),(-u*.4,0,convex),(u*.4,0,convex),(u,0,convex),(hw-r*.25,r*.35,convex*.45),(hw,r,0)]],mat,.025)
    def line(self,name,uv,depth,mat,width=.025):
        # Continuous band with mitered bends; a flat manufactured pictogram, never a tube of sampled points.
        if len(uv)>2 and any((b[0]-a[0])*(c[0]-b[0])+(b[1]-a[1])*(c[1]-b[1]) <= 0 for a,b,c in zip(uv,uv[1:],uv[2:])):
            for a,b in zip(uv,uv[1:]): self.line(name,[a,b],depth,mat,width)
            return
        pts=[]
        for i,(u,v) in enumerate(uv):
            a=uv[max(0,i-1)];b=uv[min(len(uv)-1,i+1)];dx=b[0]-a[0];dy=b[1]-a[1];l=(dx*dx+dy*dy)**.5
            px=-dy/l*width*.5;py=dx/l*width*.5
            pts.append([(u-px,v-py,depth),(u+px,v+py,depth)])
        self.strip(name,pts,mat,.006)
    def line3(self,name,coords,mat,r):
        self.k.rod(name,[self.p(*p) for p in coords],mat,r)

def rect(w,h,r):
    r=min(r,h*.47,w*.47)
    out=[]
    for cx,cy,a in [(w*.5-r,h*.5-r,0),(-w*.5+r,h*.5-r,90),(-w*.5+r,-h*.5+r,180),(w*.5-r,-h*.5+r,270)]:
        for i in range(4):
            q=(a+i*30)*pi/180;out.append((cx+r*cos(q),cy+r*sin(q)))
    return out

# Bespoke low-stroke wayfinding for small real metal letterforms, not a texture/label floating over world.
TYPE={
 'A':[[(-.36,0),(0,1),(.36,0)],[(-.22,.37),(.22,.37)]],
 'E':[[(.3,1),(-.32,1),(-.32,0),(.32,0)],[(-.32,.52),(.18,.52)]],
 'G':[[(.31,.84),(.17,.98),(-.18,.98),(-.33,.79),(-.33,.2),(-.15,.03),(.31,.03),(.31,.48),(.03,.48)]],
 'K':[[(-.3,0),(-.3,1)],[(.34,1),(-.27,.45),(.34,0)]],
 'O':[[(-.15,.02),(.16,.02),(.31,.19),(.31,.81),(.16,.98),(-.16,.98),(-.31,.80),(-.31,.19),(-.13,.02)]],
 'P':[[(-.31,0),(-.31,.98),(.13,.98),(.31,.81),(.31,.65),(.13,.49),(-.30,.49)]],
 'R':[[(-.31,0),(-.31,.98),(.13,.98),(.30,.81),(.30,.66),(.13,.50),(-.30,.50)],[(0,.49),(.35,0)]],
 'T':[[(-.36,1),(.36,1)],[(0,1),(0,0)]],
 '0':[[(-.14,.02),(.14,.02),(.28,.2),(.28,.8),(.14,.98),(-.14,.98),(-.28,.8),(-.28,.2),(-.14,.02)],[(-.14,.22),(.14,.75)]],
 '1':[[(-.19,.79),(.03,.98),(.03,0)]], '2':[[(-.29,.82),(-.13,.98),(.15,.98),(.29,.83),(.25,.62),(-.27,.12),(-.27,.02),(.32,.02)]],
 '4':[[(-.28,.34),(.31,.34)],[(.14,0),(.14,1),(-.28,.34)]],
 'S':[[ (.27,.86),(.14,.98),(-.13,.98),(-.29,.82),(-.25,.62),(.21,.41),(.28,.27),(.25,.14),(.12,.03),(-.18,.03),(-.28,.12)]],
 'U':[[(-.30,1),(-.30,.22),(-.15,.04),(.14,.04),(.30,.22),(.30,1)]],
 'W':[[(-.38,1),(-.23,.04),(0,.48),(.22,.04),(.37,1)]], 'C':[[ (.31,.84),(.14,.98),(-.13,.98),(-.3,.80),(-.3,.20),(-.13,.03),(.13,.03),(.30,.17)]],
}
def text(f,label,height,d,mat):
    step=.88*height
    for i,c in enumerate(label):
        for stroke in TYPE.get(c,[]):
            for a,b in zip(stroke,stroke[1:]):
                f.line('cut_letter_'+c.lower(),[((i-(len(label)-1)/2)*step+u*height,(v-.5)*height) for u,v in (a,b)],d,mat,height*.079)

def optic(f,w,h):
    f.pad('machined_console_back',w+.11,h+.10,.12,.02,'iron',.026)
    f.pad('night_glass',w,h,.09,.072,'dark',.006)
    f.rim('optical_gasket',w+.035,h+.035,.10,.032,.093,'accent')

def route(f,wide=True):
    # Physical route map laid onto enamel: a forked loop with interchange nodes rather than random GUI stripes.
    path=[(-.83,-.06),(-.58,-.06),(-.37,.11),(.07,.11),(.27,.29),(.60,.29),(.82,.13)]
    for uv,col in [(path,'glow'),([(-.42,-.33),(-.12,-.33),(.08,-.13),(.36,-.13),(.61,.11),(.82,.11)],'brass')]:
        f.line('interchange_route',uv,.101,col,.021)
    for u,v in [(-.58,-.06),(-.37,.11),(.07,.11),(.60,.29),(.36,-.13),(-.12,-.33)]:
        f.sub(u,v).rim('stamped_waypoint',.072,.072,.032,.015,.109,'face')

def visor(f,half,reach,height):
    # Curved canopy formed of a changing-section, clipped aerofoil skin with integral light under lip.
    for surf,off,mat in [('ceramic_canopy',0,'face'),('canopy_shadow_joint',-.085,'iron')]:
        rows=[]
        for t in [-1,-.90,-.55,0,.55,.90,1]:
            e=sqrt(max(0,1-t*t));r=reach*(.52+.48*e);hh=height-.11*t*t+off
            rows.append([(t*half,hh,.00),(t*half,hh+.14,.22*r),(t*half,hh+.105,.56*r),(t*half,hh+.014,.94*r),(t*half,hh-.03,r)])
        f.strip(surf,rows,mat,.029)
    rows=[]
    for t in [-.94,-.77,-.45,0,.45,.77,.94]:
        r=reach*(.52+.48*sqrt(1-t*t));hh=height-.11*t*t
        rows.append([(t*half,hh-.044,r-.020),(t*half,hh-.047,r-.055)])
    f.strip('indirect_canopy_lens',rows,'glow',.014)

def chair(f,scale=1):
    # Sculpted pressure-seat tub: changing-width continuous saddle across shoulder/seat/toe.
    profile=[(-.0,.37,.22,.16),(.055,.48,.56,.14),(.115,.50,.70,.11),(.16,.50,.72,.07),(.205,.46,.59,.035),(.28,.42,.33,.06),(.50,.40,.19,.075),(.81,.44,.11,.08),(1.00,.38,.04,.06),(1.09,.29,.02,.055)]
    def tub(name,profile,mat,dy,dz,sw):
        rows=[]
        for yy,r,depth,lip in profile:
            rows.append([(xx*r*sw*scale,(yy+dy+(abs(xx)**2)*lip*.33)*scale,(depth+dz+lip*xx*xx)*scale) for xx in [-1,-.85,-.45,0,.45,.85,1]])
        f.strip(name,rows,mat,.032)
    f.strip('cantilever_seat_pedestal',[[(-a,h,d),(a,h,d)] for a,h,d in [(.22,.04,.15),(.25,.055,.32),(.12,.13,.36),(.115,.31,.25),(.245,.39,.27)]],'iron',.075)
    f2=f.sub(0,.35,0)
    # Pad rooted in shell, not a solid generic chair.
    g=f;f=f2;tub('thermoformed_passenger_shell',profile,'body',0,0,1)
    tub('perforated_seat_insert',profile[4:-1],'cloth',.017,.023,.82)
    f.sub(0,.86,.14).pad('headrest_cartridge',.54,.21,.08,.025,'dark',.043)
    for s in (-1,1):
        f.line3('armrest_pivot',[(s*.40,.19,.26),(s*.45,.265,.42),(s*.45,.273,.55)],'iron',.024)

def vestibule(k):
    desk=Face(k,-3.55,0,-1.98)
    visor(desk,1.27,.73,2.14)
    f=desk.sub(0,1.62);optic(f,1.50,.73)
    text(f.sub(-.22,.06),'GROK',.244,.113,'glow')
    f.sub(.48,.015).line('engaged_voice_wave',[(-.10,0),(-.065,0),(-.035,.10),(0,-.10),(.036,.067),(.072,0),(.102,0)],.115,'glow',.014)
    f=desk.sub(.63,1.133,.23);f.pad('contactless_reader',.37,.16,.045,.02,'dark',.008)
    f.line('proximity_symbol',[(-.09,-.02),(-.03,.026),(.03,.026),(.09,-.02)],.043,'glow',.012)
    # Front hall starport arrival board and display capsule; both on walls, visibly different silhouettes.
    left=Face(k,-4.89,0,-5.30,1,0)
    left.sub(0,1.47).pad('porcelain_map_back',2.52,1.70,.30,.015,'body',.066)
    g=left.sub(0,1.51,.10);optic(g,2.08,1.07);route(g)
    text(left.sub(0,2.55,.02),'GATE 04',.19,.071,'iron')
    right=Face(k,2.88,0,-7.42,0,1)
    for x in (-.77,.34,1.45):chair(right.sub(x,.02,.23))
    visor(right.sub(.29,0),1.81,.79,2.76)
    # Gate pedestals are asymmetrical blades, ribbed spine and boarding pass scanner. Routes clear at x +-1.1.
    for u in (-2.62,2.62):
        f=Face(k,u,0,1.81)
        rail=[(-.5,.15,.19),(-.44,.78,.22),(-.32,1.02,.16),(.13,1.13,.14),(.51,.91,.16),(.57,.20,.21)]
        f.strip('entry_gate_fairing',[[(-w,y,z),(0,y+.045,z),(w,y,z)] for z,y,w in rail],'body',.10)
        f.strip('gate_scanner_glass',[[(-.095,1.018,-.27),(.095,1.018,-.27)],[(-.095,1.11,.07),(.095,1.11,.07)]],'dark',.018)
        f.strip('valid_pass_light',[[(-.093,1.03,-.23),(.093,1.03,-.23)],[(-.093,1.046,-.186),(.093,1.046,-.186)]],'glow',.010)
    # Ceiling waveguide, not a floating light: clips tie continuous central spine into bent roof.
    for s in (-1,1):
        rows=[]
        for z in [-7.36,-6.5,-4.8,-2.3,.3,2.9,3.8]:
            xx=s*(1.60+.25*sin(z*.50))
            rows.append([(xx-.18,3.50,z),(xx-.13,3.57,z),(xx+.13,3.57,z),(xx+.18,3.50,z)])
        k.sheet('routed_ceiling_spine',rows,'iron',.035)
        k.sheet('routed_ceiling_light',[[ (a[0]+.10,3.485,a[2]),(b[0]-.10,3.485,b[2]) ] for a,_,__,b in rows],'glow',.014)

def shaft(k):
    for side in (-1,1):
        # Handrail brackets flush with stringer; composite maintenance covers follow the incline.
        for n in range(4):
            z=4.34+n*2.85;yy=-(z-4)*6.4/12;end=z+2.55
            pts=[]
            for zz in [z,z+.17,end-.17,end]:
                y=-(zz-4)*6.4/12
                pts.append([(side*2.02,y+1.00,zz),(side*1.98,y+1.13,zz),(side*1.99,y+1.46,zz),(side*2.02,y+1.51,zz)])
            k.sheet('inclined_service_blade',pts,'accent',.027)
            k.sheet('descent_guidelight',[[ (side*1.975,-(zz-4)*6.4/12+1.17,zz),(side*1.975,-(zz-4)*6.4/12+1.21,zz)] for zz in (z+.22,end-.21)],'glow',.009)
        # Recessed motion/brake diagnostics at one specific incline station, not pseudo panels repeated at every step.
        f=Face(k,side*2.04,-3.14,10.06,-side,0)
        f.sub(0,2.18).pad('inspection_seal',1.30,.71,.12,.014,'dark',.016)
        for i in range(5):
            H=.075+.17*sin((i+1)*.52)
            f.sub((i-2)*.18,2.08).line('pumping_indicator',[(0,0),(0,H)],.048,'glow',.05)
    # Crown lighting guide curves down the incline.
    k.sheet('lift_crown_lens',[[(-.26,3.58-6.4*t,4.+12*t),(.26,3.58-6.4*t,4.+12*t)] for t in (0.,.39,.72,1.)],'glow',.022)
def observation(f):
    """A specimen cabinet with a suspended solar observatory, including antenna, bus and cell wings.
    Complete picture frame, no fake dark opening on a playable wall. Silhouette readable from opposite platform."""
    f.sub(0,1.77).pad('observatory_recess_casing',5.38,2.77,.57,.035,'iron',.05)
    fr=f.sub(0,1.77,.11);fr.pad('deep_viewport_back',5.05,2.43,.49,.01,'dark',.008)
    fr.rim('extruded_observation_coaming',5.22,2.61,.53,.105,.23,'body')
    # Contour lines behind the satellite: two grounded orbital paths and a burnished crescent.
    for ri in (0,1):
        uv=[(-2.01+4*i/22,(-.63+.26*ri)+.73*sin(i*.135+.53*ri)) for i in range(23)]
        fr.line('orbit_trace',uv,.060,'accent',.014)
    # Secondary Earth limb rising under one end of the vehicle. Thin dual contours not extra furniture.
    for j in (0,1):fr.line('earth_limb',[(-1.89+q*.087,-.85+.44*sin(q*.126)+j*.047) for q in range(32)],.068,'glass' if j else 'glow',.018)
    # Profiled multi-section actual spacecraft bus, physically mounted on two pylons.
    fr.pad('insulated_payload_bus',.78,.57,.13,.23,'brass',.13)
    for s in (-1,1):
        fr.line3('solar_array_yoke',[(s*.28,0,.24),(s*.50,.06,.33),(s*.74,.07,.30)],'iron',.042)
        for j in range(2):
            ff=fr.sub(s*(.90+j*.64),.03+.035*j,.27)
            ff.pad('sapphire_photovoltaic_panel',.60,.66,.033,.007,'glass',.028)
            for t in (1,2,3):ff.line('solar_cell_bus_bar', [(-.275,-.30+.15*t),(.275,-.30+.15*t)],.051,'face',.009)
            ff.line('collector_rib',[(0,-.31),(0,.31)],.053,'brass',.012)
    fr.line3('dish_feed_support',[(-.06,.08,.28),(-.11,.34,.39),(-.10,.44,.47)],'body',.033)
    fr.strip('parabolic_receiver',[[(-.11+u,.39+v,.45+.25*(u*u+v*v)) for v in (-hh,0,hh)] for u,hh in [(-.28,.05),(-.2,.195),(0,.245),(.2,.195),(.28,.05)]],'face',.033)
    fr.line3('s_band_aerial',[(-.08,.40,.48),(-.05,.51,.56),(.15,.64,.59)],'brass',.014)
    for s in (-1,1):fr.line3('museum_restraint',[(s*.34,-.88,.18),(s*.28,-.48,.20),(s*.21,-.27,.25)],'iron',.026)
    text(fr.sub(0,-.91,.013),'KEPLER',.13,.098,'sign')
    visor(f,2.81,.59,3.15)

def machine(f):
    # Self-service tea unit: take-away mouth has real sides, ceiling, cup/bottle silhouettes and drip grate.
    f.sub(0,1.12).pad('supplier_outer_fairing',1.33,2.16,.19,.04,'body',.13)
    f.sub(0,1.28,.20).pad('tea_recess',.92,1.48,.19,.013,'iron',.025)
    g=f.sub(0,1.73,.27);optic(g,.77,.33)
    text(g,'TEA',.15,.122,'glow')
    f.sub(0,1.05,.26).pad('dispensing_niche',.74,.61,.09,.024,'dark',.017)
    for s in (-1,1):
        f.strip('recess_cheek',[[(s*.37,.74,.28),(s*.43,.71,.42)],[(s*.37,1.42,.28),(s*.42,1.42,.41)]],'iron',.031)
    f.strip('drip_platform',[[(-.40,y,d),(.40,y,d)] for y,d in [(.74,.26),(.69,.45),(.71,.64),(.75,.64)]],'accent',.029)
    for j in range(5):f.line('cup_grate',[(-.25,.737+j*.001),(.25,.737+j*.001)],.42+j*.035,'dark',.012)
    u,v,z=f.p(0,.745,.44);f.k.vessel('reusable_mug',u,v,z,[(0,.076),(.018,.087),(.17,.104),(.18,.110)],'face',sides=10)
    f.line3('cup_spout',[(0,1.35,.30),(0,1.34,.40),(0,1.28,.45)],'brass',.029)
    f.sub(-.22,.42,.18).pad('cup_return_lip',.43,.16,.05,.024,'iron',.022)

def airway(f,w):
    # Atmospheric conditioning plant: a recessed, deeply profiled manifold, real trailing feed and modulated grilles.
    f.sub(0,1.48).pad('air_balance_back',w,1.57,.32,.018,'iron',.03)
    ff=f.sub(0,1.47,.07);ff.rim('gasketed_manifold_frame',w-.04,1.51,.30,.080,.038,'body')
    for s in (-1,1):
        g=ff.sub(s*w*.235,0,.013)
        for j in range(6):
            yy=-.47+.18*j
            g.strip('intake_foil',[[(-.18*w,yy+.065,.112),(-.16*w,yy-.002,.20)],[(-.11*w,yy+.08,.117),(-.11*w,yy-.008,.21)],[(.14*w,yy+.076,.117),(.14*w,yy-.008,.21)],[(.18*w,yy+.036,.112),(.17*w,yy-.018,.20)]],'accent',.015)
    f.sub(0,1.51,.12).pad('airflow_service_latch',.19,.67,.06,.054,'brass',.025)

def consoles(f,w):
    visor(f,w,.42,2.79)
    ff=f.sub(0,1.66);optic(ff,w*1.88,.98)
    text(ff.sub(-w*.54,.13),'GROK',.20,.12,'glow')
    ff.line('control_room_feed',[(w*(i/12-.06),.05+.19*sin(i*.54)+.08*sin(i*1.7)) for i in range(12)],.120,'glow',.021)
    for j in range(3):
        ff.line('console_status_block',[(-w*.80,-.16-j*.065),(-w*(.40+.085*j),-.16-j*.065)],.12,'sign',.017)
    f.strip('operator_plinth',[[(-w,y,d),(w,y,d)] for y,d in [(.10,.12),(.12,.27),(.63,.37),(.84,.72),(.91,.70),(1.02,.16)]],'body',.045)
    f.strip('operator_keyboard',[[(-w*.80,1.013,.22),(w*.80,1.013,.22)],[(-w*.80,.955,.49),(w*.80,.955,.49)]],'dark',.009)
    for j in range(3):
        d=.25+.079*j
        f.strip('control_keybed',[[(-w*.70,.999-j*.014,d),(w*.60,.999-j*.014,d)],[(-w*.70,.998-j*.014,d+.025),(w*.60,.998-j*.014,d+.025)]],'accent',.008)

def platform(k):
    Y=-6.4
    # Museum face behind running tracks; all fittings face the platform. Keep bridge slot x~13 intact.
    for sg in (-1,1):
        z=34.5+.31*sg
        base=Face(k,-3.0,Y-.72,z,0,sg);observation(base)
        for x,w in [(-10.2,3.50),(5.15,3.24)]:
            f=Face(k,x,Y-.61,z,0,sg);airway(f,w)
            f.line3('utility_transfer', [(-w*.48,.30,.06),(-w*.44,.28,.14),(w*.15,.28,.14),(w*.25,.47,.14),(w*.47,.47,.14)],'brass',.032)
            f.sub(0,2.84,.06).rim('removable_panel',w+.12,.51,.13,.032,.031,'accent')
    # Near and far platforms differ: near houses ticket/support, far lounges and air conditioning.
    for front,sg in [(15.,1),(54.,-1)]:
        for xx in ((-9.60,) if sg==1 else (-8.50,3.80)):
            f=Face(k,xx,Y,front+.18*sg,0,sg);visor(f,2.16,.80,2.67)
            f.sub(0,1.54).pad('crew_lounge_acoustic_insert',3.84,1.67,.28,.01,'accent',.082)
            for j in (-1,0,1):chair(f.sub(j*1.06,0,.21))
        f=Face(k,4.52 if sg==1 else -2.72,Y,front+.19*sg,0,sg)
        if sg==1:machine(f)
        else:consoles(f,1.34)
        for xx in (-11.6,-4.1,2.3):
            # Outboard visual band sits behind passengers, never on tactile boarding boundary.
            k.sheet('walking_inlay', [[(xx-1.10,Y+.019,front+4.4*sg),(xx-1.10,Y+.019,front+4.45*sg)],[(xx+.71,Y+.019,front+4.4*sg),(xx+.68,Y+.019,front+4.45*sg)],[(xx+.96,Y+.019,front+4.61*sg),(xx+.94,Y+.019,front+4.66*sg)]],'accent',.006)
        for xx in (-11.0,-5.45,.31):
            f=Face(k,xx,Y,front+7.13*sg,0,sg)
            # Attached overhead rail luminaires, no suspended rods in door lanes.
            f.strip('railway_baffle', [[(-1.28,3.78,.09),(-1.27,3.69,.13)],[(0,3.81,.09),(0,3.69,.13)],[(1.28,3.78,.09),(1.27,3.69,.13)]],'iron',.047)
            f.strip('diffuse_luminaire', [[(-1.18,3.685,.02),(1.18,3.685,.02)],[(-1.18,3.685,.13),(1.18,3.685,.13)]],'glow',.016)
        # One landmark, not an endless procession of icons: faceted split shell framing existing access on left gallery.
        gate=Face(k,-14.02,Y,16.15 if sg==1 else 52.75,1,0)
        for s in (-1,1):
            gate.strip('access_cheek',[[ (s*a,h,d),(s*b,h,d+.11) ] for a,b,h,d in [(1.48,1.35,.015,.02),(1.48,1.36,.25,.02),(1.43,1.33,2.16,.02),(1.25,1.13,2.54,.02),(.92,.85,2.79,.02)]],'body',.057)
        # Transfer direction marker a traveller can actually follow.
        gate.sub(0,2.86).pad('exit_marker_plaque',1.95,.36,.1,.036,'dark',.016)
        text(gate.sub(0,2.86),'GATE 02' if sg==1 else 'GATE 01',.155,.080,'sign')

def facilities(k):
    # Control room, scrub locker, zero-g-inspired hygiene; door leaves and generic sanitary fixtures supplied by shared contract.
    # Staff office (back wall) has two different stations for train telemetry and emergency equipment.
    back=Face(k,9.12,0,-1.03,0,1);consoles(back,1.15)
    f=Face(k,10.80,0,.46,-1,0);airway(f,1.86)
    f=Face(k,6.98,0,3.73,0,-1); machine(f)
    # Rolled paper, portable radio in charge dock, intercom controls and a physical GO/STOP rotary switch.
    f=back.sub(-.59,1.07,.23)
    f.pad('handset_radio_body',.18,.27,.032,.006,'dark',.028)
    f.line3('radio_whip',[(.06,.115,.04),(.069,.17,.045),(.073,.22,.047)],'iron',.011)
    f.sub(0,.055).pad('radio_frequency_window',.10,.06,.012,.049,'glow')
    for j in range(3): f.line('radio_grille',[(-.052,-.015-j*.023),(.052,-.015-j*.023)],.047,'accent',.009)
    # Stowage for genuine lost headphones/carry case and issueable emergency packs.
    g=Face(k,6.96,0,-1.03,0,1)
    g.sub(0,1.47).pad('cubby_casing',1.58,1.76,.18,.01,'iron',.05)
    for row in (0,1):
        h=.71+.73*row
        for sign in (-1,1):
            gg=g.sub(sign*.34,h,0)
            gg.strip('pack_bin_shelf',[[(-.30,.01,.071),(.30,.01,.071)],[(-.30,.01,.32),(.30,.01,.32)],[(-.30,.07,.37),(.30,.07,.37)]],'body',.024)
            gg.sub(0,.31,.14).pad('evacuation_kit',.46,.42,.09,.04,'cloth',.09)
            gg.sub(0,.31,.26).line('pack_cinch',[(-.17,0),(.18,0)],.020,'brass',.039)
            gg.sub(0,.56,.17).line3('carry_handle',[(-.08,-.05,0),(-.065,.024,.01),(.065,.024,.01),(.08,-.05,0)],'dark',.013)
    # Inside WC at wall beyond sinks: discrete continuous mirror with integrated strip, inspection cover and extractor.
    wc=Face(k,6.91,0,-7.32,0,1)
    wc.sub(0,1.68).pad('hygiene_mirror_back',2.57,1.13,.23,.012,'iron',.05)
    wc.sub(0,1.68).pad('mirror_polished_insert',2.42,.99,.19,.083,'glass',.004)
    wc.sub(0,1.68).rim('mirror_edge_light',2.48,1.05,.20,.025,.089,'glow')
    wc.sub(-.89,1.21,.09).line('touch_less',[(-.055,0),(0,.038),(.055,0)],.053,'sign',.015)
    # Service side opposite the stalls: opening in wall z=-4.35; do not obstruct. Boxes shallow and away from doorway.
    binf=Face(k,9.49,0,-1.48,0,-1)
    binf.sub(0,1.50).pad('sanitary_maintenance_panel',1.78,1.29,.19,.016,'body',.048)
    for i in range(5):
        binf.sub(0,1.35+i*.10).line('humidity_exhaust_slots',[(-.58,0),(-.44,.023),(.47,.023),(.58,0)],.086,'dark',.026)
    binf.sub(.52,1.03).pad('replaceable_cartridge',.23,.14,.030,.072,'accent')
    # Cleaning supplies retained in a real wall caddy at the wash-room rear corner.
    rack=Face(k,10.78,0,-2.16,-1,0)
    rack.strip('cleaning_caddy',[[(-.44,h,d),(.44,h,d)] for h,d in [(.68,.07),(.68,.30),(.73,.38),(.80,.38)]],'iron',.031)
    for j in (-1,0,1):
        x,y,z=rack.p(j*.206,.705,.19)
        k.vessel('soap_refill_canister',x,y,z,[(0,.071),(.03,.085),(.21,.085),(.244,.075),(.27,.042),(.30,.043)],'accent' if j else 'body',sides=8)
    rack.line3('spray_wand',[(.29,.56,.15),(.32,1.22,.16),(.30,1.37,.19)],'iron',.019)

def decorate(k,room):
    {'entry':vestibule,'shaft':shaft,'platform':platform,'facilities':facilities}.get(room,lambda k:None)(k)

def case(f, w, h):
    # Continuous rounded luggage seam, recessed wheel arches and stowed carry grip.
    for scale,depth,material in ((1,0,'iron'),(.965,.15,'body'),(.925,.20,'accent')):
        f.sub(0,h*.53).pad('pressure_case_moulding',w*scale,h,.12,depth,material,.045)
    for i in (-2,-1,0,1,2):
        u=i*w*.135
        f.line('impact_fluting',[(u-.025,h*.23),(u,h*.28),(u,h*.83),(u+.018,h*.88)],.253,'body',.024)
    for s in (-1,1):
        f.line3('wheel_housing',[(s*w*.39,.062,.10),(s*w*.39,.029,.14),(s*w*.39,.055,.20)],'dark',.038)
        f.line3('telescopic_runner',[(s*.106,h*.96,.07),(s*.106,h+.32,.07)],'iron',.016)
    f.line3('grip', [(-.117,h+.31,.07),(-.088,h+.36,.08),(.088,h+.36,.08),(.117,h+.31,.07)],'dark',.022)
    f.sub(w*.28,h*.76,.25).pad('baggage_foil_label',w*.15,.18,.018,.012,'sign')

def waiting_pod(f, second=False):
    # Compact island between cross aisles. Canopy is supported by a structural back; electronics face the seated travellers.
    f.strip('lounge_spine',[[(-1.68,v,d),(1.68,v,d)] for v,d in [(.10,-.18),(.12,-.26),(.27,-.23),(.33,-.12),(.34,.20)]],'iron',.045)
    for u in (-1.42,1.42):
        f.sub(u,0).strip('forked_shelter_stile',[[(-w,v,d),(w,v,d)] for w,v,d in [(.15,.024,-.12),(.14,.08,-.32),(.10,.24,-.26),(.073,1.94,-.24),(.090,2.25,-.11),(.16,2.39,.16)]],'accent',.078)
    visor(f,1.78,1.04,2.43)
    for u in (-.99,.08):chair(f.sub(u,.02,-.04),.91)
    case(f.sub(1.02,0,.24),.51,.64 if second else .81)
    # Backplane at shoulder level with a broad lit ribbon corresponding to the next service.
    f.sub(0,1.86,-.20).pad('continuous_lounge_backplane',2.93,.61,.12,0,'iron',.053)
    display=f.sub(-.45,1.87,-.105);text(display,'GATE 02' if second else 'GATE 01',.18,.015,'sign')
    display.line('boarding_progress',[(-.85,-.155),(.52,-.155)],.020,'glow',.026)
    f.sub(.99,1.84,-.095).pad('seat_charger_module',.53,.39,.066,0,'glass',.028)
    for i in (-1,1):
        f.sub(.99+i*.095,1.81,-.055).pad('charging_port',.091,.028,.008,0,'dark')
    # Charging station cable and plug under the shelf, not loosely crossing the aisle.
    f.line3('charging_lead',[(.99,1.69,-.04),(.89,1.57,.055),(.83,1.36,.05),(.78,1.32,.05),(.68,1.39,.047)],'dark',.012)

def towel_service(f):
    f.sub(0,1.20).pad('recessed_towel_body',.58,1.02,.12,.02,'accent',.060)
    f.sub(0,1.32,.081).pad('towel_access_door',.48,.67,.085,.016,'body',.051)
    f.sub(0,1.04,.15).pad('towel_pull_mouth',.39,.105,.032,.004,'dark')
    f.strip('folded_hand_towel',[[(-.13,y,d),(.012,y+.009,d+.019),(.146,y-.012,d)] for y,d in [(1.018,.15),(.986,.20),(.88,.16),(.844,.175)]],'sign',.010)
    f.sub(0,.66,.05).pad('used_towels_chute',.48,.24,.055,.017,'dark',.025)

def office_stool(f):
    # Operator's swivel chair: base, casters, small seat, separate upholstered lumbar support.
    xyz=f.p(0,.06,0)
    f.k.vessel('lift_column',*xyz,[(0,.09),(.035,.12),(.10,.096),(.115,.058),(.34,.057),(.38,.095)],'iron',sides=9)
    for i in range(5):
        a=i*2*pi/5;c,s=cos(a),sin(a)
        f.line3('castor_arm',[(c*.055,.13,s*.055),(c*.19,.095,s*.19),(c*.28,.064,s*.28)],'accent',.026)
        f.k.vessel('chair_castor',*f.p(c*.28,.018,s*.28),[(0,.03),(.018,.049),(.055,.041)],'dark',sides=6)
    f.strip('operator_seat_shell', [[(t*.265,.46+.069*t*t,d) for t in (-1,-.53,0,.53,1)] for d in (-.25,-.20,.12,.26)],'cloth',.055)
    f.line3('back_stay',[(0,.40,-.12),(0,.48,-.29),(0,.79,-.29)],'iron',.04)
    f.sub(0,.86,-.27).pad('lumbar_insert',.51,.37,.11,0,'cloth',.07)

def passenger_services(k,room):
    if room=='platform':
        waiting_pod(Face(k,-4.76,-6.4,18.14))
        # Asymmetric opposite interchange. Information readers approach from the tracks, not the stair landing.
        island=Face(k,-5.80,-6.4,50.43,0,-1)
        machine(island.sub(-.50,0));case(island.sub(.75,0,.18),.56,.74)
        island.sub(0,0,-.165).strip('refreshment_power_back',[[(-.92,y,d),(.92,y,d)] for y,d in [(.04,0),(.10,.07),(.26,.06),(1.91,.03),(2.21,.12)]],'accent',.08)
        visor(island,1.13,.77,2.30)
        status=Face(k,-8.32,-6.40,19.23)
        status.strip('standing_reader_support',[[(-w,y,d),(w,y,d)] for w,y,d in [(.32,.02,-.16),(.34,.075,-.12),(.20,.15,-.08),(.11,1.20,-.16),(.22,1.38,-.11)]],'iron',.075)
        status.sub(0,1.56).pad('grok_tablet_back',.81,.59,.14,-.080,'body',.043)
        screen=status.sub(0,1.57);optic(screen,.74,.50);text(screen.sub(0,.065),'GROK',.13,.126,'glow')
        screen.line('offline_route_index',[(-.23,-.085),(-.11,-.085),(-.06,-.03),(.18,-.03)],.134,'sign',.016)
    elif room=='facilities':
        towel_service(Face(k,7.99,0,-5.17,-1,0))
        office_stool(Face(k,9.20,0,.38,0,-1))
        staff=Face(k,8.46,0,-.98,0,1)
        # Dispatcher's headphones hang from a raised charging cradle next to the keyboard.
        staff.line3('headphone_stand',[(0,1.04,.48),(0,1.33,.48),(0,1.39,.50)],'iron',.017)
        staff.line3('headphone_band',[(-.118,1.28,.53),(-.108,1.35,.53),(-.07,1.40,.53),(0,1.42,.53),(.07,1.40,.53),(.108,1.35,.53),(.118,1.28,.53)],'dark',.016)
        for u in (-.122,.122):staff.sub(u,1.26,.53).pad('ear_cushion',.063,.115,.023,0,'cloth',.018)
        # Angular, flush drainage channels lead optically from handwash to stalls, never a step/trip hazard.
        for u in (6.28,7.22):
            for j in range(5):
                x=u+.045*(j-2);k.sheet('basin_floor_drain', [[(x,.025,-6.63),(x+.017,.025,-6.63)],[(x,.025,-6.43),(x+.017,.025,-6.43)]],'iron',.004)

_decorate_original=decorate
def decorate(k,room):
    _decorate_original(k,room)
    passenger_services(k,room)

def rolling_stock_gallery(f):
    # A life-size cutaway display of the electric bogie; older maintenance crew recorded its power bus in metal.
    f.sub(0,1.63).pad('section_frame',3.76,2.13,.22,.025,'iron',.041)
    f.sub(0,1.63,.085).pad('dossier_vitreous_back',3.59,1.96,.17,.025,'glass',.026)
    cap=f.sub(-.57,2.28,.151);text(cap,'GATE 02',.20,.021,'sign')
    f.sub(0,2.51,.19).line('cutaway_lamp',[(-1.51,0),(1.48,0)],.020,'glow',.047)
    # Continuous glazing and protruding polished rim around the scale, rounded capsule section.
    def hull(name,xs,mat,dd):
        f.strip(name,[[ (u,1.70+v0,dd),(u,1.70+v0+(v1-v0)*.20,dd+.011),(u,1.70+v1-(v1-v0)*.20,dd+.012),(u,1.70+v1,dd) ] for u,v0,v1 in xs],mat,.008)
    hull('cutaway_monocoque',[(-1.48,-.10,.055),(-1.33,-.18,.18),(-.98,-.19,.31),(.79,-.19,.31),(1.09,-.17,.23),(1.37,-.13,.10),(1.47,-.07,.04)],'body',.184)
    hull('wraparound_vehicle_glass',[(-1.30,.04,.11),(-.94,.04,.25),(.74,.04,.25),(1.10,.04,.15),(1.25,.04,.11)],'dark',.238)
    for u in (-.81,-.43,.34,.73):f.sub(0,1.744).line('window_pillar',[(u,0),(u+.059,.19)],.285,'accent',.040)
    for u in (-.91,.91):
        g=f.sub(u,1.46,.20)
        ring=[[(r*cos(a*pi/12),r*sin(a*pi/12),.05+.008*(r/.12)) for r in (.105,.15)] for a in range(25)]
        g.strip('traction_motor_outer_rim',ring[:13],'brass',.012)
        g.strip('traction_motor_outer_rim',ring[12:],'brass',.012)
        g.pad('axle_hub',.13,.13,.048,.095,'iron',.021)
    for j in range(3):
        q=f.sub(-.82+.81*j,1.12,.16);q.line('diagnosis_trace',[(-.30,-.04),(-.15,-.04),(-.08,.04),(.24,.04)],.016,'glow',.019)
    f.sub(0,.63,.055).pad('flush_servicing_bin',2.93,.48,.12,.021,'accent',.034)

def rail_floor(f):
    # Maintenance ribbon; broad contiguous colour bands, not fine aliasing markings.
    profile=[(-11.,.0),(-8.1,.0),(-7.3,.28),(-6.60,.28),(-4.38,.28),(-3.75,.28),(-2.95,0),(.96,0),(2.66,-.32),(4.30,-.32)]
    for shift,width,m in [(0,.25,'accent'),(.40,.062,'brass')]:
        f.strip('boarding_flow_inlay', [[(u,.030,d+shift),(u,.030,d+shift+width)] for u,d in profile],m,.008)
    for u in (-7.92,-3.02,1.85):
        f.strip('gathering_lane_marker',[[(u-.17,.035,.15),(u+.10,.035,.15)],[(u-.04,.035,.30),(u+.23,.035,.30)]],'sign',.006)
_old_decorate=decorate
def decorate(k,room):
    _old_decorate(k,room)
    if room=='platform':
        rolling_stock_gallery(Face(k,-4.75,-6.40,15.23))
        rail_floor(Face(k,0,-6.4,21.14));rail_floor(Face(k,0,-6.4,47.87,0,-1))
