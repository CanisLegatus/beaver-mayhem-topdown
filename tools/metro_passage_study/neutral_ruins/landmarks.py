"""Modelled corner-specific failed fixtures and damaged municipal ephemera. Runs in the Sculta author session."""
def poster(name,x,y,z,w,h,sign,material):
 # Actual thin sheet curled off wall with scissored corners, front retaining hardware/chipped lip.
 sheet(name,[[(x-w*.5,y+h*.41,z),(x-w*.49,y-h*.47,z+.021*sign)],[(x-w*.42,y+h*.51,z+.004*sign),(x-w*.44,y-h*.50,z+.016*sign)],[(x+w*.31,y+h*.48,z+.009*sign),(x+w*.31,y-h*.34,z+.043*sign)],[(x+w*.5,y+h*.42,z+.016*sign),(x+w*.46,y-h*.31,z+.082*sign)]],material,.007)
def leak(x,y,z,sign,wide,k):
 rng=random.Random(k)
 for j in range(13):
  dx=rng.uniform(-wide,wide);hi=rng.uniform(1.0,2.52);d=rng.uniform(.035,.18)
  sheet('running_efflorescence', [[(x+dx-d*f,y+t,z+sign*(.10+.005*j/13)),(x+dx+d*f,y+t,z+sign*(.10+.005*j/13))] for t,f in [(0.01,.85),(.20,.75),(.34,.59),(.62,.67),(hi,.28)]],'sludge',.004)
def letterbox(x,y,z,s):
 # Bent expanding steel lattice, soaked leaflets and biofilm unique to this bay.
 for j in range(4):
  hoff=.14+j*.13
  rod('scissor_leaf_A',[(x-.53,y+hoff,z),(x-.22,y+hoff+.38,z+.025*s),(x+.11,y+hoff+.09,z+.037*s),(x+.43,y+hoff+.41,z+.014*s)],'metal',.013)
  rod('scissor_leaf_B',[(x-.53,y+hoff+.39,z),(x-.22,y+hoff+.02,z+.02*s),(x+.11,y+hoff+.38,z+.041*s),(x+.43,y+hoff+.025,z+.014*s)],'metal',.012)
def stoplandmarks():
 wall=15.0
 poster('line_closure_torn_poster',-11.35,-4.47,wall+.085,1.22,1.05,1,'notice')
 poster('rain_seep_tag',-5.22,-5.43,wall+.084,1.8,.80,1,'tag')
 poster('valve_warning',-1.10,-4.84,34.2,.95,.73,-1,'notice')
 poster('far_wall_scratched_tag',-6.1,-5.96,34.23,1.71,.96,-1,'tag')
 leak(-3.60,-7.38,34.22,-1,1.22,682)
 # Ceiling patch with separated iron slats/rebar only along the safe back-wall side. None above active tracks.
 for j in range(6):
  xx=4.18+.28*j
  rod('ceiling_rebar_tail',[(xx,-2.36,15.31),(xx+.03,-2.53,15.32),(xx+.10,-2.72-.11*(j%3),15.43),(xx+.18,-2.81-.13*(j%2),15.69)],'metal',.017)
def hallmarks():
 poster('cashier_queue_warning',2.93,2.05,-7.52,1.28,.88,1,'notice')
 poster('farewall_graffiti',-2.85,1.02,-7.52,1.35,.76,1,'tag')
 leak(4.05,0,-7.56,1,.76,78)
def passmarks():
 # Carcass of a dismantled telephone nook, peeling notice, stopgap welded lattice, heavy seepage.
 for x,z,s in [(26.8,8.65,1),(33.75,11.35,-1)]:
  leak(x,-6.37,z+.002*s,s,.65,23+round(x));poster('damaged_transit_poster',x+.81,-4.92,z+.115*s,.88,.90,s,'notice' if x<30 else 'tag')
 letterbox(28.8,-5.7,8.82,1);breach(29.35,-5.17,8.68,.64,.63,1,25)
 # Site-specific medium mass: plaster blisters and roofing spalls remain within wall and over-head margin.
 for x,z,s in [(26.1,8.66,1),(32.5,11.34,-1)]:
  for j in range(4):
   xx=x+j*.19;yy=-5.31+j*.092
   sheet('peeling_lath', [[(xx-.12,yy,z+.09*s),(xx-.10,yy+.31,z+.091*s)],[(xx+.011,yy-.026,z+.133*s),(xx+.018,yy+.47,z+.099*s)],[(xx+.12,yy+.15,z+.109*s),(xx+.13,yy+.32,z+.094*s)]],'debris',.010)
 # Deepen endpoint/bridge defects with site-specific wet paper and wall tags, beyond headroom clearance.
 poster('blind_corner_graffiti',40,-5.33,8.76,1.17,.77,1,'tag')
 poster('city_exit_notice',2.60,.91,-10.51,.91,.80,1,'notice')
 for i in range(4):
  z=28.7+i*.36
  rod('crossing_broken_feed',[(14.24,-.02,z),(14.26,-.32,z+.07),(14.23,-.52,z+.20),(14.25,-.61,z+.40)],'metal',.017)
