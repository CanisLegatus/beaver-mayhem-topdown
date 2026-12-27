extends RefCounted
## Local charts use true metres east/north relative to the port berth.
const Bed=preload("res://scripts/jobs/maritime/bathymetry.gd")
const LIMIT:=20000.
const MIN_NORTH:=-900.
const POT_MAX:=4
const SOAK:=28.
const WINCH:=4.0
const BERTH_RADIUS:=14.0
const STOCK:=[&"crab", &"cod", &"haddock"]
const DRAFT:=1.52
const WAVE_DIR:= [Vector2(.315,.949),Vector2(-.900,.436),Vector2(.755,.656),Vector2(.990,-.141),Vector2(-.469,-.883),Vector2(.591,-.807)]
const WAVE_SCALE:=[.47,.26,.12,.065,.17,.052]
const WAVE_LENGTH:=[22.,10.,5.6,3.8,31.,7.1]
var p:=Vector2.ZERO
var berth:=Vector2.ZERO
var campaign_berth:=Vector2(103200.,-1360.)
var voyage_id:=0
var heading:=0.
var rudder:=0.
var throttle:=0.
var speed:=0.
var fuel:=60.
var fuel_capacity:=60.
var hull:=100.
var elapsed:=0.
var sea_state:=.22
var sea_target:=.22
var swell_timer:=0.
var engine_health:=1.
var weather_seed:=49
var docked:=true
var pots:Array[Dictionary]=[]
var cargo:Dictionary={}
var pending:Dictionary={}
var haul_serial:=0
var work_id:=-1
var work_time:=0.
var fish_work:=0.
var hazard_cooldown:=0.
var incident:=""
var berth_obstacles:Array[Rect2]=[]
var last_sale:Dictionary={}
var ship_id:="starter"
var prices:Dictionary={}
var port_id:="north_main"

func setup(info:Dictionary)->void:
 var received:Variant=info.get("berth",Vector2.ZERO)
 if received is Vector2:berth=received
 var world:Variant=info.get("campaign_berth",campaign_berth)
 if world is Vector2:campaign_berth=world
 voyage_id=int(info.get("voyage_id",0))
 p=berth
 fuel_capacity=clampf(float(info.get("fuel_capacity",60.)),1.,1000.)
 fuel=clampf(float(info.get("fuel",fuel_capacity)),0.,fuel_capacity)
 hull=clampf(float(info.get("hull",100.)),0.,100.)
 weather_seed=int(info.get("weather_seed",49))
 ship_id=String(info.get("vessel_id","starter"))
 port_id=String(info.get("port_id","north_main"))
 var saved_clock:=maxf(0.,float(info.get("sea_clock",0.)))
 elapsed=saved_clock
 var saved_pots:Variant=info.get("remaining_pots",[])
 if saved_pots is Array:
  for pot in saved_pots:
   if not (pot is Dictionary and pot.get("position") is Vector2 and pot.has("id") and pot.has("since")) or pots.size()>=POT_MAX:continue
   var position:Vector2=pot.position
   if not in_domain(position-berth):continue
   haul_serial=maxi(haul_serial,int(pot.id))
   pots.append({"id":int(pot.id),"position":position,"since":clampf(float(pot.since),0.,elapsed),"bed":bathymetry(position)})
 var unit:float=clampf(float(info.get("price_per_kg",7.)),0.,10000.)
 prices={STOCK[0]:unit,STOCK[1]:unit*.67,STOCK[2]:unit*.51}
 var received_prices:Variant=info.get("prices",{})
 if received_prices is Dictionary:
  for key in STOCK:
   if received_prices.has(key):prices[key]=clampf(float(received_prices[key]),0.,10000.)

static func in_domain(en:Vector2)->bool:
 return absf(en.x)<=LIMIT and en.y>=MIN_NORTH and en.y<=LIMIT

static func clamp_domain(en:Vector2)->Vector2:
 return Vector2(clampf(en.x,-LIMIT,LIMIT),clampf(en.y,MIN_NORTH,LIMIT))

func world_position()->Vector2:
 var en:=p-berth
 return campaign_berth+Vector2(en.x,-en.y)

# Calibrated game small-vessel economy (FAO nonlinear power/consumption).
# Keep speed and control dynamics unchanged; no time-warp or boost.
static func fuel_rate(active:float,condition:float)->float:
 return (.00075+.018*pow(absf(active),2.6))*(1.+.22*clampf(condition,0.,1.))

func bow()->Vector2:
 return Vector2(sin(heading),cos(heading))

func bearing(target:Vector2)->float:
 var delta:=target-p
 return fposmod(rad_to_deg(atan2(delta.x,delta.y)),360.)

