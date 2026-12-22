"""Crafted furniture with original dimensional forms, not symbolic wall decals.
Coordinates local to a single enlarged wall bay: along its face, inward from original lining, height above floor.
Each named site appears ONCE per route (two public sign families untouched).
"""
def dress(g,what):
    sign,h,mid,W=g['sign'],g['half'],g['mid'],g['W']
    sheet,tube,coord,emit,fmt=(g[n] for n in ('sheet','tube','coord','emit','fmt'))
    import math
    from math import pi,cos,sin
    def p(a,b,y):return (mid+a,sign*(h-b),y)
    def sh(name,rows,mat,th=.017):sheet(name,[[p(*pt) for pt in row] for row in rows],mat,th)
    def pipe(name,pts,mat,r=.016):tube(name,[p(*pt) for pt in pts],mat,r)
    def rim(name,x,b,y,rx,rb,mat,r=.014):
        pipe(name,[(x+rx*cos(q*2*pi/16),b+rb*sin(q*2*pi/16),y) for q in range(17)],mat,r)
    def face_ring(name,x,b,y,rx,ry,mat,r=.015):
        pipe(name,[(x+rx*cos(q*2*pi/24),b,y+ry*sin(q*2*pi/24)) for q in range(25)],mat,r)
    def pot(name,x,b,y,shape,mat,flatten=1.0,lean=0.):
        # Horizontal profile lofts in Sculta world coordinates, following intermediate wall returns and surface width.
        sections=[]
        for yy,r in shape:
            ring=[]
            for q in range(14):
                a=2*pi*q/14;pt=coord(*p(x+r*cos(a)+lean*yy,b+r*sin(a)*flatten,y+yy));ring.append((pt[0],pt[1]))
            cent=coord(*p(x,b,y+yy));sections.append((cent[2],ring))
        emit(name,'loft('+fmt(sections)+')',mat)
    def shelf(x1,x2,b,y,front=.38):
        sh('hand_planed_counter',[[(x,b,y+.06),(x,b+front-.04,y+.06),(x,b+front,y+.029),(x,b+front+.002,y),(x,b+.015,y-.018)] for x in (x1,x2)],'face',.028)
        for x in (x1+.105,x2-.105):
            sh('pegged_corbel',[[(x+a,b+.025,y-.31),(x+a,b+.088,y-.275),(x+a,b+front-.05,y-.06),(x+a,b+front-.03,y-.025)] for a in (-.032,.032)],'dark',.031)
    def bracket(x,b,y):
        pipe('forged_hook',[(x,b,y+.1),(x,b+.036,y),(x,b+.105,y-.04),(x,b+.15,y+.018)],'iron',.016)
    if what=='fishmarket':
        # No fish stamps: the fare-side pantry has actual three-dimensional hanging wrapped provisions and baskets.
        shelf(-.77,.75,.062,.78,.39)
        pipe('drying_bough',[(-.74,.22,1.74),(-.49,.25,1.82),(-.13,.23,1.85),(.36,.25,1.83),(.71,.22,1.76)],'dark',.045)
        for i,x in enumerate((-.52,-.13,.30)):
            yy=1.25+.075*(i%2);pipe('flax_fish_tie',[(x-.025,.22,1.82),(x-.014,.239,1.61),(x,.23,yy+.31)],'brass',.010)
            pot('wrapped_catch',x,.23,yy,[(0,.018),(.055,.067),(.16,.103),(.245,.085),(.31,.035)],'accent' if i%2 else 'face',.65,.10)
            for yh,rad in [(.09,.086),(.20,.096)]:rim('provision_cord',x+yh*.1,.23,yy+yh,rad,rad*.66,'dark',.007)
        for i,x in enumerate((-.35,.25)):
            b=.22;by=.855;pot('woven_creel',x,b,by,[(0,.11),(.035,.14),(.145,.168),(.22,.15)],'dark',.64)
            for q in range(5):rim('bundled_willow',x,b,by+.036+.039*q,.144+.015*sin(q*pi/4),(.144+.015*sin(q*pi/4))*.65,'brass' if q%2 else 'accent',.013)
            pipe('bent_creel_handle',[(x-.115,b,by+.21),(x-.083,b,by+.31),(x,b,by+.35),(x+.083,b,by+.31),(x+.115,b,by+.21)],'face',.014)
    elif what=='sluice':
        for x in (-.48,.46):sh('notched_oak_jamb',[[(x+a,b,y) for b,y in ((.05,.35),(.19,.35),(.23,.52),(.18,1.90),(.12,1.98),(.045,1.94))] for a in (-.071,.071)],'face',.028)
        for q in range(5):sh('sluice_leaf',[[(x,.103,.38+q*.17),(x,.130,.40+q*.17),(x,.145,.50+q*.17),(x,.106,.54+q*.17)] for x in (-.44,.42)],'accent',.029)
        face_ring('capstan_rim',.026,.31,1.44,.31,.31,'dark',.045)
        for q in range(7):
            a=q*2*pi/7;pipe('hand_hewn_spoke',[(.026+.05*cos(a),.31,1.44+.05*sin(a)),(.026+.285*cos(a),.31,1.44+.285*sin(a))],'face',.026)
        pipe('wheel_axle',[(.026,.02,1.44),(.026,.38,1.44)],'brass',.062)
        pipe('drum_rope',[(-.02,.08,1.47),(-.09,.07,1.30),(-.10,.08,.91)],'brass',.023)
        for x in (-.67,.67):pipe('water_level_staff',[(x,.12,.43),(x+.006,.12,1.92)],'face',.026)
        for q in range(7):pipe('depth_notch',[(.64,.144,.49+q*.16),(.73 if q%2==0 else .705,.144,.49+q*.16)],'iron',.009)
    elif what=='keeper':
        shelf(-.75,.74,.065,.88,.36)
        for i,x in enumerate((-.46,.08)):
            by=.96;b=.22;pot('birch_oil_flask',x,b,by,[(0,.09),(.026,.129),(.20,.134),(.25,.101),(.28,.047),(.33,.043)],'face' if i==0 else 'accent',.70)
            for yy in (.044,.199):rim('stitched_bark_band',x,b,by+yy,.134,.093,'dark',.012)
            pot('cork',x,b,by+.331,[(0,.040),(.042,.046)],'dark',.70)
        for q,x in enumerate((-.5,-.23,.04,.32,.54)):
            length=.19+.07*(q%3);pipe('drying_wicks',[(x,.12,1.72),(x+.03,.175,1.57),(x+.076,.18,1.53-length)],'brass',.012)
        pipe('wick_rail',[(-.63,.13,1.71),(.65,.13,1.72)],'dark',.033)
    elif what=='cloak':
        # Draped tartan chore jacket, a real collar/lapel and curved sleeves. Physically woven plaid lines follow front folds.
        shelf(-.68,.74,.06,.56,.31)
        for x in (-.49,.03,.44):bracket(x,.09,1.84)
        sh('scarlet_work_jacket',[[(-.40,.17,1.08),(-.39,.14,1.47),(-.41,.10,1.76)],[(-.24,.23,1.04),(-.22,.22,1.52),(-.28,.13,1.79)],[(-.05,.17,1.07),(-.10,.19,1.58),(-.12,.15,1.87)],[(.14,.21,1.03),(.13,.21,1.55),(.12,.15,1.83)],[(.31,.15,1.06),(.29,.18,1.50),(.28,.11,1.72)]],'body',.025)
        for i in range(5):
            y=1.13+.135*i;pipe('plaid_weft',[(-.38,.19,y),(-.23,.248,y-.014),(-.06,.204,y+.016),(.14,.238,y-.010),(.28,.190,y+.01)],'dark' if i%2==0 else 'brass',.010)
        for x,b in ((-.27,.243),(-.09,.211),(.11,.237),(.25,.201)):
            pipe('plaid_warp',[(x+.010,b,1.08),(x,b,1.29),(x+.013,b-.003,1.52),(x-.022,b-.030,1.74)],'dark',.011)
        for sg,xx in ((-1,-.38),(1,.29)):
            sh('hanging_sleeve',[[(xx+.030*sg,.14,1.77),(xx+.092*sg,.14,1.72)],[(xx+.163*sg,.17,1.58),(xx+.271*sg,.164,1.55)],[(xx+.156*sg,.233,1.33),(xx+.242*sg,.225,1.30)],[(xx+.199*sg,.235,1.22),(xx+.255*sg,.230,1.22)]],'body',.045)
        for sg in (-1,1):
            sh('turned_collar',[[(sg*.06,.186,1.87),(sg*.14,.16,1.82)],[(sg*.085,.239,1.73),(sg*.218,.182,1.78)]],'face',.019)
        for x in (.47,.64):pot('oilskin_boot',x,.23,.626,[(0,.074),(.04,.087),(.12,.082),(.23,.065)],'iron',1.25,.04)
    elif what=='clock':
        # Shift clock with bonnet, minute ticks, hands, winding chain and individually cut brass check-out tags.
        x=-.22;y=1.55
        face_ring('ebonised_clock_bezel',x,.174,y,.285,.285,'dark',.056)
        face_ring('brass_clock_inner',x,.18,y,.260,.260,'brass',.020)
        for j in range(12):
            q=j*pi/6;pipe('mil_shift_index',[(x+.206*sin(q),.185,y+.206*cos(q)),(x+.241*sin(q),.185,y+.241*cos(q))],'face',.011)
        for hh,dy in ((.13,.072),(-.127,.126)):pipe('hands',[(x,.197,y),(x+hh,.201,y+dy)],'brass',.013)
        for q in range(5):
            xx=.27+(q%3)*.10; yy=1.57-.19*(q//3)
            sh('clocking_tag',[[(xx-.030,.13,yy-.077),(xx-.029,.12,yy+.011)],[(xx,.145,yy-.09),(xx,.122,yy+.03)],[(xx+.034,.129,yy-.07),(xx+.029,.12,yy)]],'brass' if q%2 else 'accent',.009)
        for xh in (-.265,-.165):pipe('regulator_chain',[(xh,.12,1.23),(xh+.008,.12,1.10),(xh+.007,.127,1.00)],'brass',.008)
    elif what=='lunch':
        shelf(-.69,.75,.06,.88,.38)
        for i,x in enumerate((-.34,.11)):
            by=.954;b=.24
            for z,ra in [(0,.106),(.029,.121),(.126,.124),(.157,.117)]:
                if z==0:continue
            pot('enamel_lunch_pail',x,b,by,[(0,.105),(.028,.12),(.142,.122),(.164,.126),(.181,.099)],'accent' if i==0 else 'iron',.72)
            pipe('wire_bail',[(x-.109,b,by+.13),(x-.092,b,by+.25),(x-.052,b,by+.28),(x+.064,b,by+.28),(x+.099,b,by+.24),(x+.109,b,by+.13)],'brass',.010)
        x=.50;pot('thermos',x,.20,.958,[(0,.070),(.034,.079),(.20,.073),(.228,.050),(.260,.056)],'face',.84)
        for x in (-.42,-.07,.31):
            bracket(x,.08,1.67)
