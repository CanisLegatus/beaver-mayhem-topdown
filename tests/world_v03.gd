extends SceneTree
const Data=preload("res://scripts/world/world_data.gd")
const Game=preload("res://scripts/game.gd")
var errors=0
var game
func _initialize():call_deferred("run")
func check(ok,msg):
 if ok:print("PASS ",msg)
 else:errors+=1;push_error("FAIL "+msg)
func reachable(chunk,a,b)->bool:
 var base=Vector2(chunk.data.cell)*800
 var first=Vector2i((a-base)/40);var last=Vector2i((b-base)/40)
 if not chunk.nav.is_in_boundsv(first) or not chunk.nav.is_in_boundsv(last):return false
 return not chunk.nav.is_point_solid(first) and not chunk.nav.is_point_solid(last) and chunk.nav.get_id_path(first,last).size()>0
func run():
 var d=Data.new();var forms={};var kinds={};var biomes={};var counts={};var trees={};var props=0;var buildings=0;var mansions=0;var seams_ok=true;var deterministic=true
 for seed_value in range(1,101):
  d.generate(seed_value)
  if seed_value<4:
   var signature=d.signature();d.generate(seed_value)
   if d.signature()!=signature:deterministic=false
  for cell in d.chunks:
   var chunk=d.chunks[cell]
   biomes[chunk.biome]=true;counts[chunk.biome]=counts.get(chunk.biome,0)+1
   props+=chunk.props.size()
   for p in chunk.props:
    if p.type.begins_with("tree_v3_"):trees[p.type]=true
   for b in chunk.buildings:
    buildings+=1;forms[b.form]=forms.get(b.form,0)+1;kinds[b.type]=true
    if b.type=="mansion":mansions+=1
   var p=Vector2(cell)*800+Vector2(800,400)
   if not d.ground_color(p).is_equal_approx(d.ground_color(p+Vector2(.001,0))):seams_ok=false
 print("WORLD 100 seeds: biome_chunks=",counts," forms=",forms," kinds=",kinds.keys()," props=",props," mansions=",mansions)
 check(deterministic,"seed reproduces complete world and content")
 check(seams_ok,"ground samples are continuous across every horizontal chunk boundary")
 check(forms.size()==5 and kinds.size()>=7 and mansions>100,"100 seeds provide all five footprints, varied uses and road-compatible mansion compounds")
 check(trees.size()==8 and props>400000,"all eight tree silhouettes and substantial world population are generated")
 check(biomes.size()==4 and counts.field>2000 and counts.town>2000,"four large coherent primary biomes are represented")
 game=Game.new();root.add_child(game);game.sound.muted=true
 var resident_total=0;var door_total=0;var floor_total=0;var floor_failed=0;var failed=0;var first_failure=""
 for value in range(101,126):
  game.start_level(value);game.player.set_physics_process(false)
  for key in [Vector2i(4,4),Vector2i(10,4),Vector2i(4,9),Vector2i(10,9)]:
   game.player.position=Vector2(key)*800+Vector2(400,440);game.level.stream_at(game.player.position,true)
   var chunk=game.level.loaded[key]
   for building in chunk.buildings:
    var door=building.position+building.door_position+Vector2(0,32)
    door_total+=1
    if not reachable(chunk,game.player.position,door):
     failed+=1
     if first_failure=="":first_failure="door seed=%d cell=%s type=%s form=%s"%[value,key,building.data.type,building.data.form]
    if building.modular:
     for floor_cell in building.data.cells:
      var p=building.position+Vector2(floor_cell)*40+Vector2(20,20)
      var index=Vector2i((p-Vector2(key)*800)/40)
      if chunk.nav.is_point_solid(index) or building.blocked(p,17):continue
      floor_total+=1
      if not reachable(chunk,game.player.position,p):floor_failed+=1
   for npc in chunk.npcs:
    resident_total+=1
    if chunk.blocked(npc.position,17) or not reachable(chunk,game.player.position,npc.position):
     failed+=1
     if first_failure=="":first_failure="resident seed=%d cell=%s pos=%s"%[value,key,npc.position]
   await physics_frame
 print("WORLD actual streamed interiors doors=",door_total," residents=",resident_total," failures=",failed," first=",first_failure)
 print("WORLD floor samples=",floor_total," disconnected=",floor_failed)
 check(floor_failed==0,"all sampled navigable rooms connect to the exterior")
 check(failed==0,"real streamed building doors and residents are reachable without blocked spawns")
 game.queue_free();await physics_frame;await create_timer(.6).timeout;OS.delay_msec(250);await physics_frame;quit(1 if errors else 0)
