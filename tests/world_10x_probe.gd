extends SceneTree
const Data=preload("res://scripts/world/world_data.gd")
const Bus=preload("res://scripts/transit/bus_service.gd")
func _initialize():
 var args=OS.get_cmdline_user_args()
 var gen:=int(args[0]) if not args.is_empty() else 11
 var seed_value:=int(args[1]) if args.size()>1 else 42
 var start:=Time.get_ticks_msec()
 var world=Data.new()
 if gen==11 and (world.Topology.new(gen).chunk_count!=150 or world.Topology.new(gen).province_cells!=16):quit(2);return
 var coast:=244./(.88)*3.
 var duration:=10000./coast+coast/305.
 var phase:Dictionary={"length":10000.,"seconds":duration,"ramp_seconds":coast/305.,"cruise":coast}
 assert(Bus.speed_at(phase,0.)==0. and Bus.speed_at(phase,duration)==0.)
 assert(absf(Bus.speed_at(phase,duration*.5)-coast)<.001)
 assert(Bus.distance_at(phase,0.)==0. and Bus.distance_at(phase,duration)==10000.)
 print("START ",gen," seed ",seed_value)
 world.generate(seed_value,gen)
 var state=preload("res://scripts/strategy/world_state.gd").new()
 state.setup(world)
 print("RESULT ",JSON.stringify({"gen":gen,"seed":seed_value,"elapsed_ms":Time.get_ticks_msec()-start,"chunks":world.chunks.size(),"zones":world.owners.size(),"valid":state.validate().is_empty()}))
 quit(0 if state.validate().is_empty() else 3)
