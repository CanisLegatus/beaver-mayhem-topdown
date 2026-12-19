"""Re-author the Ossuary prow from the approved elevation and 3/4 concept.
All shapes below are authored through Sculta, no projection of the source image.
Coordinates: x front-to-rear, y cross-car, z up; preserve station loading envelope."""
import math
from random import Random


def author_prow(api):
    prim,box,loft,fmt,ell,cyl,tube,beam,profile,ringshape=(api[k] for k in ("prim","box","loft","fmt","ell","cyl","tube","beam","profile","ringshape"))
    rng=Random(88294)

    def smooth(p):
        # One round of centripetal-like corner cutting, gives 2x control points
        # without the bulges from unconstrained cubic interpolation.
        return [v for i,a in enumerate(p) for z in (.24,.76)
                for v in [tuple(a[j]*(1-z)+p[(i+1)%len(p)][j]*z for j in (0,1))]]

    shell=smooth([(-.32,1.08),(-.58,1.13),(-.74,1.23),(-.84,1.39),(-.93,1.58),
                  (-1.20,1.62),(-1.54,1.55),(-1.72,1.70),(-1.78,1.88),(-1.67,2.09),
                  (-1.70,2.36),(-1.62,2.61),(-1.47,2.81),(-1.27,2.98),(-1.03,3.10),
                  (-.77,3.20),(-.46,3.25),(-.12,3.29),(.22,3.28),(.54,3.26),(.80,3.17),
                  (1.05,3.06),(1.27,2.97),(1.52,2.81),(1.67,2.59),(1.72,2.34),(1.67,2.04),
                  (1.79,1.87),(1.70,1.67),(1.52,1.55),(1.17,1.62),(.96,1.56),(.83,1.40),
                  (.75,1.24),(.54,1.12),(.25,1.07),(0,1.045)])
    x_axis=[(-10.705,.16,.29,2.42),(-10.65,.43,.47,2.38),(-10.58,.65,.66,2.31),
            (-10.50,.83,.83,2.24),(-10.39,.94,.948,2.20),(-10.23,1.,1.,2.15),
            (-10.03,1.015,1.0,2.15),(-9.85,1.005,.982,2.15),(-9.65,.93,.91,2.17),(-9.43,.77,.74,2.22)]
    skull=[(d,[(u*sx+.008*math.sin(11*v+3*d),(v-2.15)*sz+h+.011*math.cos(u*14+d*6)*sz) for u,v in shell]) for d,sx,sz,h in x_axis]
    or1=smooth([(.21,1.99),(.236,2.108),(.35,2.22),(.54,2.34),(.83,2.48),(1.06,2.552),
                (1.28,2.576),(1.47,2.55),(1.535,2.435),(1.531,2.265),(1.473,2.09),
                (1.32,1.941),(1.146,1.859),(.93,1.823),(.676,1.830),(.465,1.859),(.31,1.90)])
    or2=[(-u*.975-.016,v-.005+.032*math.sin(4*u)) for u,v in or1]
    nose=smooth([(-.012,2.054),(-.123,1.991),(-.178,1.88),(-.225,1.701),(-.302,1.525),
                 (-.274,1.428),(-.168,1.376),(-.086,1.406),(-.022,1.481),(.056,1.479),
                 (.142,1.406),(.205,1.405),(.287,1.475),(.286,1.603),(.198,1.741),
                 (.153,1.91),(.071,2.035)])
    def aperture(outline,depth,scale):
        ox=sum(u for u,z in outline)/len(outline);oz=sum(z for u,z in outline)/len(outline)
        return 'loft('+fmt([(d,[(ox+(u-ox)*f,oz+(z-oz)*f) for u,z in outline]) for d,f in zip(depth,scale)])+')'
    expr='loft('+fmt(skull)+')'
    for orifice in [or1,or2]:
        expr+=' | cut('+aperture(orifice,(-11.,-10.65,-10.51,-10.27,-10.01,-9.39),(.995,1.03,.984,.856,.76,.64))+')'
    expr+=' | cut('+aperture(nose,(-11.,-10.54,-10.28,-9.39),(1.08,1.0,.90,.72))+')'
    prim('bone_façade'.replace('ç','c'),expr+' | rot(90,0,90)','bonefacade')

    # Projecting nasal bones and anterior maxilla. A second carved 3D shell rises
    # off the earlier hole instead of deepening it. Its paired bores are actual
    # open cavities, with a thin septum between them and an angled skeletal
    # ridge above, not a human soft-tissue nose. The anterior root blends to
    # the upper alveolar arch while the posterior part seals into the face.
    sections = [
        (1.087, -10.393,.122,.303), (1.170,-10.492,.193,.374),
        (1.268, -10.604,.227,.386), (1.386,-10.651,.225,.369),
        (1.504, -10.680,.226,.338), (1.630,-10.711,.207,.311),
        (1.768, -10.715,.197,.279), (1.904,-10.694,.219,.242),
        (2.028, -10.633,.203,.184), (2.153,-10.560,.186,.126),
        (2.270, -10.463,.144,.097), (2.314,-10.428,.109,.066),
    ]
    bridge=[(h,[(x+dx+.022*(1-abs(u)/wy)*(h-1.6),u) for dx,u in ringshape(rx,wy,22)])
            for h,x,rx,wy in sections]
    nasal_expr='loft('+fmt(bridge)+')'
    pane=smooth([(.039,2.008),(.102,1.968),(.151,1.877),(.178,1.760),(.237,1.662),
                 (.282,1.553),(.316,1.451),(.296,1.354),(.199,1.287),(.106,1.299),
                 (.025,1.347),(.014,1.448),(.018,1.546),(.013,1.652),(.016,1.790),(.025,1.920)])
    for p in (pane,[(-.95*u-.001,z-.015+.011*math.sin(7*u)) for u,z in pane]):
        cutter=aperture(p,(-11.21,-10.965,-10.741,-10.49,-10.18,-9.897),(1.035,1.,.992,.880,.751,.716))
        nasal_expr+=' | cut('+cutter+' | rot(90,0,90))'
    prim('projecting_nasal_bones',nasal_expr,'browbone')
    # Charred back walls visible through the true holes when the train is viewed
    # obliquely; they sit behind the projected bone, never flush with its mouth.
    for sign in (-1,1):
        ell('nasal_deep_charred_wall',(-10.114,sign*.138,1.586),(.086,.109,.208),'abyss',10,7)


    def span(tag,station,m,q=14):
        # Anatomical ridges along the face: flexible prism with deliberately varying profiles.
        levels=sorted((-u,[(x+dx*a,z+dz*b) for a,b in ringshape(1.,1.,q)])
                      for u,x,z,dx,dz in station)
        loft(tag,levels,m,(90,0,0))
    def fine_tube(tag,points,r,mat):
        prim(tag,'sweep('+fmt(ringshape(r,r,6))+','+fmt(points)+')',mat)

    def metal_panel(tag,edge,width,mat):
        # Ribbon of interlocking split plates along the real arch guide, with thickness.
        # X-section: arbitrary curved Z/up-Y/width polygon, not an empty lamina.
        tube(tag,edge,width,mat)
    for s,path in [(1,or1),(-1,or2)]:
        brow=[(.109,-10.535,2.171,.075,.075),(.213,-10.46,2.26,.162,.135),(.396,-10.419,2.406,.174,.141),
              (.63,-10.38,2.552,.179,.137),(.89,-10.286,2.673,.170,.115),
              (1.138,-10.170,2.71,.155,.091),(1.38,-10.01,2.683,.127,.083),
              (1.59,-9.90,2.563,.076,.057),(1.66,-9.80,2.482,.032,.029)]
        span('heavy_frowning_brow',[(u*s,x-.188-.075*math.sin(u*1.9)+(0 if s==1 else -.012*math.sin(u*4)),z-(.027 if s<0 else 0),a,b*1.42) for u,x,z,a,b in brow],'browbone')
        zyg=[(.270,-10.535,1.82,.05,.024),(.471,-10.438,1.764,.121,.046),(.718,-10.330,1.733,.130,.071),(1.022,-10.279,1.696,.147,.089),
             (1.293,-10.185,1.64,.177,.100),(1.529,-10.077,1.663,.157,.109),(1.75,-9.931,1.741,.119,.087),(1.796,-9.79,1.814,.048,.042)]
        span('prominent_cheekbone',[(u*s,x-.114-.021*math.sin(u*2.7),z-.030,a,b*1.26) for u,x,z,a,b in zyg],'jawbone')
        ell('charred_orbital_bowl',(-9.57,s*.865,2.13),(.23,.63,.374),'abyss',15,8)
        # Dark fused coke below the active cavity. Heat is a soft, noise-shaped
        # cell on a continuous curved shell, not a row of polygonal spike tips.
        for j in range(8):
            u=s*(.50+j*.105+rng.uniform(-.041,.057));z=1.854+.105*(abs(u)-.48)
            cyl('orbital_cinders',(-10.31+.075*(abs(u)-.44),u,z-.038),rng.uniform(.034,.064),.075,'smouldering',6)
        fire_depth=[(1.82,ringshape(.074,.41,12)),
                    (1.902,[(a-.015,b+s*.014) for a,b in ringshape(.107,.534,12)]),
                    (2.087,[(a+.013,b+s*.064) for a,b in ringshape(.132,.568,12)]),
                    (2.280,[(a+.018,b+s*.093) for a,b in ringshape(.102,.534,12)]),
                    (2.444,[(a+.081,b+s*.113) for a,b in ringshape(.044,.334,12)])]
        loft('curved_orbital_heat_cell',fire_depth,'flamesheet',at=(-10.254,s*.825,0))
        # Posterior hole is backed by armor, not an accidental view into the train.
        tube('orbital_char_rim',[(-10.347+s*.01,s*.36,1.92),(-10.392,s*.59,1.856),(-10.28,s*.97,1.846),(-10.151,s*1.289,1.922)],.029,'lignite')

    # Use the actual loft sections for placement of chipped sutures, so painted dirt does
    # not stand in for scored geometry on the cast shell. This only tests the control polygon.
    def fit_front(y,z):
        for i in range(len(skull)-1):
            xa,pa=skull[i];xb,pb=skull[i+1]
            for k in range(1,10):
                t=k/9.;poly=[(a[0]*(1-t)+b[0]*t,a[1]*(1-t)+b[1]*t) for a,b in zip(pa,pb)]
                inside=False
                for idx,(u,h) in enumerate(poly):
                    v,b=poly[(idx+1)%len(poly)]
                    if ((h>z)!=(b>z)) and y<(v-u)*(z-h)/(b-h)+u:inside=not inside
                if inside:return xa+(xb-xa)*t-.012
        return None
    cracks=[[(.04,3.076),(.071,2.963),(-.053,2.906),(.033,2.811),(-.064,2.751),(-.095,2.640)],
             [(-.053,2.906),(-.245,2.892),(-.32,2.793),(-.52,2.77)],[(-.064,2.751),(.10,2.687),(.195,2.712)],
             [(.54,2.984),(.610,2.913),(.762,2.866),(.818,2.77)],[(.61,2.913),(.55,2.836),(.481,2.810)],
             [(-1.28,2.782),(-1.312,2.718),(-1.381,2.692),(-1.431,2.613)],
             [(1.48,1.754),(1.422,1.711),(1.478,1.682),(1.393,1.622)],
             [(-.57,1.569),(-.511,1.496),(-.623,1.413),(-.595,1.327)],[(.56,1.531),(.60,1.45),(.66,1.451),(.716,1.378)]]
    for i,control in enumerate(cracks):
        stamps=[]
        for a,b in zip(control,control[1:]):
            for f in (0.,.32,.66):
                y=a[0]+(b[0]-a[0])*f;z=a[1]+(b[1]-a[1])*f;x=fit_front(y,z)
                if x is not None:stamps.append((x,y,z))
        x=fit_front(*control[-1])
        if x is not None:stamps.append((x,*control[-1]))
        if len(stamps)>1:fine_tube('cut_fissures',stamps,.010 if i==0 else .0067,'pored_bone')

    # Lower facial bones flow into the sloped open steel fender, no cartoon lower row of teeth.
    for j in range(-4,5):
        a=abs(j)/4.;z=1.105+.106*a+.019*math.sin(j*5.7)
        u=.153*j+.029*math.sin(j*4);h=[.205,.287,.219,.306,.338,.239,.278,.219,.285][j+4]
        tips=[(z-h,ringshape(.024,.024,12)),(z-h*.82,[(x+.013,y) for x,y in ringshape(.092,.048,12)]),
              (z-h*.46,ringshape(.133,.067+.01*(1-a),12)),(z-.018,ringshape(.114,.064,12)),
              (z+.07,[(x+.064,y) for x,y in ringshape(.081,.046,12)])]
        if j in (-3,2):tips=tips[1:]
        loft('cracked_grey_incisors',tips,'long_enamel' if j%3 else 'pored_enamel',at=(-10.44+.194*a+.022*math.cos(j*2.7),u,0))
    for s in [-1,1]:
        tips=[(.345,ringshape(.009,.009,14)),(.53,[(x-.082,y+s*.031) for x,y in ringshape(.04,.036,14)]),
              (.83,[(x-.082,y+s*.019) for x,y in ringshape(.083,.068,14)]),
              (1.13,[(x+.025,y+s*.024) for x,y in ringshape(.124,.087,14)]),
              (1.40,[(x+.154,y-s*.016) for x,y in ringshape(.090,.076,14)])]
        loft('long_temporal_fang',tips,'long_enamel',at=(-10.324,s*.815,0))
        # Dark mandible rami tucked into functional front bars, not a fully curled smile.
        tube('ramus_at_grille',[(-9.91,s*1.42,1.38),(-10.15,s*1.13,.91),(-10.43,s*1.11,.48),(-10.53,s*1.28,.205)],.098,'lignite')

    # Architectonic pointed hood (thick arched sheet, bronze strap / formed rivets).
    hood=[(-2.154,1.60),(-2.086,2.03),(-1.958,2.493),(-1.706,2.809),(-1.414,3.044),
          (-1.012,3.204),(-.658,3.269),(-.314,3.36),(0.,3.45),(.314,3.36),(.658,3.269),
          (1.012,3.204),(1.414,3.044),(1.706,2.809),(1.958,2.493),(2.086,2.03),(2.154,1.60)]
    hood_shell=hood+[(u*.895, z-.153-(.08 if abs(u)<.80 else 0.)) for u,z in reversed(hood)]
    profile('pointed_hood_armour_skin',hood_shell,-10.51,-9.43,'foundry')
    # Inboard return collar. The front arch is open below its spring line
    # and the flat coach flanks only begin at x=-9.43. Four stations of
    # tapered charcoal steel close that light path. The rear lip is below
    # the coach skin and overlaps it by 75 mm instead of matching the
    # plane (avoids z fighting); the top shoulder overlaps arch/roof.
    # This is solely exterior armour and has no collision.
    transitions = [
        (-10.465, [(1.12,-.168),(1.18,.045),(1.31,.415),(1.54,.891),(1.824,1.393),
                    (2.072,1.82),(2.041,2.181),(1.924,2.480),(1.700,2.759),(1.409,2.967),(1.08,3.126)]),
        (-10.090, [(1.55,-.168),(1.64,.045),(1.76,.415),(1.92,.891),(2.032,1.393),
                    (2.101,1.82),(2.066,2.181),(1.949,2.480),(1.728,2.759),(1.440,2.967),(1.10,3.126)]),
        (-9.665, [(2.146,-.168),(2.184,.045),(2.194,.415),(2.204,.891),(2.213,1.393),
                    (2.214,1.82),(2.208,2.181),(2.194,2.480),(1.866,2.741),(1.440,2.943),(1.103,3.111)]),
        (-9.355, [(2.238,-.168),(2.251,.045),(2.257,.415),(2.259,.891),(2.263,1.393),
                    (2.260,1.82),(2.259,2.181),(2.252,2.480),(1.954,2.726),(1.443,2.945),(1.102,3.123)]),
    ]
    for s in [-1, 1]:
        sections=[]
        for x, outer in transitions:
            outside=[(u*s,z) for u,z in outer]
            inset=[((u-.065)*s,z-.024*max(0.,(z-2.40))) for u,z in reversed(outer)]
            sections.append((x,outside+inset))
        loft('curved_coach_seam_return',sections,'obsidian',(90,0,90))
        # Folded blind at the forward side of the collar, tucked behind the lower
        # lantern: catches steep oblique rays sneaking under the return, but
        # leaves the lantern grille and bronze pipe silhouette exposed.
        folded=[(1.02,.16),(1.54,.18),(1.681,.42),(1.704,.79),(1.841,1.12),
                (1.778,1.327),(1.484,1.307),(1.181,.932)]
        profile('joint_shadow_flange',[(s*u,z) for u,z in folded],-10.462,-10.387,'lignite')

    for s in [-1,1]:
        p=[(-10.559,s*u,z+.013) for u,z in hood[8:]]
        metal_panel('rolled_brass_arch_edge',p,.048,'tarnished')
        inner=[(-10.542,u*.894,z-.134-(.076 if abs(u)<.8 else 0)) for _,u,z in p]
        metal_panel('dark_lip_inner_seam',inner,.033,'lignite')
        for q,(x,u,z) in enumerate(p[1:]):
            ell('forged_bolt',(x-.016,u*.968,z-.065),(.032,.036,.034),'patina',6,4)
            if q<5:
                cyl('shaped_crown_spike',(-10.13,s*(.42+.281*q),z+.087),.065-.006*q,.220 if q<3 else .155,'tarnished',9,(0,8,-s*12),r2=.003)
        # Thick overlapping forged cheek plates, separate from the animated fire;
        # use asymmetric notches and bronze collars to keep the hood from reading as a single arch.
        pp=[(.308,3.376),(.587,3.275),(.94,3.217),(1.344,3.051),(1.65,2.852),(1.96,2.533),(2.106,2.199),
            (1.922,2.35),(1.756,2.439),(1.515,2.554),(1.324,2.688),(1.098,2.809),(.844,2.77),(.662,2.831),(.53,2.987)]
        profile('riveted_shoulder_plates',[(u*s,z) for u,z in pp],-10.57,-10.435,'foundry')
        fine_tube('shoulder_plate_brass', [(-10.584,u*s,z+.006) for u,z in pp[6:]],.022,'tarnished')
        for u,z in [(.57,3.13),(.77,3.062),(1.04,3.091),(1.27,2.973),(1.495,2.792),(1.721,2.611),(1.914,2.434)]:
            ell('shoulder_plates_rivets',(-10.586,s*u,z),(.028,.026,.026),'patina',6,3)
        # Long steep steel side-cases tie the hoods into car front and absorb the bump.
        tail=[(-10.59,s*1.28,-.028),(-10.45,s*1.52,.083),(-10.174,s*1.78,.53),(-9.86,s*1.92,1.02),(-9.62,s*2.08,2.0)]
        metal_panel('sloping_cast_side_rail',tail,.122,'foundry')
        metal_panel('burnished_side_edge',[(x-.033,y,z+.055) for x,y,z in tail],.034,'tarnished')
        box('corner_buffer_shoe',(-10.34,s*1.78,.06),(.62,.44,.28),'iron',.041)
        cyl('stopped_buffer',(-10.67,s*1.81,.102),.151,.18,'lignite',12,(0,90,0))
        for q in range(8):
            x=-10.1+q*.087
            ell('buffer_rivets',(x,s*2.016,.12),(.022,.032,.024),'patina',6,3)

    # Seven visible raked main grate bars with coal glow behind and enlarged bar feet.
    box('furnace_shadowbox',(-9.98,0,.47),(.47,2.59,.98),'abyss',.052)
    box('grate_foundation',(-10.524,0,-.071),(.238,2.84,.181),'foundry',.035)
    box('grate_crown_lintel',(-10.043,0,1.082),(.14,2.313,.126),'lignite',.02)
    for j in range(-4,5):
        beam('raked_heavy_grille',(-10.663,j*.281,.012),(-10.105,j*.235,1.112),.084,'foundry')
        beam('rubbed_grate_edges',(-10.715,j*.279,.008),(-10.143,j*.234,1.10),.027,'patina')
        ell('heel_of_grate_bar',(-10.682,j*.281,.031),(.045,.044,.048),'tarnished',6,3)
    # Fused coke bed, iron-charred lumps with tiny heat patches between them.
    box('furnace_coke_bed',(-10.355,0,.089),(.36,2.50,.172),'lignite',.031)
    for i in range(20):
        u=(i-9.5)*.117+rng.uniform(-.053,.052);z=rng.uniform(.065,.19);x=rng.uniform(-10.435,-10.274)
        ell('furnace_glow',(x+.026,u,z-.044),(.049,.071,rng.uniform(.018,.035)),'smouldering',7,4)
        ell('grate_coke',(x-.016,u+.02,z+.044),(.074,.079,rng.uniform(.057,.092)),'lignite',7,4)

    # Plumbing and chains form a focused U-shaped border below the cheek ridges.
    for s in [-1,1]:
        for q in (0,1):
            u=(.925+q*.308)*s
            tube('external_furnace_tubes',[(-10.37,u,.04),(-10.21,u+s*.088,.27),(-9.99,u+s*.177,.73),(-9.81,u+s*.23,1.15),(-9.70,u+s*.27,1.552)],.082 if not q else .107,'tarnished')
            for n in range(4):
                cyl('tube_forged_socket',(-9.99+n*.061,u+s*(.164+n*.028),.684+n*.123),.103 if not q else .126,.047,'patina',10,(0,20,s*12))
        for i in range(11):
            rr=i/10.;u0=.57+rr*1.43;x=-10.51+.425*rr; z=1.79-.38*math.sin(rr*math.pi)+.117*rr
            prim('cheek_link','torus(0.064,0.011,segs=7,rings=4) | scale(0.74,1.20,0.92) | rot'+fmt((94 if i%2 else 3,50-s*i*3,i*8))+' | move'+fmt((x,s*u0,z)),'tarnished')
        for i in range(7):
            prim('arch_chain','torus(0.035,0.008,segs=6,rings=4) | scale(.76,1.35,1.) | rot'+fmt((86 if i%2 else 7,73,i*24))+' | move'+fmt((-10.393-i*.013,s*(1.17+i*.043),2.924-i*.092)),'tarnished')
        # Three small shielded lanterns per side; cage ribs cast into shadow at oblique view.
        for idx,(x,u,z) in enumerate([(-10.397,1.44,.45),(-10.20,1.86,.756)]):
            y=s*u
            cyl('lantern_iron_plinth',(x,y,z-.18),.123,.062,'lignite',10)
            cyl('lantern_iron_cap',(x,y,z+.183),.124,.068,'tarnished',10,r2=.073)
            cyl('lantern_live_coal',(x,y,z-.029),.053,.202,'hot_lip',9,r2=.028)
            for k in range(6):
                a=k*math.tau/6.;v=.088
                beam('lantern_lattice',(x+v*math.cos(a),y+v*math.sin(a),z-.162),(x+v*math.cos(a+.13),y+v*math.sin(a+.13),z+.167),.022,'tarnished')
        # Old faded cloth guidon with uneven fold and torn points, mounted before front-most window.
        outer=[(-10.246,2.53),(-9.685,2.53),(-9.68,1.30),(-9.755,1.18),(-9.81,1.398),(-9.875,1.248),(-9.937,1.30),(-10.013,1.124),(-10.061,1.281),(-10.102,1.14),(-10.22,1.386)]
        profile('ragged_sanguine_standard',outer,-s*2.145-.025,-s*2.145+.025,'battleflag',axis='side')
        tube('vessel_standard_trim',[(-10.228,s*2.177,1.39),(-10.221,s*2.178,2.497),(-9.731,s*2.178,2.497),(-9.730,s*2.178,1.37)],.015,'patina')
        beam('standard_gilt_rod',(-10.285,s*2.156,2.554),(-9.65,s*2.156,2.554),.047,'tarnished')
        ell('standard_emblem',(-9.965,s*2.184,2.11),(.133,.028,.147),'pored_bone',11,6)
        for t in [-1,1]:ell('standard_emblem_socket',(-9.967+t*.045,s*2.204,2.109),(.028,.014,.032),'abyss',8,5)

    # Small hunched effigy and hourglass in pointed hood niche.
    figure=[(-.25,2.592),(-.30,2.720),(-.255,2.977),(-.191,3.104),(-.112,3.245),(0.,3.327),(.112,3.249),(.199,3.108),(.253,2.969),(.301,2.719),(.245,2.59),(.15,2.67),(0,2.632),(-.15,2.67)]
    profile('hourglass_keeper_hood',smooth(figure),-10.653,-10.245,'lignite')
    ell('keeper_hood_bone',(-10.702,0,3.079),(.050,.107,.095),'bonefacade',11,6)
    for q in [-1,1]:ell('keeper_eye',(-10.749,q*.038,3.076),(.016,.020,.023),'abyss',7,4)
    for z in [2.77,2.983]:cyl('hourglass_bronze_ferrules',(-10.709,0,z),.107,.031,'tarnished',11)
    cyl('hourglass_upper_sand',(-10.712,0,2.913),.016,.109,'smouldering',10,r2=.073)
    cyl('hourglass_lower_sand',(-10.711,0,2.83),.071,.068,'hot_lip',10,r2=.018)
    for q in [-1,1]:
        beam('hourglass_frame',(-10.723,q*.091,2.77),(-10.728,q*.091,2.98),.017,'tarnished')
        tube('hooded_arms',[(-10.59,q*.234,2.90),(-10.68,q*.171,2.838),(-10.725,q*.104,2.891)],.041,'foundry')

    # A single closed low-poly plume per eye is exported on a dedicated, soft alpha surface.
    # Kept to both eye bays and turned off at distance by the runtime shader.
    for s in [-1,1]:
        loft('furnace_smoke',
             [(2.174,ringshape(.036,.066,8)),(2.31,ringshape(.088,.125,8)),
              (2.49,[(u+.068,v+s*.061) for u,v in ringshape(.13,.185,8)]),
              (2.73,[(u+.141,v+s*.143) for u,v in ringshape(.10,.166,8)]),
              (2.83,[(u+.181,v+s*.18) for u,v in ringshape(.025,.056,8)])],
             'smoke',at=(-10.51,s*.92,0))
