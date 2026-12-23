"""Supplemental fitted geometry. All surfaces authored through Sculta, no reflected GLB or Godot box art."""
from pathlib import Path
import math,sys,os,importlib.util
P=Path(__file__).parent;R=P.parent/'neutral_ruins';STYLE=sys.argv[1];spec=importlib.util.spec_from_file_location('kernel',R/'author_ruins.py');k=importlib.util.module_from_spec(spec);spec.loader.exec_module(k)
style_pal={'beaver':['725038','bb8e58','3f3930','648352','ffc16c','9e7644','392f24','8f6c3e','607e55','b79e75','a3b8a2','dbc8a7'],'redneck':['8c4d39','d1af82','424749','52746a','ffd593','ad9060','38322c','855634','69594c','a34b42','95b7b2','e9dcb7'],'spacex':['a5b3bb','d9e3df','454e54','657b86','a4e7e1','b89a6b','282f35','78756a','658976','57727a','678995','c9dfdd'],'outcast':['49464a','898282','382c31','84383e','f7aa6c','a08b61','282529','5b463c','6f6b51','693843','6c4854','a79a79']}
if STYLE!='neutral':
 names=['body','face','iron','accent','glow','brass','dark','wood','moss','cloth','glass','sign'];k.styles.update({a:(c,.73,.47 if a in ('iron','brass') else .04) for a,c in zip(names,style_pal[STYLE])}); B='wood' if STYLE=='beaver' else 'body';F='wood' if STYLE=='beaver' else 'face';M='brass';G='glow';A='accent';D='dark'
else:B='concrete';F='tile';M='metal';G='light';A='paint';D='iron'
Y=-6.4
for side,tag in [(1,'east'),(-1,'west')]:
 k.begin('shutter_'+tag);cx=20*side;z=14.62
 # Fitted ribbed safety bulkhead closes the unused portal, not the route next to it.
 k.along('structural_deck_shutter',cx-1.42,cx+1.42,[(Y-.025,z-.04),(Y+.04,z+.05),(Y+2.55,z+.05),(Y+2.75,z-.04)],B,.09)
 for i in range(12):
  y=Y+.08+i*.216;k.along('rebated_shutter_lath',cx-1.35,cx+1.35,[(y,z+.10),(y+.024,z+.16),(y+.16,z+.16),(y+.182,z+.10)],F,.045)
 for x in [cx-1.37,cx+1.37]:k.rod('shutter_lug',[(x,Y+.03,z+.12),(x,Y+2.73,z+.12)],M,.045)
 k.rod('head_signage_trim',[(cx-1.26,Y+2.50,z+.15),(cx+1.26,Y+2.50,z+.15)],A,.035)
 for x in [cx-.35,cx+.35]:k.rod('closed_latch',[(x,Y+1.1,z+.13),(x,Y+1.13,z+.22),(x+.16,Y+1.15,z+.22)],M,.025)
 # The authentic galleryjoint header is fitted per side, no negative scale.
 k.begin('galleryjoint_'+tag);lo,hi=cx-1.42,cx+1.42
 k.along('structural_deck_gallery_transom',lo,hi,[(Y+2.70,z-.18),(Y+2.73,z+.22),(Y+2.99,z+.26),(Y+3.89,z-.14)],B,.10)
 for x in [lo+.03,hi-.03]:k.rod('gallery_reveal',[(x,Y+2.67,z-.17),(x,Y+2.71,z+.18),(x,Y+3.87,z+.10)],M,.045)
# Dedicated transit walkway follows the runtime Direct.elevation and width.
k.begin('direct');X=4.;breaks=[3.84,18.,31.,41.78,50.60,51.10]
def elev(z):return Y*max(0,min(1,(z-41.78)/(50.60-41.78)))
# A covered, sealed section follows the existing terminal path in both directions.
profile=[(-1.075,0),(-1.075,1.66),(-1.064,1.95),(-.91,2.18),(-.63,2.32),(.63,2.32),(.91,2.18),(1.064,1.95),(1.075,1.66),(1.075,0)]
for a,b in zip(breaks,breaks[1:]):
 k.sheet('structural_deck_direct_vault',[[(X+u,elev(z)+h,z) for u,h in profile] for z in [a,b]],B,.065)
 k.sheet('structural_deck_direct_walk',[[(X+u,elev(z)+h,z) for u,h in [(-1.075,-.09),(-.98,-.015),(.98,-.015),(1.075,-.09)]] for z in [a,b]],D,.09)
 for sg in [-1,1]:k.rod('continuous_direct_handrail',[(X+sg*.98,elev(z)+.88,z) for z in [a,b]],M,.04)
for i in range(23):
 z=4.2+i*2.00; y=elev(z);k.sheet('ribbed_station_bent_direct',[[(X+u,y+h,zz) for u,h in profile[1:-1]] for zz in [z-.045,z+.045]],M,.046)
 k.rod('direct_fitted_luminaire',[(X-.48,y+2.26,z),(X+.48,y+2.26,z)],G,.025)
 for sg in [-1,1]:k.sheet('walking_lane_flank',[[(X+sg*u,elev(zz)+.008,zz) for u in [.88,.95]] for zz in [z-.40,z+.40]],A,.006)
 # Textured non-slip treads across the whole floor, not sparse detail.
 for j in range(4):
  zz=z-.75+j*.40;k.sheet('walking_plank_direct',[[(X-.92,elev(v)+.012,v),(X+.92,elev(v)+.012,v)] for v in [zz,zz+.32]],F,.015)
