def tenement():
 # One architect-authored municipal block along the distant street: a weather-bleached housing estate,
 # glazed staircase, projecting balconies, chimneys, aerials and laundry, not a row of cubes.
 profile('five_floor_brick_envelope',0,.01,0,[(0,14.4,4,.09),(.36,14.62,4.14,.11),(.46,14.46,4.04,.09),(7.81,14.46,4.04,.09),(7.95,14.68,4.21,.12),(8.05,14.79,4.23,.12)],'leather')
 for j in range(4):
  y=.61+j*1.76
  slab('storey_header',0,y+1.57,2.053,14.55,.18,.083,'walnut',.025)
  for i in range(9):
   x=(i-4)*1.48-.04
   slab('rebated_frame',x,y,2.05,.94,.13,1.22,'cream',.015)
   slab('street_facing_glazing',x,y+.065,2.133,.821,.04,1.07,('ink','ebony','ochre','ink','honey')[(i*3+j*7)%5],.006)
   slab('window_crossbar',x,y+.768,2.163,.832,.035,.038,'cream',.005)
   slab('asymmetric_wood_mullion',x+.134,y+.065,2.164,.036,.035,1.07,'cream',.004)
   slab('storm_sill',x,y-.025,2.13,1.04,.28,.053,'steel',.009)
   if i in (0,3,7) and j>0:
    slab('precast_projecting_balcony',x,y-.021,2.39,1.26,.75,.095,'leather',.027)
    slab('folded_balcony_front',x,y+.073,2.742,1.19,.054,.53,'ink' if i==3 else 'honey',.016)
    rod('balcony_return_rail',[(x-.595,y+.68,2.04),(x-.595,y+.68,2.75),(x+.595,y+.68,2.75),(x+.595,y+.68,2.04)],'ebony',.022)
    for sx in (-.57,.57):rod('balcony_leg',[(x+sx,y+.074,2.75),(x+sx,y+.68,2.75)],'steel',.018)
 for x in (-5.85,.56,4.1):
  profile('splayed_chimney_crown',x,8.0,.62,[(0,.49,.56,.05),(.58,.47,.54,.04),(.61,.58,.67,.06),(.71,.61,.69,.07)],'walnut')
 for x in [-3.6,2.5]:
  rod('aerial_mast',[(x,8.0,1.01),(x+.07,9.24,1.01)],'ebony',.026)
  for j in range(3):rod('vhf_element',[(x-.54+j*.07,9.10-j*.066,1.14+j*.16),(x+.44-j*.06,9.10-j*.066,1.14+j*.16)],'steel',.015)
def salvage():
 # Racks, wheeled cage, strapped salvaged radiator, curled hoses and yard scale, at boundary outside sack area.
 for x in (-1.38,1.38):
  for z in (-.55,.55):profile('racking_reinforced_foot',x,.01,z,[(0,.18,.16,.022),(.08,.11,.11,.016),(1.85,.10,.10,.016)],'steel')
 for y in (.16,.9,1.76):
  slab('scrap_depot_ribbed_shelf',0,y,0,2.86,1.18,.09,'walnut',.06)
 for i in range(10):
  x=-.82+i*.085
  profile('cast_iron_radiator_section',x,.30,.34,[(0,.053,.13,.023),(.045,.080,.19,.031),(.42,.075,.19,.033),(.49,.042,.13,.021)],'leather')
 for i in range(4):
  x=.23+i*.25
  lathe('salvage_tins',x,.995,.27,[(0,.093),(.024,.116),(.25+i%2*.09,.109),(.279+i%2*.09,.118),(.289+i%2*.09,.09)],'cream' if i==1 else 'steel',14)
 for j in range(3):
  rod('tyre_recovery_coil',[(.67+(.29+j*.016)*cos(t*pi/14),.56+(.26+j*.014)*sin(t*pi/14),.57+.026*j) for t in range(29)],'ebony',.035)
 for x in (-.62,.45):rod('shelf_end_brace',[(x-.51,.26,-.47),(x+.49,1.72,-.47)],'steel',.024)
models.update({'street_tenement':tenement,'yard_salvage':salvage})
def bike():
 # Commissary's step-through roadster leaning against a rack, not an interactive vehicle.
 def wheel(cx):
  cy=.34
  def rr(r,depth):return [(cx+r*cos(t*pi/16),cy+r*sin(t*pi/16),depth) for t in range(33)]
  rod('pneumatic_tyre',rr(.323,0.),'ebony',.023)
  rod('rolled_wheel_rim',rr(.303,0.),'steel',.008)
  for i in range(16):
   a=i*pi/8
   rod('galvanized_spoke',[(cx+.031*cos(a+.8),cy+.031*sin(a+.8),.025*(1 if i%2 else -1)),(cx+.296*cos(a),cy+.296*sin(a),0)],'steel',.004)
  rod('hub_spindle',[(cx,cy,-.061),(cx,cy,.062)],'steel',.021)
 for x in (-.57,.57):wheel(x)
 for arr in [[(-.57,.34),(-.19,.309),(-.30,.72),(-.57,.34)],[(-.30,.72),(-.22,.565),(-.01,.44),(.29,.70),(.35,.76)],[(-.19,.309),(.19,.42),(.38,.78)]]:
  rod('brazed_low_step_frame',[(x,y,.0) for x,y in arr],'ink',.023)
 for v in (-1,1):
  rod('blade_fork',[(.35,.76,0),(.38,.66,v*.05),(.48,.43,v*.05),(.57,.34,v*.057)],'ink',.017)
  rod('chainstay', [(-.57,.34,v*.064),(-.19,.309,v*.063)],'ink',.014)
 rod('chrome_handlebar',[(.36,.74,0),(.32,.89,0),(.27,.905,-.19),(.204,.90,-.23)],'steel',.014)
 rod('opposite_handle',[(.27,.905,-.18),(.31,.91,0),(.27,.905,.18),(.204,.90,.23)],'steel',.014)
 rod('saddle_post',[(-.30,.70,0),(-.33,.81,0)],'steel',.016)
 profile('leather_saddle',-.326,.798,0,[(0,.214,.10,.045),(.042,.229,.132,.055),(.062,.177,.09,.04)],'leather')
 rod('parcel_carrier',[(-.79,.673,-.085),(-.44,.673,-.085),(-.44,.673,.085),(-.79,.673,.085),(-.79,.673,-.085)],'steel',.009)
 for v in (-1,1):rod('carrier_stay',[(-.57,.34,.06*v),(-.72,.668,.086*v)],'steel',.007)
 for x in (-.74,.06):
  rod('bent_cycle_rack',[(x,0,-.17),(x,.545,-.17),(x,.59,-.116),(x,.59,.22),(x,.538,.27),(x,0,.27)],'ochre',.023)
models['yard_roadster']=bike