func current_at(where:Vector2)->Vector2:
 var q:=where-berth
 var broad:=Vector2(.27+.18*cos(q.y*.021),.11*sin(q.x*.026)-.12*sea_state)
 if port_id=="north-harbor-authority":
  # The narrow serviced berth is sheltered by its quay and pier. Open-sea
  # crossflow must not be copied through the solid fenders into the berth.
  # The axial tide is retained; crossflow rises smoothly outside the slip.
  var shelter:=(1.-smoothstep(25.,75.,absf(q.y)))*(1.-smoothstep(4.,15.,absf(q.x)))
  broad.x*=1.-.97*shelter
 return broad

func bathymetry(where:Vector2)->Dictionary:
 return Bed.habitat(where-berth)

func clearance_at(where:Vector2)->float:
 var f:=bow()
 var r:=Vector2(f.y,-f.x)
 var result:=INF
 for offset:Vector2 in [Vector2.ZERO, f*4.5, -f*3.0, r*1.35, -r*1.35]:
  var en:=where+offset
  result=minf(result,Bed.depth_at(en-berth)+wave(en,elapsed)*.55-DRAFT)
 return result

func touches_dock(at:Vector2)->bool:
 var f:=bow()
 var side:=Vector2(f.y,-f.x)
 var en:=at-berth
 for box in berth_obstacles:
  var face:=box.grow(.29)
  for n in [-4.25,-2.1,0.,2.3,4.2,5.55]:
   var beam:float=1.97 if absf(n)<4.0 else 1.35 if n<5.0 else .30
   var center:Vector2=en+f*float(n)
   if face.has_point(center) or face.has_point(center+side*beam) or face.has_point(center-side*beam):return true
 return false

# The harbor obstacles are axis-aligned. Reject only the obstructed
# component: current pinning the flank must not cancel forward thrust
# along the pier. Every candidate still checks the entire hull and draft.
func _dock_slide(step:Vector2)->Vector2:
 var best:=Vector2.ZERO
 for travel:Vector2 in [Vector2(step.x,0.),Vector2(0.,step.y)]:
  if travel.length_squared()<=best.length_squared():continue
  var candidate:=p+travel
  if in_domain(candidate-berth) and not touches_dock(candidate) and clearance_at(candidate)>=0.:
   best=travel
 return best

func wave(at:Vector2,t:float)->float:
 var y:=0.
 # Broad slowly varying phase fronts, identical in the surface shader.
 var warped:=at+Vector2(2.4*sin(at.y*.018+at.x*.009),2.1*cos(at.x*.016-at.y*.008))
 for i in WAVE_DIR.size():
  var k:=TAU/float(WAVE_LENGTH[i])
  y+=float(WAVE_SCALE[i])*lerpf(.18,1.48,sea_state)*sin(k*warped.dot(WAVE_DIR[i])-sqrt(9.81*k)*t)
 return y

func pose()->Vector3:
 var f:=bow()
 var r:=Vector2(f.y,-f.x)
 var pitching:=atan2(wave(p+f*3.4,elapsed)-wave(p-f*3.4,elapsed),6.8)
 var rolling:=atan2(wave(p+r*1.35,elapsed)-wave(p-r*1.35,elapsed),2.7)
 return Vector3(wave(p,elapsed)*.78,pitching,rolling)

