"""Continuous opaque structural return walls, abutments, track tunnels and stringers for complete station study."""
def shaft_sills():
 for sg in (-1,1):
  # The stair tread is 3.36 m wide but the shaft is 4.28 m. Sculpt the skirt and intermediate ledge, not empty side air.
  sheet('solid_stringer', [[(sg*x,-6.4*t+y,4.+12*t) for x,y in [(1.57,-.23),(1.72,-.23),(1.72,.16),(1.81,.22),(2.14,.28),(2.19,.25)]] for t in (0,1)],'metal',.12)
 # Produce a continuous roadbed under each riser. No subpixel grey slit at irregular riser heights.
 sheet('concrete_stair_backing', [[(-2.20,-6.4*t-.34,4.+12*t),(2.20,-6.4*t-.34,4.+12*t)] for t in (0,1)],'concrete',.16)
def platformshell():
 # Whole enclosure above crossing rises to clear fully enclosed approved overhead passage. The opaque cap extends beyond both side walls.
 along('vault_crown',-34,34,[(Y+6.85,14.55),(Y+7.86,16.75),(Y+8.20,19.5),(Y+8.40,26.2),(Y+8.54,34.5),(Y+8.40,42.80),(Y+8.20,49.5),(Y+7.86,52.25),(Y+6.85,54.45)],'concrete',.19)
 for z,sg in [(14.64,1),(54.36,-1)]:
  along('upper_transom',-34,34,[(Y+3.8,z),(Y+4.4,z-.04*sg),(Y+6.0,z-.12*sg),(Y+7.38,z+.12*sg)],'concrete',.18)
 for x,sg in [(-14.35,1),(14.35,-1)]:
  # Narrow access into paid galleries stays open and expands into a physically walled landing beyond the platform.
  for z0,z1 in [(17.85,26.33),(42.67,51.15)]:
   across('platform_end_returns',z0,z1,[(x,Y-.28),(x+.12*sg,Y+.07),(x+.12*sg,Y+1.48),(x+.09*sg,Y+1.64),(x,Y+3.76),(x+.18*sg,Y+4.15)],'tile',.13)
  for z0,z1 in [(14.62,18.3),(50.7,54.38)]:
   xfg=20.0 if x>0 else -20.
   along('side_gallery_landing',min(x,xfg)-1.44,max(x,xfg)+1.44,[(Y-.08,z0),(Y-.013,z0+.05),(Y-.013,z1-.05),(Y-.08,z1)],'floor',.13)
   along('side_gallery_lid',min(x,xfg)-1.44,max(x,xfg)+1.44,[(Y+3.70,z0),(Y+3.86,z0+.20),(Y+3.86,z1-.20),(Y+3.70,z1)],'concrete',.12)
   for ze in [z0,z1]:
    # Leave U mouth, centred at +/-20 and the deck mouth z16.18 or its reflection. Other landing is closed as a standalone boundary.
    near=z0<30;open_mouth=(x>0 and near and ze==z0)
    if open_mouth:
     wallpanel(min(x,xfg),xfg-1.32,Y,ze,3.8,1)
    else:wallpanel(min(x,xfg)-1.37,max(x,xfg)+1.37,Y,ze,3.8,1 if ze==z0 else -1)
   outer=xfg+(1.40 if x>0 else -1.40);across('side_gallery_return',z0,z1,[(outer,Y-.08),(outer,Y+3.98)],'tile',.11)
 # Behind both running tracks form actual cast segmental bores with bent service continuation, not a single black polygon.
 for x,sg in [(-14.2,-1),(14.2,1)]:
  for cz in (29.32,39.68):
   # Joining bulkhead around a continuous opening. A second arch at a deeper sightline forms concentric silhouettes.
   # Rolling-stock swept volume (all five 4.7.2 production consists including door steps).
   # Gauge relative to rail center: z +/-3.35, y [-1.45,+3.84]. Geometrically OPEN on all approaches.
   # Shoebox lower haunches keep overhanging lamps and the tallest rooftop gear inside the arch.
   half=3.56; spring=4.04; rise=.65
   for lo,hi in [(cz-4.17,cz-half),(cz+half,cz+4.17)]:
    across('tunnel_spandrel',lo,hi,[(x,Y-1.6),(x,Y+4.82)],'concrete',.14)
   for i in range(12):
    a0=i*pi/12;a1=(i+1)*pi/12
    sheet('spandrel_fan',[[(x,Y+spring+rise*sin(a),cz-half*cos(a)),(x,Y+4.95,cz-half*cos(a))] for a in (a0,a1)],'concrete',.12)
   for k in range(7):
    a=x+sg*k*2.7;b=a+sg*2.7
    profile=[(Y-1.60,cz-half),(Y+.04,cz-half)]+[(Y+spring+rise*sin(q*pi/12),cz-half*cos(q*pi/12)) for q in range(13)]+[(Y+.04,cz+half),(Y-1.60,cz+half)]
    along('bore_segment',min(a,b)-.008,max(a,b)+.008,profile,'iron' if k%3==2 else 'concrete',.085)
    along('cast_bore_rib',min(a,a+.12*sg),max(a,a+.12*sg),[(y-.025 if y>Y+.11 else y,cz+(z-cz)*.992) for y,z in profile],'iron',.045)
   end=x+sg*18.9
   along('ballast_return',min(x,end)-.14,max(x,end)+.14,[(Y-1.69,cz-half),(Y-1.64,cz),(Y-1.69,cz+half)],'concrete',.08)
   # No cap, side dress and T-junction ends outside train bores remain unchanged.
  # Dark enclosure above the portals and crumbling central spine. Main pair of rail bores remains entirely open.
  for z0,z1 in [(14.42,26.25),(26.25,43.),(43.,54.58)]:
   across('vault_end',z0,z1,[(x,Y+4.97),(x+.024*sg,Y+6.23),(x+.22*sg,Y+8.77)],'concrete',.16)
  across('central_spine',32.45,36.55,[(x,Y-1.21),(x,Y+4.42)],'concrete',.18)
 for a,b in [(-14.36,6.83),(14.51,16.2)]:
  along('track_soffit',a,b,[(Y+4.24,25.9),(Y+4.32,27.3),(Y+4.42,30.2),(Y+4.36,34.5),(Y+4.42,38.8),(Y+4.32,41.7),(Y+4.24,43.10)],'concrete',.14)
 for zz in (24.70,44.30):
  along('bridge_return_arch',6.82,14.7,[(Y+6.86,zz-.19),(Y+7.63,zz-.09),(Y+8.12,zz+.05),(Y+8.27,zz+.19)],'concrete',.12)
