extends RefCounted
## Fictional coast, metric datum. Shelf/continental-slope/Basin transitions
## extends 20km north and ±20km east/west; not a geographical survey.
## Positive depth is below mean sea level, negative is a breakwater/shore.
const MAIN_ORIGIN_X:=103200.
const MAIN_ORIGIN_Y:=-1360.
const COAST_SAMPLE:=100.
## Exact interpolated shoreline from NorthCoast (same datum and analytic
## formula). In a standalone maritime test the campaign script is absent;
## verify sampled synchronization in maritime_offshore.
static func _world_shoreline(x:float)->float:
 var natural:=-1290.+252.*sin(x/6371.)+145.*sin((x+1200.)/2117.)+74.*sin(x/574.)
 var factor:=1.-smoothstep(350.,1600.,absf(x-MAIN_ORIGIN_X))
 return lerpf(natural,-1240.,factor)

static func coast_north(east:float)->float:
 var x:=MAIN_ORIGIN_X+east
 var left:=floorf(x/COAST_SAMPLE)*COAST_SAMPLE
 var coast:=lerpf(_world_shoreline(left),_world_shoreline(left+COAST_SAMPLE),(x-left)/COAST_SAMPLE)
 return MAIN_ORIGIN_Y-coast

static func depth_at(en:Vector2)->float:
 var x:=en.x
 var n:=en.y
 var coast:=coast_north(x)
 var offshore:=n-coast
 var shelf:=maxf(0.,offshore)
 var d:=minf(0.,offshore*.115)+7.1*(1.-exp(-shelf/52.))+39.*(1.-exp(-shelf/530.))
 d+=166.*smoothstep(1050.,1980.,shelf)+35.*smoothstep(1850.,2390.,shelf)
 # Outer shelf and continental slope: shallow broad banks/canyon heads
 # transition into a deeper basin with smooth relief well offshore.
 var long_weight:=smoothstep(2000.,4200.,shelf)
 d+=120.*smoothstep(2300.,6500.,shelf)
 d+=1050.*smoothstep(7400.,17400.,shelf)+290.*smoothstep(15400.,22800.,shelf)
 d+=long_weight*(42.*sin(x*.00055+shelf*.0008)+25.*cos(x*.0014-shelf*.00033))
 var bank1:=exp(-pow((x+4800.)/2500.,2.)-pow((shelf-6800.)/1600.,2.))
 var bank2:=exp(-pow((x-6800.)/3200.,2.)-pow((shelf-5800.)/1650.,2.))
 d-=165.*bank1+130.*bank2
 var canyon_x:=x-1600.*sin(shelf*.00045)-1200.
 d+=long_weight*170.*exp(-pow(canyon_x/950.,2.)-pow((shelf-10300.)/4200.,2.))
 return _harbor_depth(x,n,d) if shelf<27. else _harbor_depth(x,n,_near_relief(x,n,shelf,d))

static func _near_relief(x:float,n:float,shelf:float,d:float)->float:
 # Shoal banks and a broad shelf-edge canyon aligned to the shelf slope.
 d-=17.3*exp(-pow((x-138.)/70.,2.)-pow((n-104.)/84.,2.))
 d-=18.2*exp(-pow((x+220.)/114.,2.)-pow((n-260.)/107.,2.))
 d+=38.*exp(-pow((x-140.-n*.075)/87.,2.)-pow((n-820.)/340.,2.))
 var fade:=smoothstep(27.,250.,shelf)
 d+=fade*(5.8*sin(x*.016+n*.007)*sin(n*.012)+3.6*cos(x*.029-n*.010))
 return d

static func _harbor_depth(x:float,n:float,d:float)->float:
 # Harbor dredging and northgoing channel. Stronger blend in the tidal
 # harbor; it does not change remote geology, and it fades out gradually.
 var dredged:=7.4+3.1*smoothstep(-25.,225.,n)
 var channel:=1.-smoothstep(23.,54.,absf(x))
 var transition:=smoothstep(-55.,-27.,n)*(1.-smoothstep(90.,310.,n))*channel
 return lerpf(d,dredged,transition)

static func gradient_at(en:Vector2)->float:
 var e:=Vector2(2.,0.);var n:=Vector2(0.,2.)
 return Vector2(depth_at(en+e)-depth_at(en-e),depth_at(en+n)-depth_at(en-n)).length()/4.

static func bottom_type(en:Vector2,slope:float)->String:
 var rock:=slope>.092 or sin(en.x*.014-en.y*.025)>.55
 var mud:=not rock and cos(en.x*.019+en.y*.013)<-.18
 return "галька" if rock else "ил" if mud else "песок"

static func habitat(en:Vector2)->Dictionary:
 var depth:=depth_at(en)
 var grad:=gradient_at(en)
 var temp:=13.2-6.4*(1.-exp(-maxf(depth,0.)/71.))+1.0*cos(en.x*.009+en.y*.004)
 var floor_type:=bottom_type(en,grad)
 var species:=&"crab" if floor_type!="ил" and depth>=14. and depth<=40. else &"cod" if depth>=27. and temp<10.8 else &"haddock"
 var richness:=clampf(.42+.23*sin(en.x*.017+en.y*.043)+.23*smoothstep(12.,38.,depth),.06,1.)
 if depth<2.:richness=0.
 return {"depth":depth,"temperature":temp,"floor":floor_type,"species":species,"richness":richness,"slope":grad}

static func sonar_transect(center:Vector2,course:Vector2,spacing:float=4.,count:int=33)->PackedFloat32Array:
 var trace:=PackedFloat32Array()
 var f:=course.normalized()
 for i in count:
  trace.append(depth_at(center+f*spacing*(float(i)-(count-1)*.5)))
 return trace