func advance(delta:float)->void:
 var dt:=clampf(delta,0.,.10)
 elapsed+=dt
 sea_state=move_toward(sea_state,sea_target,dt*.025)
 hazard_cooldown=maxf(0.,hazard_cooldown-dt)
 if docked:
  speed=0.
 else:
  var active:=throttle if fuel>0. and hull>0. else 0.
  var drag:=lerpf(1.,.75,sea_state)
  speed=move_toward(speed,active*(9.0 if active>=0. else 2.4)*drag*lerpf(.48,1.,hull/100.),dt*(2.15 if active!=0. else 1.15))
  var old_heading:=heading
  heading=fposmod(heading+rudder*clampf(speed/4.5,-.65,1.)*dt*.36,TAU)
  # Do not let a turn put a previously clear hull inside the quay.
  if heading!=old_heading and touches_dock(p):heading=old_heading
  var step:Vector2=(bow()*speed+current_at(p))*dt
  var next:=p+step
  var q:=next-berth
  if not in_domain(q):
   p=berth+clamp_domain(q)
   if absf(speed)>1.3 and hazard_cooldown<=0.:
    hull=maxf(0.,hull-absf(speed)*.85);hazard_cooldown=1.5
   speed*=.30
  elif touches_dock(next):
   var slide:=_dock_slide(step)
   p+=slide
   var normal_speed:=(step-slide).length()/maxf(dt,.00001)
   if normal_speed>.60 and hazard_cooldown<=0.:
    hull=maxf(0.,hull-normal_speed*.91);hazard_cooldown=1.5
   if normal_speed>.60 or slide==Vector2.ZERO:
    incident="Борт у причала. Идите малым ходом вдоль стенки."
   # A lateral scrape does not reset axial engine speed. A solid
   # obstruction ahead still stops the ship and can damage the hull.
   var axial_loss:=absf((step-slide).dot(bow()))/maxf(dt,.00001)
   speed=move_toward(speed,0.,axial_loss)
  elif clearance_at(next)<.0:
   incident="Мель! Глубина меньше осадки."
   if absf(speed)> .65 and hazard_cooldown<=0.:
    hull=maxf(0.,hull-absf(speed)*1.24);hazard_cooldown=1.5
   speed*=.13
  else:p=next
  fuel=maxf(0.,fuel-dt*fuel_rate(active,sea_state))
  var pitch_roll:=pose()
  if sea_state>.74 and absf(speed)>4.5:
   hull=maxf(0.,hull-maxf(0.,absf(pitch_roll.z)-.07)*sea_state*absf(speed)*dt*.40)
 if work_id>=0:
  if docked or absf(speed)>1.25 or p.distance_to(pots[work_id].position)>12.:
   work_id=-1;work_time=0.
  else:
   work_time+=dt
   if work_time>=WINCH:_haul()
 if fish_work>0.:
  if docked or absf(speed)>1.5:fish_work=0.
  else:
   fish_work+=dt
   if fish_work>=7.:
    var bed:=bathymetry(p);var kind:StringName=bed.species if bed.species!=STOCK[0] else STOCK[2]
    pending[kind]=float(pending.get(kind,0.))+floorf(4.+14.*float(bed.richness))
    fish_work=0.

func depart()->bool:
 if not docked or fuel<=0. or hull<=0.:return false
 docked=false
 last_sale.clear()
 return true

func pot_allowed()->bool:
 var d:=float(bathymetry(p).depth)
 return not docked and absf(speed)<1.2 and d>=12. and d<=65. and pots.size()<POT_MAX and work_id<0

func set_pot()->bool:
 if not pot_allowed():return false
 haul_serial+=1
 pots.append({"id":haul_serial,"position":p,"since":elapsed,"bed":bathymetry(p)})
 return true

func nearest_pot()->int:
 var n:=-1
 var distance:=10.01
 for i in pots.size():
  var d:float=p.distance_to(pots[i].position)
  if d<distance:n=i;distance=d
 return n

func start_haul()->bool:
 var i:=nearest_pot()
 if docked or absf(speed)>1.2 or i<0 or work_id>=0 or fish_work>0. or elapsed-float(pots[i].since)<SOAK:return false
 work_id=i;work_time=0.
 return true

func _haul()->void:
 var pot:Dictionary=pots.pop_at(work_id)
 var rng:=RandomNumberGenerator.new()
 rng.seed=hash([weather_seed,pot.id,pot.position.round()])
 var rich:=float(pot.bed.richness)
 var crab:=float(rng.randi_range(1,4))+floorf(16.*rich*(1.15 if pot.bed.floor=="галька" else .62))
 var bycatch:=float(rng.randi_range(1,5))
 pending[STOCK[0]]=float(pending.get(STOCK[0],0.))+crab
 pending[STOCK[2]]=float(pending.get(STOCK[2],0.))+bycatch
 work_id=-1;work_time=0.

func start_line()->bool:
 if docked or absf(speed)>1.25 or fish_work>0. or work_id>=0 or not pending.is_empty() or float(bathymetry(p).depth)<19.:return false
 fish_work=.001
 return true

func sort_catch(kind:StringName,keep:bool)->bool:
 if not pending.has(kind):return false
 if keep:cargo[kind]=float(cargo.get(kind,0.))+float(pending[kind])
 pending.erase(kind)
 return true

func can_moor()->bool:
 return not docked and absf(speed)<1.5 and p.distance_to(berth)<=BERTH_RADIUS

func moor()->Dictionary:
 if not can_moor():return {}
 docked=true
 throttle=0.;rudder=0.;speed=0.;p=berth
 var proceeds:=0.
 var weight:=0.
 var sold:=cargo.duplicate()
 for key in sold:
  weight+=float(sold[key])
  proceeds+=float(sold[key])*float(prices[key])
 cargo.clear()
 last_sale={"voyage_id":voyage_id,"campaign_berth":campaign_berth,"port_id":port_id,"vessel_id":ship_id,"fuel":fuel,"hull":hull,"catch_kg":weight,"catch_by_species":sold,"earnings":floori(proceeds),"remaining_pots":pots.duplicate(true),"sea_clock":elapsed}
 return last_sale.duplicate(true)
