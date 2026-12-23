"""Standalone masters: open ceramic/timber basin, enclosed WC trapway, reusable bucket.
Local origin is fixture axis on floor. Exterior and interior are connected by radiused rims.
Each style has a different profile/material/fixture rather than a universal tinted cylinder."""
from math import cos,sin,pi
def build(k,name,style,origin):
 ox,oy,oz=origin
 face={'beaver':'wood','redneck':'face','outcast':'body','spacex':'face','neutral':'tile'}[style]
 hardware={'beaver':'brass','redneck':'iron','outcast':'brass','spacex':'iron','neutral':'metal'}[style]
 trim={'beaver':'moss','redneck':'accent','outcast':'iron','spacex':'accent','neutral':'iron'}[style]
 def ring(n,prof,m,segments=32,warp=0):
  # One closed spun shell; never decimate its two rims independently. The explicit local
  # profile includes inside walls and narrows at its drain, with no lid across the mouth.
  hmax=max(prof,key=lambda a:a[1]);ratio=hmax[2]/hmax[1]
  path=[(w,h) for h,w,d,dx,dz in prof]
  if n=='enclosed_trapway':path.extend([(.072,prof[-1][0]),(.072,prof[0][0])])
  if path[0]!=path[-1]:path.append(path[0])
  origin=(ox+hmax[3],-(oz+hmax[4]),oy)
  expr='revolve('+k.fmt(path)+',segs='+str(24 if segments>20 else 16)+') | scale'+k.fmt((1,ratio,1))+' | move'+k.fmt(origin)
  k.emit('fixture_lathing_'+n,expr,m)
 def pipe(n,coords,m,rad):
  k.rod('fixture_'+n,[(ox+x,oy+y,oz+z) for x,y,z in coords],m,rad)
 def orb(h,w,d,shift=0):return (h,w,d,shift,0)
 if name=='sink':
  rim={'beaver':(.326,.211),'redneck':(.293,.211),'spacex':(.317,.223),'outcast':(.305,.227),'neutral':(.296,.21)}[style];w,d=rim
  ring('sink',[(.50,.076,.087,0,.005),(.535,.11,.102,0,.003),(.615,w*.59,d*.68,0,0),(.769,w*.92,d*.97,0,0),(.829,w,d,0,0),(.852,w*.985,d*.99,0,0),(.856,w*.94,d*.92,0,0),(.815,w*.88,d*.87,0,0),(.733,w*.75,d*.72,0,0),(.645,w*.53,d*.47,0,0),(.588,.065,.060,0,0),(.579,.035,.034,0,0)],face,32,.032 if style=='beaver' else 0)
  ring('polished_drain_flange',[orb(.578,.039,.037),orb(.581,.034,.032),orb(.579,.020,.019)],hardware,16)
  for z in (-.009,.009):pipe('drain_slot',[(-.013,.576,z),(.013,.576,z)],hardware,.0025)
  if style=='spacex':
   for j in range(3):pipe('fill_level',[(-.100+j*.023,.779,-.144),(-.084+j*.023,.779,-.144)],trim,.004)
 elif name=='wc':
  ring('enclosed_trapway',[orb(.015,.201,.154,.055),orb(.04,.220,.164,.055),orb(.11,.193,.139,.068),orb(.20,.160,.128,.071),orb(.262,.193,.146,.039),orb(.329,.231,.186,.018)],face,24)
  ring('wc_bowl',[orb(.205,.121,.109,.047),orb(.241,.173,.147,.036),orb(.301,.227,.185,.008),orb(.37,.289,.227,-.012),orb(.431,.308,.241,-.012),orb(.452,.298,.234,-.012),orb(.455,.276,.214,-.012),orb(.420,.251,.192,-.012),orb(.356,.210,.147,.002),orb(.310,.153,.094,.026),orb(.263,.080,.067,.042),orb(.240,.047,.045,.053)],face)
  ring('wc_lift_seat',[orb(.465,.297,.229,-.009),orb(.485,.295,.226,-.009),orb(.493,.277,.211,-.009),orb(.487,.221,.162,-.010),orb(.469,.218,.162,-.010)],trim,32)
  for z in (-.099,.099):pipe('seat_hinge',[(.229,.459,z),(.265,.479,z),(.278,.49,z)],hardware,.013)
 elif name=='pail':
  ring('tool_pail',[orb(.012,.094,.094),orb(.022,.106,.106),orb(.05,.106,.106),orb(.198,.132,.132),orb(.232,.142,.142),orb(.243,.147,.147),orb(.248,.141,.141),orb(.236,.135,.135),orb(.05,.099,.099),orb(.032,.070,.070),orb(.031,.01,.01)],hardware,20)
  pipe('swinging_bail',[(-.137,.227,0),(-.156,.289,0),(-.074,.391,0),(.027,.414,0),(.119,.363,0),(.145,.228,0)],hardware,.007)