# Continuous vault flanks and the end return cap close any sky seam outside the fitted active shaft.
crown=[(Y+6.85,14.55),(Y+7.86,16.75),(Y+8.20,19.5),(Y+8.40,26.2),(Y+8.54,34.5),(Y+8.40,42.80),(Y+8.20,49.5),(Y+7.86,52.25),(Y+6.85,54.45)]
for xa,xb in [(2.8,3.04),(4.96,5.2)]:k.along('vault_crown_direct_flank',xa,xb,crown,B,.19)
k.along('structural_deck_exit_crown',2.8,5.2,[(Y+8.06,50.9),(Y+7.86,52.25),(Y+6.85,54.45)],B,.19)
k.along('coffered_ceiling_direct_exit',2.8,5.2,[(Y+4.08,51.10),(Y+4.18,53.42),(Y+3.92,54.40)],B,.16)
# Separate closure of unused terminal opening.
k.begin('direct_shutter');z=3.98
k.along('structural_deck_direct_shutter',2.92,5.08,[(0,z),(2.42,z),(2.44,z-.05)],B,.08)
for i in range(7):k.rod('direct_shutter_rib',[(3.03,0.12+i*.32,z-.06),(4.97,0.12+i*.32,z-.06)],M,.029)
k.begin('direct_cover');
# Reconstruct coffered slab where shaft crosses overhead if no direct line exists.
k.along('vault_crown_direct_cover',2.8,5.2,crown,B,.19)
for lo,hi in [(14.58,26.23),(42.77,54.42)]:k.along('coffered_ceiling_direct_cover',2.8,5.2,[(Y+3.91,lo),(Y+4.16,lo+.60),(Y+4.16,hi-.60),(Y+3.91,hi)],B,.16)
k.along('track_soffit_direct_cover',2.8,5.2,[(Y+3.91,25.9),(Y+4.05,27.3),(Y+4.18,30.2),(Y+4.12,34.5),(Y+4.18,38.8),(Y+4.05,41.7),(Y+3.91,43.10)],B,.14)
# The bend is physically blind for the complete entering passenger silhouette, even from the far-left vestibule.
# This is a sculpted architectural return (not a ray-blocker). NPC center route x=.44 remains clear.
k.begin('city_jamb')
k.across('structural_deck_city_return',-8.94,-8.40,[(.985,0),(.985,.10),(.985,2.35),(.985,2.55)],B,.085)
k.across('city_return_dado',-8.94,-8.40,[(.938,.06),(.928,.10),(.924,.90),(.932,.97),(.950,1.0)],F,.025)
k.across('city_return_moulded_band',-8.94,-8.40,[(.928,.97),(.918,1.01),(.922,1.05),(.938,1.09)],M,.022)
k.across('city_return_lintel',-8.94,-8.40,[(.95,2.30),(.94,2.35),(.96,2.49),(.985,2.55)],M,.026)
k.rod('city_return_rebated_edge',[(.927,.06,-8.93),(.927,1.0,-8.93),(.947,2.36,-8.93)],M,.025)
if STYLE=='beaver':
 for i in range(7):
  y=.12+i*.32;k.across('city_jamb_rounded_hewn_log',-8.91,-8.42,[(.936,y),(.915,y+.07),(.903,y+.16),(.916,y+.25),(.936,y+.31)],B,.025)
elif STYLE=='spacex':
 k.across('city_jamb_inset_luminaire',-8.93,-8.40,[(.928,1.28),(.921,1.34),(.925,1.38)],G,.014)
elif STYLE=='neutral':
 k.breach(.986,1.32,-8.93,.15,.25,-1,205)
else:
 for y in [1.32,1.74,2.12]:k.rod('city_return_band',[(.937,y,-8.92),(.937,y,-8.42)],A,.018)
if STYLE=='neutral':
 k.begin('passagedress_west')
 # Procedurally re-authored debris and stains in western U; independent seeds, no mirrored text or litter replicas.
 for x,z,seed,ax in [(-27,10,190,1),(-35.5,10,193,1),(-20,13.3,196,0),(-40,12.4,199,0)]:
  side=-1 if seed%2 else 1;off=1.20;xx=x+(off*side if not ax else 0);zz=z+(off*side if ax else 0)
  k.junk(xx,Y+.026,zz,13,seed,(.30,.07) if ax else (.07,.32));k.stains(xx,Y+.025,zz,seed,.48)
 for j,(x,z) in enumerate([(-30.9,8.67),(-34.6,11.33)]):
  sg=1 if j==0 else -1;k.breach(x,Y+1.26,z,.89,.53,sg,195+j)
  for i in range(3):k.rod('failed_feeder',[(x-.72,Y+2.23+i*.042,z+.13*sg),(x-.43,Y+2.12+i*.042,z+.153*sg),(x+.14,Y+1.94+i*.041,z+.16*sg),(x+.74,Y+2.12+i*.042,z+.13*sg)],'iron',.015)
k.finish()
