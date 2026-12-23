"""Stories told by working surfaces in the beaver and timberline station annexes.
Local coordinates on the front of a wall: u across, h above floor, p toward viewer.
Uses existing material families, no textures, actors or collision changes.
"""
from math import cos, sin, pi


def decorate(k, style, room):
    if room != "facilities" or style not in ("beaver", "redneck"):
        return

    class Wall:
        def __init__(self, base, U, P):
            self.base, self.U, self.P = base, U, P

        def at(self, u, h, p=0):
            return (self.base[0]+u*self.U[0]+p*self.P[0],h,
                    self.base[1]+u*self.U[1]+p*self.P[1])

        def rod(self, name, pts, mat, radius):
            k.rod(name,[self.at(*pt) for pt in pts],mat,radius)

        def surf(self, name, rows, mat, thickness=.015):
            k.sheet(name,[[self.at(*pt) for pt in row] for row in rows],mat,thickness)

        def profile(self, name, l, r, cross, mat, t=.02):
            self.surf(name,[[(u,h,p) for h,p in cross] for u in (l,r)],mat,t)

        def ring(self,n,u,h,p,w,hh,m,r):
            self.rod(n,[(u+w*cos(i*pi/9),h+hh*sin(i*pi/9),p)
                        for i in range(19)],m,r)

        def ledge(self,n,l,r,h,p):
            self.profile(n,l,r,[(h-.065,.035),(h-.065,p-.05),
                (h-.035,p),(h,p-.013),(h,.025)],'wood',.018)
            for u in (l+.09,r-.09):
                self.rod('carpenters_shelf_knee',[(u,h-.23,.036),(u,h-.16,.047),
                            (u,h-.063,p-.07)],'brass',.015)

    # Face of eastern wall is clearly visible from the open staff-room door;
    # all projecting joins are at the perimeter and entirely outside door swings.
    e=Wall((10.885,.03),(0,1),(-1,0))
    n=Wall((6.70,-1.416),(1,0),(0,-1))

    def pages(w,u,h,p,beaver):
        # One open volume with distinct gutter, lifted page corners, and cover overhang.
        for sg in (-1,1):
            w.surf('stitched_shift_register_cover',
               [[(u+sg*dx,h+dy,p+q) for dx,dy in [(.008,.015),(.13,.009),(.25,.003)]]
                for q in (-.148,.151)],'moss' if beaver else 'cloth',.016)
            w.surf('handled_pages_with_dog_ear',
               [[(u+sg*x,h+y+curl*(.2 if j==0 else .03 if j==1 else 1),p+z)
                 for j,(x,y) in enumerate(((.009,.030),(.14,.062),(.232,.044)))]
                for z,curl in [(-.139,.004),(.060,.002),(.138,.036 if sg==-1 else .005)]],
               'sign',.017)
            for j in range(4):
                z=p-.095+j*.050
                w.rod('inked_roster_entry',[(u+sg*.047,h+.047,z),
                      (u+sg*.14,h+.069,z-.004),(u+sg*(.205-.028*(j%3)),h+.057,z+.003)],
                      'dark',.0036)
        w.rod('reader_ribbon_marker',[(u,h+.04,p-.12),(u+.009,h+.043,p+.123),
                                     (u+.024,h+.014,p+.185)],'accent',.008)

    if style=='beaver':
        # The keeper is mending a failed filter gate, not hanging an ornamental basket.
        # Several open ribs continue above the half-finished woven courses.
        for u in (-.82,.38):
            e.rod('gnawed_gate_stile',[(u,.17,.13),(u+.035,.55,.16),
                   (u-.012,1.56,.14),(u+.04,2.13,.14)],'wood',.046)
        for i in range(8):
            u=-.73+i*.144;top=1.84+.13*sin(i*.88)
            e.rod('peeled_willow_stake',[(u,.42,.15),(u+.015,.87,.151),
                (u-.014,1.37,.15),(u+.020,top,.157)],'face',.019)
        for row in range(12):
            h=.56+row*.079
            # A stepped unfinished corner reveals the over/under construction.
            last=9 if row<8 else 9-(row-7)
            e.rod('alternating_osier_weft',[
                (-.81+j*.134,h+.016*sin(j*.95+row),.155+(.029 if (j+row)%2 else -.029))
                for j in range(last+1)],'brass' if row in (3,10) else 'wood',.026)
        for u in (-.79,.35):
            e.rod('live_willow_top_bud',[(u,1.61,.14),(u-.045,1.80,.16),(u-.097,1.94,.18)],
                  'moss',.014)
        # Hanging apron: multiple narrowing breadths, throat loop, projecting pocket and asymmetric ties.
        u=.84
        e.rod('apron_forked_peg',[(u,1.88,.038),(u,1.88,.14),(u,1.952,.153)],'wood',.019)
        e.rod('plaited_apron_neckloop',[(u-.10,1.62,.145),(u-.064,1.78,.169),
                 (u,1.93,.155),(u+.083,1.77,.172),(u+.115,1.62,.148)],'brass',.011)
        e.surf('keeper_waxed_barkcloth_apron',
            [[(u+du*ww,h+.014*sin(j+hh),.138+depth) for j,(du,depth)
              in enumerate([(-1,0),(-.42,.045),(.10,.024),(.56,.058),(1,.013)])]
             for hh,(h,ww) in enumerate([(.53,.254),(.69,.245),(1.05,.207),
                                        (1.20,.212),(1.40,.115),(1.64,.112)])],
            'cloth',.016)
        e.surf('bulging_slant_apron_pocket',
            [[(u-.13,.85,.202),(u+.01,.837,.24),(u+.14,.878,.211)],
             [(u-.142,1.07,.210),(u+.012,1.043,.252),(u+.143,1.094,.216)]],'moss',.012)
        for sg in (-1,1):
            e.rod('loose_waist_tie',[(u+sg*.19,1.14,.16),(u+sg*.34,1.10,.14),
                      (u+sg*.31,.91,.118),(u+sg*.35,.79,.146)],'brass',.010)
        # The apprentice writes and measures reed diameter on the low fold-down bench.
        e.ledge('hewn_filter_repair_bench',-.94,.41,.515,.506)
        pages(e,-.42,.52,.301,True)
        e.rod('carved_gauge_handle',[(.06,.55,.30),(.16,.55,.28),(.23,.55,.22)],'wood',.021)
        e.rod('forked_spacing_gauge',[(.16,.55,.28),(.24,.55,.316),(.30,.55,.305)],'face',.012)
        # Herb drying and replacement bark-paper store in public washroom.
        n.ledge('bark_linen_sill',-.85,.83,1.18,.34)
        for i in range(4):
            w=.21+.015*sin(i);u=-.55+i*.008;h=1.20+.027*i
            n.surf('stacked_birch_bark_wipes',
              [[(u+d*w,h+.022*cos(idx+2*i),p+.012*sin(i+idx)) for idx,d in enumerate((-1,-.12,1))]
               for p in (.09,.18,.28)],'sign' if i%2 else 'face',.010)
        n.rod('bent_herb_rail',[(-.78,1.82,.07),(-.76,1.86,.13),
                             (.66,1.87,.14),(.73,1.81,.06)],'wood',.023)
        for i in range(3):
            u=.056+i*.22;h=1.47+.053*sin(i)
            n.rod('sweet_willow_soap_bundle',[(u,1.88,.14),(u-.016,1.68,.17),
                    (u+.02,h-.08,.21)],'wood',.010)
            for j in range(5):
                sg=(-1,1)[j%2];yy=h+j*.041
                n.surf('willow_leaf_shaped_lather_herb',[
                    [(u,yy,.18),(u+.009,yy+.005,.19)],
                    [(u+sg*.079,yy-.022,.20),(u+sg*.062,yy+.013,.22)],
                    [(u+sg*.119,yy-.062,.218),(u+sg*.117,yy-.055,.22)]],
                     'moss' if (i+j)%3 else 'accent',.005)
    else:
        # Open forest-service rescue cupboard: bevelled deep carcass, ajar return,
        # hanging sling, real bandage spirals, medicine envelopes and wash vial.
        u=-.02
        e.profile('field_cabinet_recess',u-.62,u+.62,[(.88,.065),(.92,.10),(2.03,.10),(2.075,.061)],'accent',.020)
        for du in (-.635,.635):
            e.profile('field_cabinet_milled_cheek',u+du-.018,u+du+.018,
                [(.86,.06),(.88,.29),(.94,.312),(2.025,.311),(2.085,.27),(2.085,.06)],'wood')
        for h in (.90,1.27,1.67,2.06):
            e.profile('cabinet_mortised_shelf',u-.634,u+.634,
                    [(h-.025,.082),(h-.025,.301),(h,.322),(h+.012,.298),(h+.012,.081)],
                    'face',.013)
        door=[(u+.65, .302),(u+.865,.608),(u+.94,.676)]
        e.surf('rescue_cupboard_splayed_door',[
                [(a,h,p) for a,p in door] for h in (.91,2.035)],'accent',.033)
        for h in (1.01,1.935):
            e.rod('door_stamped_steel_rail',[(a,h,p+.023) for a,p in door],'brass',.011)
        # Cross emblem as two pieces of inlaid enamel, aligned with angled door.
        for a,b,h1,h2 in ((.22,.81,1.445,1.51),(.46,.59,1.338,1.618)):
            e.surf('enamel_field_aid_cross',[
                 [(u+.65+t*.29,h,.331+t*.374) for t in (a,b)] for h in (h1,h2)],
                   'sign',.009)
        for i in range(4):
            a=u-.45+i*.252; radius=(.094,.079,.095,.067)[i];h=.912+radius
            # Actual rolled cloth, laid directly on the shelf. Continuous, slightly
            # eccentric strip winds around a hollow core; its end drops to the wood.
            roll=[]
            for j in range(44):
                f=j/43;theta=-.5*pi-4.9*pi*(1-f)+i*.09;rad=radius*(.37+.63*f)
                da=cos(theta)*rad;dy=sin(theta)*rad
                roll.append([(a+da,h+dy,.125),(a+.004+da,h+dy,.194),
                             (a+da,h+dy,.279+.008*cos(theta*1.6+i))])
            k.sheet('soft_coiled_gauze_bandage',[[e.at(*v) for v in row] for row in roll],
                    'sign',.010)
            e.surf('loose_gauze_selvedge',[
                     [(a-.041,.915,.137),(a-.037,.915,.265)],
                     [(a+.007,.916,.134),(a+.014,.917,.278)],
                     [(a+.055,.914,.130),(a+.053,.915,.262)]],'sign',.007)
        for i in range(3):
            a=u-.48+.21*i
            e.surf('torn_and_sealed_dressing_packets',[
                [(a,1.286,.19),(a+.17,1.282,.202)],[(a+.013,1.39,.175),(a+.174,1.39,.185)],
                [(a+.026,1.53-.023*(i%2),.143),(a+.146,1.54,.151)]],'sign',.017)
            e.rod('packet_printed_band',[(a+.022,1.405,.189),(a+.152,1.405,.195)],'accent',.009)
        for a,h in ((.31,.21),(.479,.16)):
            x,y,z=e.at(u+a,1.284,.205)
            k.vessel('ribbed_rescue_lotion_vial',x,y,z,[(0,.043),(.022,.053),(h-.046,.054),
                     (h-.026,.023),(h,.025)],'glass',0,12)
            k.vessel('serrated_vial_stop',x,y+h,z,[(0,.024),(.022,.028),(.033,.023)],'iron',0,10)
        e.surf('folded_triangular_rescue_sling',[
              [(u-.40,1.92,.17),(u+.31,1.93,.18)],[(u-.32,1.86,.20),(u+.24,1.86,.218)],
              [(u-.10,1.71,.24),(u-.02,1.73,.251)]],'cloth',.018)
        # Actual crank-and-call handset on wall left of the door to the rescue supplies.
        w=Wall((6.07,3.825),(1,0),(0,-1))
        w.profile('oak_magneto_intercom',-.20,.20,[(1.36,.055),(1.39,.21),(1.47,.24),
                       (1.79,.204),(1.86,.14),(1.87,.046)],'wood')
        w.ring('bell_mouth_bezel',.035,1.694,.226,.083,.070,'brass',.017)
        w.ring('bell_mouth_inner_lip',.035,1.694,.242,.043,.033,'dark',.013)
        w.rod('intercom_bakelite_receiver',[(-.173,1.80,.198),(-.222,1.77,.22),(-.235,1.64,.24),
                    (-.214,1.54,.251),(-.16,1.505,.251)],'dark',.032)
        for a,h in ((-.173,1.803),(-.159,1.50)):
            w.ring('receiver_bell',a,h,.245,.037,.033,'iron',.016)
        w.rod('cloth_insulated_cord',[(-.19,1.52,.21),(-.267,1.33,.183),(-.29,1.16,.18),
                         (-.241,1.08,.194),(-.17,1.13,.18),(-.125,1.37,.13)],'dark',.010)
        for a in (-.11,.12):
            x,y,z=w.at(a,2.0,.078)
            k.vessel('porcelain_double_skirt_insulator',x,y,z,[(0,.018),(.021,.048),(.043,.047),
                (.052,.026),(.066,.045),(.087,.043),(.101,.021)],'glass',0,12)
            w.rod('wire_to_telegraph',[(a,2.08,.082),(a,2.29,.061),
                                       (a+.24,2.45,.052),(a+.41,2.47,.048)],'dark',.009)
        e.ledge('rescue_shift_handover_desk',-.67,.54,.73,.47)
        pages(e,-.22,.74,.273,False)
        # In the washroom, a genuinely used fold-out drying rack and checked flannel.
        n.rod('towel_rail_with_splayed_brackets',[(-.72,1.63,.045),(-.72,1.63,.232),
                          (.66,1.63,.232),(.66,1.63,.045)],'brass',.021)
        n.surf('checked_towel_over_rail',[
            [(u,h+.017*sin(i*1.6),p+(.023 if i%2 else -.01))
             for i,u in enumerate((-.56,-.44,-.23,-.07,.052,.095))]
            for h,p in [(1.135,.24),(1.35,.258),(1.601,.256),(1.653,.232),(1.622,.199),(1.31,.171)]],
               'cloth',.013)
        for j in range(9):
            a=-.55+j*.078
            n.rod('twisted_towel_fringe',[(a,1.14,.25),(a+.009,1.106,.248),
                                   (a+.017*sin(j),1.08+.012*sin(j*2.7),.26)],'sign',.006)
