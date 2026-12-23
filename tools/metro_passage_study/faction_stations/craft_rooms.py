"""Public and occupied rooms of rural line operators: objects have a purpose, not just repeated icons."""
from math import sin,cos,pi
def furnished(k,style,room):
 if room=="platform":
  from rural_islands import add
  add(k,style)
 def line(n,arr,m='wood',r=.018): k.rod(n,arr,m,r)
 def hoop(n,x,y,z,rx,ry,m='brass',r=.009):
  line(n,[(x+rx*cos(i*pi/12),y+ry*sin(i*pi/12),z) for i in range(25)],m,r)
 def jar(x,y,z,sz=1.):
  k.vessel('keeper_preserving_crock',x,y,z,[(h*sz,r*sz) for h,r in [(0,.085),(.03,.129),(.18,.15),(.255,.117),(.272,.070),(.299,.077),(.321,.074)]],'moss',.035,15)
  k.vessel('bound_cork',x+.01*sz,y+.317*sz,z,[(0,.073*sz),(.019*sz,.078*sz),(.042*sz,.076*sz)],'face',0,12)
  for sg in (-1,1):
   line('crock_ear',[(x+sg*.105*sz,y+.24*sz,z),(x+sg*.163*sz,y+.24*sz,z),(x+sg*.186*sz,y+.196*sz,z),(x+sg*.174*sz,y+.145*sz,z),(x+sg*.143*sz,y+.131*sz,z)],'moss',.018*sz)
 def folded(x,y,z,w,clr):
  for i in range(3):
   k.sheet('folded_work_flannel',[[(x-w,y+i*.023,z-.13),(x+w-.06,y+i*.023,z-.134)],[(x-w-.015,y+.032+i*.023,z+.095),(x+w+.014,y+.020+i*.023,z+.115)],[(x-w+.026,y+.015+i*.023,z+.145),(x+w,y+.01+i*.023,z+.143)]],clr,.012)
 def canoe(x,y,z,length,w,hang=True):
  # Hollow bark freight trough, side sheer curving up to both ends, with tied thwarts.
  for sg in (-1,1):
   rows=[]
   for i in range(13):
    t=i/12;xx=x+(t-.5)*length;beam=w*(.1+.90*sin(pi*t)**.65);rise=.22*abs(2*t-1)**2.4
    rows.append([(xx,y+rise+.09,z+sg*beam*.14),(xx,y+rise+.12,z+sg*beam*.55),(xx,y+rise+.19,z+sg*beam*.92),(xx,y+rise+.26,z+sg*beam)])
   k.sheet('stitched_bark_hull',rows,'face' if sg<0 else 'wood',.025)
   line('bent_gunwale',[r[-1] for r in rows],'brass',.019)
  for dx in (-.28,0,.28):
   xx=x+dx*length;ww=w*(.10+.90*cos(dx*pi)**.65)
   line('willow_thwart',[(xx,y+.26,z-ww),(xx+.012,y+.25,z),(xx,y+.26,z+ww)],'dark',.023)
   if hang and dx:
    for side in (-1,1):line('sling_rope',[(xx,y+.16,z+ww*.75*side),(xx,y+.40,z+ww*1.12*side),(xx+.04,y+.81,z+ww*.20*side)],'brass',.014)
 def mapboard(x,y,z):
  # Sawn irregular timber relief of the watershed, rivers in relief, bridges and movable gauge flags.
  for j in range(5):
   x0=x-.94+j*.38
   k.along('watershed_backboard',x0,x0+.37,[(y,z),(y+.035,z+.039),(y+.92+.024*sin(j*4),z+.04),(y+.94+.024*sin(j*4),z)],'face' if j%3 else 'wood',.027)
  for i,coords in enumerate([[(-.81,.82),(-.58,.72),(-.48,.63),(-.55,.47),(-.15,.42),(.05,.24),(.22,.20),(.44,.07)],[(.58,.85),(.44,.70),(.45,.57),(.14,.43),(-.08,.40)],[(-.45,.84),(-.30,.64),(-.38,.49)],[(.69,.55),(.39,.47),(.16,.42)]]):
   line('inlaid_river_channel',[(x+a,y+b,z+.060) for a,b in coords],'accent',.033 if not i else .019)
  for dx,dy in [(-.59,.70),(-.35,.43),(.14,.47),(.44,.67)]:
   line('map_pinned_bridge',[(x+dx-.063,y+dy+.038,z+.084),(x+dx+.044,y+dy-.045,z+.084)],'dark',.014)
   k.vessel('memory_marker',x+dx,y+dy+.02,z+.087,[(0,.023),(.056,.026),(.073,.013)],'brass',0,8)
 def signed_panel(x,y,z):
  for a in range(4):
   k.along('painted_enamel_switchboard',x-.76+a*.38,x-.386+a*.38,[(y-.025,z),(y,z+.035),(y+.68,z+.035),(y+.71,z)],'accent',.027)
  for i in range(4):
   u=x-.56+i*.37
   hoop('enameled_instrument_bezel',u,y+.47,z+.074,.087,.087,'brass',.012)
   line('black_switch_needle',[(u-.02,y+.46,z+.081),(u+.045,y+.506,z+.081)],'dark',.006)
   hoop('switch_throw_socket',u,y+.21,z+.078,.027,.027,'dark',.011)
   line('switch_throw_lever',[(u,y+.20,z+.08),(u+.025*(1 if i%2 else -1),y+.263,z+.151)],'iron',.016)
   for j in range(2):line('switch_pin_label',[(u-.061,y+.072-.021*j,z+.057),(u+.066-.015*j,y+.072-.021*j,z+.057)],'face',.006)
 def garment(x,y,z):
  # Sewn resting work jacket, trapezoid shoulders and sagged cloth sleeves rather than a static square.
  for sg in (-1,1):
   rows=[]
   for yy,ww,dd in [(0,.133,.035),(.11,.165,.055),(.40,.158,.095),(.57,.214,.073),(.64,.103,.015)]:
    rows.append([(x+sg*.017,y+yy,z+.055+dd),(x+sg*ww*.55,y+yy-.012,z+.085+dd),(x+sg*ww,y+yy,z+.045+dd)])
   k.sheet('thrown_checkered_jacket',rows,'cloth',.023)
   k.sheet('folded_jacket_sleeve',[[(x+sg*.17,y+.58,z+.085),(x+sg*.24,y+.57,z+.069)],[(x+sg*.19,y+.34,z+.084),(x+sg*.30,y+.31,z+.095)],[(x+sg*.235,y+.14,z+.094),(x+sg*.31,y+.13,z+.074)]],'cloth',.024)
   line('jacket_lapel',[(x+sg*.105,y+.64,z+.056),(x+sg*.122,y+.53,z+.171),(x+sg*.042,y+.41,z+.153)],'dark',.011)
  for i in range(4):line('bone_button',[(x+.016,y+.11+.096*i,z+.124),(x+.016,y+.11+.096*i,z+.138)],'brass',.012)
  line('coat_hanger',[(x-.13,y+.61,z+.066),(x,y+.68,z+.067),(x+.13,y+.61,z+.066)],'wood',.014)
 def shelf(x,y,z,w): k.along('joined_display_shelf',x-w,x+w,[(y,z+.012),(y,z+.39),(y+.037,z+.41),(y+.057,z+.37),(y+.057,z)],'wood',.029)
 if style=='beaver':
  if room=='facilities':
   mapboard(7.85,1.26,-1.16);canoe(9.80,1.36,-.86,1.40,.22)
   for i,(dx,ss) in enumerate([(0,.85),(.29,.66),(.52,.92)]):jar(6.90+dx,.908,-.90,ss)
   folded(7.93,.915,-.82,.15,'cloth');shelf(6.15,1.51,-7.28,.47)
   for i in range(3):jar(5.88+.23*i,1.58,-7.14,.55)
  elif room=='entry':
   mapboard(1.69,1.00,-7.40);canoe(-3.54,2.44,-2.62,2.15,.29)
   shelf(-3.68,1.28,-2.72,.79)
   for i in range(4):jar(-4.14+.27*i,1.349,-2.56,.71+.12*(i%2))
  elif room=='platform':
   for i in range(5):jar(-9.0+i*.26,-5.535,15.92,.80+.10*(i%3))
   canoe(-5.95,-4.76,15.42,2.12,.29)
 elif style=='redneck':
  if room=='facilities':
   signed_panel(7.16,1.28,-1.13);garment(8.67,.67,-1.13)
   shelf(6.34,1.49,-7.28,.42);folded(6.28,1.55,-7.12,.21,'cloth');folded(7.97,.94,-.83,.16,'cloth')
   for i in range(3):
    x=9.09+.18*i
    line('staff_wall_hook',[(x,2.01,-1.25),(x,1.98,-1.13),(x,2.04,-1.10)],'iron',.018)
  elif room=='entry':
   signed_panel(-3.60,1.23,-2.78);garment(2.07,.72,-7.22)
   shelf(-3.57,1.13,-2.73,.79)
  elif room=='platform':
   signed_panel(-9.46,-5.28,15.25);garment(-7.09,-5.69,15.22)
 # Same-sign all around deliberate peripheral furnishings: the station apron and boarding band are still unobstructed.
 def carton(x,y,z,w,h,d,m):
  # Braced transport chest, individual corner straps and carried load, not a featureless box.
  k.along('joined_transport_chest',x-w,x+w,[(y,z-d),(y,z+d),(y+.04,z+d+.018),(y+h-.035,z+d),(y+h,z+d-.045),(y+h,z-d+.025),(y+h-.045,z-d-.014)],m,.023)
  for X in (x-w*.72,x+w*.72):
   line('dray_perimeter_band',[(X,y+.025,z+d+.021),(X,y+h,z+d),(X,y+h+.008,z-d+.035),(X,y+.055,z-d-.018)],'iron',.016)
  for delta in (-.035,.035):
   line('latch',[(x+delta,y+h*.6,z+d+.037),(x+delta,y+h*.73,z+d+.034)],'brass',.011)
 def shade(x,y,z,w,d,sg):
  # Weathered platform canopy scallops and folded return fascia. Corners are anchored to their own fixed timber trestle.
  for xx in (x-w+.08,x+w-.08):
   line('canopy_post',[(xx,y+.02,z+d*sg),(xx-.018,y+1.57,z+d*sg),(xx+.035,y+2.42,z+(d-.016)*sg)],'wood' if style=='beaver' else 'accent',.060)
   line('canopy_knee_brace',[(xx,y+1.86,z+d*sg),(xx,y+2.21,z+(d-.22)*sg),(xx,y+2.43,z+(d-.61)*sg)],'brass' if style=='beaver' else 'wood',.035)
  for i in range(10):
   xx=x-w+(2*w/10)*i;xe=xx+2*w/10+.008
   k.sheet('covered_platform_bay',[[(xx,y+2.44,z),(xe,y+2.44,z)],[(xx-.03,y+2.53,z+.33*d*sg),(xe,y+2.52,z+.33*d*sg)],[(xx,y+2.40,z+.81*d*sg),(xe,y+2.38,z+.81*d*sg)],[(xx,y+2.25,z+(d+.13)*sg),(xe,y+2.26,z+(d+.13)*sg)],[(xx+.022,y+2.15+.04*(i%2),z+(d+.13)*sg),(xe-.023,y+2.13,z+(d+.13)*sg)]],'cloth' if i%2 else ('moss' if style=='beaver' else 'face'),.022)
 def timberseat(x,y,z,w):
  k.along('carved_social_table',x-w,x+w,[(y+.715,z-.28),(y+.68,z-.17),(y+.69,z+.26),(y+.745,z+.33),(y+.778,z+.30),(y+.777,z-.29)],'face',.032)
  for xx in (x-w*.62,x+w*.62):
   for sg in (-1,1):
    line('rooted_table_foot',[(xx+.10*sg,y+.02,z+.23*sg),(xx+.055*sg,y+.18,z+.08*sg),(xx,y+.36,z),(xx+.04*sg,y+.68,z+.15*sg)],'wood',.063)
  for i in (-1,0,1):
   q=x+i*(w*.64);k.vessel('communal_cup',q,y+.784,z+.068*sin(i+1),[(0,.044),(.018,.056),(.112,.075),(.126,.077)],'brass',.025,13)
   k.vessel('bark_trencher',q,y+.782,z-.149,[(0,.061),(.017,.102),(.026,.106)],'moss',0.,12)
  for i,dx in enumerate((-.66,.49)):
   k.vessel('gnawed_seat_stump',x+dx*w,y,z+.74,[(0,.22),(.045,.306),(.12,.237),(.29,.181),(.40,.20),(.419,.195)],'wood',.045,11)
   for zz in [-.09,.07]:line('visible_grain',[(x+dx*w-.115,y+.421,z+.74+zz),(x+dx*w+.12,y+.423,z+.74+zz+.02)],'brass',.007)
 def noticebank(x,y,z,sg,n,m='wood'):
  # Holder containing curled loose sheets with actual relief, separate pins and worn ridges. Meters set for legibility.
  k.along('platform_notice_broadside',x-.75,x+.75,[(y,z),(y+.04,z+.05*sg),(y+.81,z+.05*sg),(y+.87,z)],m,.047)
  for i in range(n):
   dx=x-.64+i*1.25/n;w=1.07/n;dz=z+.088*sg
   k.sheet('paper_in_wall_rack',[[(dx,y+.66,dz),(dx+w,y+.663,dz)],[(dx+.013,y+.44,dz+.009*sg),(dx+w+.010,y+.49,dz+.021*sg)],[(dx+.02,y+.15,dz+.018*sg),(dx+w-.013,y+.16,dz+.061*sg)]],'cloth' if style=='beaver' else 'face',.007)
   for j in range(4):line('daily_entry_ink',[(dx+.036,y+.55-.071*j,dz+.016*sg),(dx+w-.022-.020*(j%2),y+.545-.071*j,dz+.019*sg)],'dark',.006)
 def top(x,y,z,sg,h=1.1):
  for i in range(4):
   off=(i-1.6)*.22
   k.vessel('distinctive_sealed_provision',x+off,y,z+.03*sg,[ (0,.081),(.06,.109),(.18,.116),(.22,.094),(.253,.051),(.276,.05)],'accent' if i%2 else 'brass',.036,13)
 def bigwheel(x,y,z,sg,r):
  for rad,ma,th in [(r,'wood',.054),(r*.92,'brass',.023),(r*.22,'iron',.046)]:
   hoop('industrial_wheel_rim',x,y,z,rad,rad,ma,th)
  for i in range(12):
   a=i*pi/6
   line('industrial_wheel_spoke',[(x+.15*cos(a),y+.15*sin(a),z),(x+r*.94*cos(a),y+r*.94*sin(a),z)],'wood' if style=='beaver' else 'iron',.026)
  line('drive_bearing',[(x,y,z+.11*sg),(x,y,z-.21*sg)],'brass',.071)
 def crossframes(x,y,z,width,sg):
  shelf(x,y+1.42,z,width*.49)
  for dx in (-.45,.45):
   X=x+width*dx
   line('braced_retail_upright',[(X,y+.015,z+.15*sg),(X+.018,y+.83,z+.15*sg),(X-.022,y+1.66,z+.15*sg),(X,y+2.2,z+.15*sg)],'wood',.046)
  for i in range(3):carton(x-width*.34+i*width*.34,y+.02,z+.27*sg,.19,.29,.15,'wood' if i%2 else 'accent')
 if room=='platform':
  y=-6.4
  if style=='beaver':
   shade(-8.39,y,15.10,3.43,1.30,1);timberseat(-4.61,y,17.04,.97)
   carton(-11.49,y+.006,15.67,.43,.45,.32,'wood');carton(-11.32,y+.48,15.67,.27,.25,.23,'moss')
   crossframes(3.55,y,15.19,1.64,1);top(3.53,y+1.50,15.52,1);noticebank(4.10,y+1.73,15.22,1,3)
   timberseat(1.48,y,52.37,1.1);noticebank(-8.20,y+1.35,53.79,-1,3)
   shade(-6.80,y,53.9,1.68,1.29,-1);bigwheel(-2.70,y+.77,53.55,-1,.59)
   for x,z,sc in [(-10.49,17.01,.92),(-5.64,15.79,.65),(3.36,52.55,.88)]:jar(x,y,z,sc)
  else:
   shade(-8.58,y,15.1,2.95,1.03,1);noticebank(-10.38,y+1.28,15.26,1,3,'accent')
   crossframes(-4.80,y,15.18,1.71,1);top(-4.81,y+1.50,15.56,1)
   bigwheel(3.37,y+.98,15.30,1,.77);signed_panel(4.79,y+1.11,15.24)
   for x,z,ww,hh in [(-10.66,16.9,.45,.46),(-11.04,17.38,.29,.35),(5.16,15.82,.38,.38),(-8.88,52.56,.53,.42),(-7.98,52.85,.30,.48)]:
    carton(x,y,z,ww,hh,.27,'wood' if hh>.4 else 'accent')
   shade(3.75,y,53.89,2.20,1.18,-1);noticebank(3.49,y+1.34,53.77,-1,3,'wood')
   for j in range(3):
    x=1.50+j*.4;line('diner_stool_post',[(x,y+.10,16.8),(x,y+.52,16.8)],'iron',.034)
    k.vessel('padded_rail_stool',x,y+.47,16.8,[(0,.13),(.044,.17),(.073,.164)],'cloth',0.,14)
 if room=='facilities':
  if style=='beaver':
   crossframes(7.23,0,3.26,1.54,1);top(7.27,1.50,3.42,1)
   for i in range(3):jar(9.54+i*.34,.02,.99,.83+.17*(i%2))
   bigwheel(9.80,1.25,-1.15,1,.43);noticebank(7.47,1.22,-7.29,1,2)
  else:
   garment(7.28,1.0,3.59);noticebank(7.99,1.31,3.58,-1,3);carton(8.13,0,3.14,.36,.33,.23,'wood')
   noticebank(7.21,1.97,-7.30,1,2);top(10.24,.03,-2.16,-1);carton(10.29,.00,1.24,.28,.35,.17,'accent')
 if room=='entry':
  if style=='beaver':
   timberseat(2.07,0,-6.17,.77);mapboard(-2.61,1.40,-7.41)
   carton(-4.53,0,-5.30,.36,.44,.28,'face');carton(-4.58,.46,-5.31,.27,.32,.21,'wood')
   for x in (-4.65,-4.27):jar(x,0,-4.57,.96)
  else:
   crossframes(-3.17,0,-7.41,1.68,1);top(-3.23,1.50,-7.09,1);noticebank(-3.42,1.91,-7.39,1,3,'accent')
   cartx=3.56;carton(cartx,0,-4.72,.38,.48,.29,'wood');carton(cartx+.42,0,-4.24,.33,.31,.22,'accent')
