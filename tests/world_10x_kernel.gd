extends SceneTree
const Data=preload("res://scripts/world/world_data.gd")
const Roads=preload("res://scripts/world/country_roads.gd")
const Bus=preload("res://scripts/transit/bus_service.gd")
func _initialize():
 var one:Dictionary={"position":Vector2(184.003,932.21),"type":"rock","scale":1.1,"angle":0.304}
 var two:Dictionary={"position":Vector2(75.,21.),"type":"cart","scale":.8,"angle":0.,"district_market_stall":true}
 var three:Dictionary={"position":Vector2(21.,75.),"type":"garden","scale":.9,"angle":.55}
 var data:Dictionary={"ambient_points":PackedVector2Array()}
 Data.pack_props(data,[one,two,three])
 assert(Data.chunk_props(data)==[one,two,three])
 assert(Data.any_prop_near(data,one.position,1.))
 Data.filter_props(data,func(prop):return prop.type!="cart")
 assert(Data.chunk_props(data)==[one,three])
 var road=Roads.new()
 var rng:=RandomNumberGenerator.new()
 rng.seed=42
 var anchors:Array[Vector2i]=[]
 var buckets:Dictionary={}
 for i in 2000:
  var point:=Vector2i(rng.randi_range(0,1200),rng.randi_range(0,1200))
  road._anchor_insert(buckets,point,i)
  anchors.append(point)
 for i in 200:
  var q:=Vector2i(rng.randi_range(0,1200),rng.randi_range(0,1200))
  for r in [7,500]:
   assert(road._nearest_anchor(buckets,q,r)==road.find_neighbor(anchors,q,0.,float(r)))
 var coast:=244./(.88)*3.
 var duration:=10000./coast+coast/305.
 var phase:Dictionary={"length":10000.,"seconds":duration,"ramp_seconds":coast/305.,"cruise":coast}
 assert(Bus.speed_at(phase,0.)==0. and Bus.speed_at(phase,duration)==0.)
 assert(absf(Bus.speed_at(phase,duration*.5)-coast)<.001)
 assert(Bus.distance_at(phase,0.)==0. and Bus.distance_at(phase,duration)==10000.)
 print("PASS packed decor (order + precision), road index (400 comparisons), bus ramps")
 quit(0)
