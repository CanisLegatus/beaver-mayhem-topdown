extends Node2D
signal local_pages_changed
const Data=preload("res://scripts/world/world_data.gd")
const W=preload("res://scripts/strategy/war_balance.gd")
const Geometry=preload("res://scripts/world/chunk_geometry.gd")
const Exterior=preload("res://scripts/home/exterior.gd")
const Chunk=preload("res://scripts/world/chunk.gd")
var model=Data.new()
var game
var home_site:Dictionary={}
var home_exterior:Node2D
var home_collision:StaticBody2D
const Residences=preload("res://scripts/home/residence_atlas.gd")
var loaded={}
var populations={}
var explored={}
var previous_cell=Vector2i(-99,-99)
var previous_stream_keys:Dictionary={}
var active_enemies=[]
var max_enemies=preload("res://scripts/balance.gd").ENEMY_CAP
var refresh=0.0
var sample_position:=Vector2.INF
var ahead_cell:=Vector2i(-1,-1)
var nav_revision=0
var planner=preload("res://scripts/world/route_planner.gd").new()
var river_rects=[]
var river_cells={}
var water_texture
var generation_ms=0
var pending=[]
var staging={}
var chunk_jobs=preload("res://scripts/world/background_jobs.gd").new()
var chunk_workers=clampi((OS.get_processor_count()-1)/2,1,W.CHUNK_WORKERS)
var max_stream_slice_us=0
var stream_steps=0
var max_stream_step_us=0
var max_publish_us=0
var slowest_stream_stage=-1
var max_nav_slice_us=0
var max_chunk_ms=0.0
var max_build_ms=0.0
var max_population_ms=0.0
func setup(g,seed_value,generation=1,pilot=false,saved_site:Dictionary={},prepared:Dictionary={}):
 game=g
 if generation==12 and prepared.is_empty():
  push_error("WORLD30 refuses generation without a checked pack");return
 if prepared.is_empty():
  var time=Time.get_ticks_msec();model.generate(seed_value,generation,pilot);generation_ms=Time.get_ticks_msec()-time
 else:
  model=prepared.model;generation_ms=prepared.generation_ms
 var original:Dictionary=model.baked_home if model.world_pack!=null else Exterior.find_site(model,saved_site)
 var chosen:=Residences.site(model,str(game.get("residence_id")))
 if chosen.is_empty():chosen=original
 if not chosen.is_empty() and model.world_pack==null:Exterior.clear_apron(model,chosen)
 replace_home_location(chosen)
 if ResourceLoader.exists("res://assets/water.png"):water_texture=game.assets.get_texture("water")
 # Boundary and visible winding river are real geometry.
 var size=model.world_size()
 var north:int=model.north_row()*800
 for r in [Rect2(-40,north-40,size+80,40),Rect2(-40,north,40,size-north),Rect2(size,north,40,size-north),Rect2(0,size,size,40)]:solid(r)
 for i in range(model.river_points.size()-1):
  var p=model.river_points[i];var q=model.river_points[i+1]
  if i not in model.bridge_segments:
   var rect=Rect2(p.x,minf(p.y,q.y)-55,205,110+absf(p.y-q.y))
   river_rects.append(rect);solid(rect)
   for column in range(floori(rect.position.x/800.0),floori(rect.end.x/800.0)+1):
    if not river_cells.has(column):river_cells[column]=[]
    river_cells[column].append(rect)
 if model.district_preview.get("theme","")=="beaver":
  for rect in model.chunks[model.district_preview.cell].get("district_water_blocks",[]):
   river_rects.append(rect);solid(rect)
   for column in range(floori(rect.position.x/800.0),floori(rect.end.x/800.0)+1):
    if not river_cells.has(column):river_cells[column]=[]
    river_cells[column].append(rect)
 stream_at(model.district_preview.get("spawn",model.spawn),true)
 var river=Node2D.new();river.z_index=2;river.texture_repeat=CanvasItem.TEXTURE_REPEAT_ENABLED;add_child(river);river.draw.connect(func():draw_river(river))
func replace_home_location(chosen:Dictionary)->void:
 for node in [home_exterior,home_collision]:
  if is_instance_valid(node):remove_child(node);node.queue_free()
 home_exterior=null;home_collision=null
 home_site=chosen
 nav_revision+=1
 if chosen.is_empty():return
 home_exterior=Exterior.new()
 add_child(home_exterior);home_exterior.setup(game,home_site)
 home_collision=solid(home_site.rect)

func solid(r)->StaticBody2D:
 var b=StaticBody2D.new();b.set_meta("nav_rect",r);nav_revision+=1;b.position=r.get_center();b.collision_layer=1;b.collision_mask=0
 var c=CollisionShape2D.new();var s=RectangleShape2D.new();s.size=r.size;c.shape=s;b.add_child(c);add_child(b)
 return b
func _process(dt):
 if not game.simulating() or not is_instance_valid(game.player):return
 pump_stream()
 planner.pump_paths(self)
 var screen_size=game.get_viewport_rect().size/game.camera.zoom
 var screen=Rect2(game.camera.get_screen_center_position()-screen_size*.5,screen_size).grow(190.0)
 for node in loaded.values():
  node.visible=screen.intersects(Rect2(Vector2(node.data.cell)*800,Vector2.ONE*800))
 refresh-=dt
 if refresh<=0:
  var here:Vector2=game.player.position
  refresh=.18 if model.world_pack!=null else .4
  stream_at(here)
  if model.world_pack!=null and sample_position.is_finite() and here.distance_squared_to(sample_position)>9.:
   prefetch_heading(here,sample_position.direction_to(here))
  sample_position=here

func prefetch_heading(at:Vector2,heading:Vector2)->void:
 if model.world_pack==null:return
 var lead:=Vector2i(((at+heading*1250.)/800.).floor())
 if lead==ahead_cell or not model.world_cells().has_point(lead):return
 ahead_cell=lead
 if model.chunk_at(lead).is_empty():stop_corrupt_world()

func stop_corrupt_world()->void:
 if not is_processing():return
 set_process(false);game.mode="loading";game.controls.reset()
 game.begin_loading("Не удалось прочитать карту ×30. Переустановите релиз.")
 push_error("WORLD30 stream stopped: bad page")

func stream_at(pos:Vector2,force=false):
 var cell=Vector2i(clampi(int(pos.x/800),0,model.chunk_count-1),clampi(floori(pos.y/800.),model.north_row(),model.chunk_count-1))
 explored[cell]=true
 var wanted:Dictionary={}
 for y in range(maxi(model.north_row(),cell.y-1),mini(model.chunk_count,cell.y+2)):
  for x in range(maxi(0,cell.x-1),mini(model.chunk_count,cell.x+2)):
   wanted[Vector2i(x,y)]=true
 if game.has_method("drive_camera_stream_rect"):
  var envelope:Rect2=game.drive_camera_stream_rect()
  if envelope.has_area() and envelope.get_center().distance_squared_to(pos)<1200.*1200.:
   var first:=Vector2i((envelope.position/800.).floor())
   var last:=Vector2i((envelope.end/800.).floor())
   for y in range(maxi(model.north_row(),first.y),mini(model.chunk_count,last.y+1)):
    for x in range(maxi(0,first.x),mini(model.chunk_count,last.x+1)):
     wanted[Vector2i(x,y)]=true
 if cell==previous_cell and wanted==previous_stream_keys and not force:return
 previous_cell=cell;previous_stream_keys=wanted
 for key in staging.keys():
  if force or not wanted.has(key):
   staging[key].free();staging.erase(key)
 pending=pending.filter(func(key):return wanted.has(key))
 for key in loaded.keys():
  if not wanted.has(key):
   loaded[key].queue_free();loaded.erase(key)
   nav_revision+=1
 for actor in active_enemies:
  if not is_instance_valid(actor) or actor.is_queued_for_deletion():continue
  if not loaded.has(Vector2i(actor.position/800)):
   if actor.strategic_id!="":continue
   if actor.dead:actor.queue_free()
   elif is_instance_valid(game.pursuit):game.pursuit.virtualize(actor)
 for key in populations:
  populations[key].actors=populations[key].actors.filter(func(a):return is_instance_valid(a) and not a.is_queued_for_deletion())
 game.combatants=game.combatants.filter(func(a):return is_instance_valid(a) and not a.is_queued_for_deletion())
 # A synchronous multi-page handoff used to scan all 41k residents once
 # for every page. Bucket only the pages that will actually be seeded.
 # Preserve the table's insertion order and canonical cell checks.
 var resident_seeds:Dictionary={}
 if force and model.world_pack!=null:
  for key in wanted:
   if not loaded.has(key):resident_seeds[key]=[]
  if not resident_seeds.is_empty():
   for person:Dictionary in model.investigation.people.values():
    if person.alive and resident_seeds.has(person.cell):resident_seeds[person.cell].append(person)
 for key in wanted:
  if not loaded.has(key):
   if force:load_chunk(key,pos,resident_seeds.get(key))
   elif not key in pending:pending.append(key)
 active_enemies=active_enemies.filter(func(a):return is_instance_valid(a) and not a.dead and not a.is_queued_for_deletion())
 if force:planner.rebuild(self,true)
 local_pages_changed.emit()
func camera_rect_ready(rect:Rect2)->bool:
 var first:=Vector2i((rect.position/800.).floor())
 var last:=Vector2i((rect.end/800.).floor())
 for y in range(maxi(model.north_row(),first.y),mini(model.chunk_count,last.y+1)):
  for x in range(maxi(0,first.x),mini(model.chunk_count,last.x+1)):
   if not loaded.has(Vector2i(x,y)):return false
 return true

func pump_stream():
 var began=Time.get_ticks_usec()
 var deadline=began+W.STREAM_BUDGET_US
 for key in chunk_jobs.tasks.keys():
  if key not in pending and chunk_jobs.ready(key):chunk_jobs.take(key)
 for key in pending:
  if chunk_jobs.tasks.size()>=chunk_workers or Time.get_ticks_usec()>=deadline:break
  if staging.has(key) or chunk_jobs.tasks.has(key):continue
  var info=model.chunk_at(key)
  if info.is_empty():stop_corrupt_world();return
  # Copy only the generation data the worker reads.
  var snapshot={"cell":key,"buildings":info.buildings.duplicate(true),"props":info.props.duplicate(true),"coastal":info.get("coastal",false),"water_only":info.get("water_only",false)}
  chunk_jobs.submit(key,Geometry.prepare.bind(snapshot,model.cell_seed(key,14)),true)
 # Finish publishing the current ring before rebuilding its shared navigation.
 # Publishing at most one chunk per frame also spreads first-draw work.
 while Time.get_ticks_usec()<deadline and not pending.is_empty():
  var key=pending[0]
  if loaded.has(key):pending.pop_front();continue
  if not staging.has(key):
   if not chunk_jobs.ready(key):break
   var geometry=chunk_jobs.take(key)
   var node=Chunk.new()
   node.begin_setup(game,model.chunk_at(key),geometry)
   staging[key]=node
  var node=staging[key];stream_steps+=1
  var step_started=Time.get_ticks_usec();var stage=node.build_stage
  var complete=node.build_step()
  var step_cost=Time.get_ticks_usec()-step_started
  if step_cost>max_stream_step_us:max_stream_step_us=step_cost;slowest_stream_stage=stage
  if complete:
   var publish_started=Time.get_ticks_usec()
   pending.pop_front();staging.erase(key);loaded[key]=node;add_child(node);node.publish(true);nav_revision+=1;populate(key,game.player.position)
   max_publish_us=maxi(max_publish_us,Time.get_ticks_usec()-publish_started)
   max_chunk_ms=maxf(max_chunk_ms,(Time.get_ticks_usec()-began)/1000.0)
   local_pages_changed.emit()
   break
 if pending.is_empty() and Time.get_ticks_usec()<deadline:
  var nav_started=Time.get_ticks_usec()
  planner.pump(self,deadline,true)
  max_nav_slice_us=maxi(max_nav_slice_us,Time.get_ticks_usec()-nav_started)
 max_stream_slice_us=maxi(max_stream_slice_us,Time.get_ticks_usec()-began)
func load_chunk(key:Vector2i,pos:Vector2,resident_seed=null):
 if loaded.has(key):return
 if staging.has(key):staging[key].free();staging.erase(key)
 pending.erase(key)
 var info=model.chunk_at(key)
 if info.is_empty():stop_corrupt_world();return
 var started=Time.get_ticks_usec();var node=Chunk.new();loaded[key]=node;node.setup(game,info);add_child(node);node.publish(false,resident_seed);nav_revision+=1
 var built=Time.get_ticks_usec();populate(key,pos)
 max_build_ms=maxf(max_build_ms,(built-started)/1000.0);max_population_ms=maxf(max_population_ms,(Time.get_ticks_usec()-built)/1000.0);max_chunk_ms=maxf(max_chunk_ms,(Time.get_ticks_usec()-started)/1000.0)
func _exit_tree():
 chunk_jobs.drain()
 planner.stop()
 for node in staging.values():node.free()
 staging.clear()
# First-time wilderness squads should start away from public metro
# landings, regardless of which direction the player's camera faces.
const BANDIT_METRO_SETBACK:=350.0
func bandit_metro_landings(cell:Vector2i)->PackedVector2Array:
 var result:=PackedVector2Array()
 var extent:=Rect2(Vector2(cell)*800.0,Vector2.ONE*800.0).grow(BANDIT_METRO_SETBACK)
 for stop:Dictionary in game.transit_network.stops:
  if stop.mode!="metro" or stop.zone!="frontier":continue
  var door:Vector2=stop.get("street_entrance",stop.position)
  if extent.has_point(door):result.append(door)
 return result

func _bandit_landing_clear(at:Vector2,landings:PackedVector2Array)->bool:
 for door in landings:
  if at.distance_squared_to(door)<BANDIT_METRO_SETBACK*BANDIT_METRO_SETBACK:return false
 return true

func _bandit_spawn_alternative(at:Vector2,cell:Vector2i,landings:PackedVector2Array,members:Array,i:int)->Vector2:
 var area:=Rect2(Vector2(cell)*800.0,Vector2.ONE*800.0).grow(-25.0)
 for radius:float in [70.0,145.0,220.0,300.0,400.0,530.0,690.0]:
  for n in range(12):
   var point:=at+Vector2.from_angle((n+i*3)*TAU/12.0)*radius
   if not area.has_point(point) or not _bandit_landing_clear(point,landings) or blocked(point,20.0):continue
   if members.any(func(a):return a.position.distance_squared_to(point)<58.0*58.0):continue
   return point
 return Vector2.INF

func populate(cell:Vector2i,player_pos:Vector2):
 if cell.y<0:return
 var bandits=model.generation>=2 and model.province(cell)=="frontier" and posmod(model.cell_seed(cell,14)/197,13)==0
 if not model.bases.is_empty() and not bandits:return
 var population=populations.get(cell,{"epoch":0,"eligible":true,"actors":[],"unloaded_at":cell})
 if population.epoch>0:return
 population.eligible=false;population.epoch+=1;population.actors=[];populations[cell]=population
 var data=model.chunk_at(cell);var cfg=Data.BIOMES[data.biome]
 var rng=RandomNumberGenerator.new();rng.seed=model.cell_seed(cell,population.epoch)
 var count=rng.randi_range(2,3) if bandits else encounter_size(rng,data.biome)
 var landings:=bandit_metro_landings(cell) if bandits else PackedVector2Array()
 for i in range(count):
  var pos:Vector2=data.enemy_spawns[(i+population.epoch)%data.enemy_spawns.size()]+Vector2(rng.randf_range(-12,12),0)
  if not landings.is_empty() and not _bandit_landing_clear(pos,landings):
   var alternate:=_bandit_spawn_alternative(pos,cell,landings,population.actors,i)
   if alternate.is_finite():pos=alternate
  if pos.distance_to(model.spawn)<780 or (not bandits and spawn_in_view(pos,player_pos)) or blocked(pos,20):continue
  var reserved=game.pursuit.reserved_seats() if is_instance_valid(game.pursuit) else 0
  if enemy_count()>=max_enemies-game.fields.count("car")*4-reserved:return
  var type="lumberjack" if bandits else cfg.population[rng.randi_range(0,cfg.population.size()-1)]
  if type=="musk" and is_instance_valid(game.pursuit):
   for record in game.pursuit.members.values():
    if record.kind=="musk":type="engineer";break
  var actor=game.create_enemy(type,pos)
  actor.home_cell=cell
  if bandits:actor.faction="bandits"
  if is_instance_valid(game.strategy):
   var owner=game.strategy.state.territories[game.strategy.state.key(cell)].owner
   if owner!="neutral":actor.faction=owner
  population.actors.append(actor);active_enemies.append(actor)
  if is_instance_valid(game.pursuit):game.pursuit.register(actor,"chunk-%d-%d-squad-%d"%[cell.x,cell.y,0])
func register_population():
 for cell in populations:
  for i in range(populations[cell].actors.size()):
   game.pursuit.register(populations[cell].actors[i],"chunk-%d-%d-squad-%d"%[cell.x,cell.y,0])
func spawn_in_view(pos:Vector2,viewer:Vector2)->bool:
 var half=game.view_world_half()+Vector2(100,100)
 if Rect2(viewer-half,half*2).has_point(pos):return true
 if is_instance_valid(game.camera) and game.camera.is_inside_tree():
  var center=game.camera.get_screen_center_position()
  if Rect2(center-half,half*2).has_point(pos):return true
 return false
func enemy_count()->int:
 active_enemies=active_enemies.filter(func(a):return is_instance_valid(a) and not a.dead and not a.is_queued_for_deletion())
 return active_enemies.size()
func blocked(pos:Vector2,padding=18.0,ignored=Rect2())->bool:
 if not home_site.is_empty() and home_site.rect.grow(padding).has_point(pos):return true
 if river_blocked(pos,padding):return true
 if is_instance_valid(game.strategy) and game.strategy.navigation_blocked(pos,padding,ignored):return true
 if pos.x<padding or pos.y<model.north_row()*800+padding or pos.x>model.world_size()-padding or pos.y>model.world_size()-padding:return true
 if model.north_coast_enabled and (model.NorthCoast.water(pos,padding) or model.NorthCoast.structure_blocked(pos,padding)):return true
 var cell=Vector2i((pos/800.).floor())
 for y in range(cell.y-1,cell.y+2):
  for x in range(cell.x-1,cell.x+2):
   var key=Vector2i(x,y)
   if loaded.has(key) and loaded[key].blocked(pos,padding):return true
 return false
func direction_to(pos:Vector2,target:Vector2)->Vector2:
 return planner.direction(self,pos,target)
func river_blocked(pos:Vector2,padding=18.0)->bool:
 for column in range(floori((pos.x-padding)/800.0),floori((pos.x+padding)/800.0)+1):
  for rect in river_cells.get(column,[]):
   if rect.grow(padding).has_point(pos):return true
 return false
func _draw():
 draw_rect(Rect2(0,0,model.world_size(),model.world_size()),Color("142c32"))
func draw_river(river):
 # River remains clearly visible behind the forest spawn.
 var points=model.river_points
 if points.size()>1:
  river.draw_polyline(points,Color("536c5c"),185,true)
  if water_texture:
   var vertices=PackedVector2Array();var uv=PackedVector2Array()
   for p in points:
    vertices.append(p+Vector2(0,-75));uv.append((p+Vector2(0,-75))/256.0)
   for i in range(points.size()-1,-1,-1):
    vertices.append(points[i]+Vector2(0,75));uv.append((points[i]+Vector2(0,75))/256.0)
   river.draw_polygon(vertices,PackedColorArray([Color(.65,.85,1)]),uv,water_texture)
  else:river.draw_polyline(points,Color("163d50"),150,true)
  river.draw_polyline(points,Color("366978"),8,true)
  for i in range(points.size()):
   river.draw_arc(points[i]+Vector2(30,18),25,0,PI,10,Color(.4,.7,.74,.35),2)

 for index in model.bridge_segments:
  var p=points[index]+Vector2(100,0)
  var tex=game.assets.get_texture("bridge")
  if tex:river.draw_texture_rect(tex,Rect2(p-Vector2(124,124),Vector2(248,248)),false)

func encounter_size(rng:RandomNumberGenerator,biome:String)->int:
 var cfg=preload("res://scripts/balance.gd")
 var chance=cfg.ENCOUNTER_CHANCE.get(biome,.4)
 if rng.randf()>chance:return 0
 var roll=rng.randf()
 var tier=0 if roll<cfg.GROUP_WEIGHTS[0] else 1 if roll<cfg.GROUP_WEIGHTS[0]+cfg.GROUP_WEIGHTS[1] else 2
 if biome=="forest":tier=0
 return rng.randi_range(cfg.GROUP_SIZES[tier].x,cfg.GROUP_SIZES[tier].y)

func civilian_position(pos:Vector2)->Vector2:
 var cell=Vector2i(pos/800)
 if not loaded.has(cell):return pos
 var chunk=loaded[cell];var base=Vector2(cell)*800;var raster=Vector2i((pos-base)/40)
 if chunk.reachable.has(raster) and not blocked(pos,17):return pos
 # Most fallback points have one uniquely nearest reachable center.
 # Look for that result without allocating and sorting a whole chunk first.
 # Keep the original sort for equal distances or a newly blocked center:
 # its tie order and the full physical obstacle probe remain authoritative.
 var center:Vector2=base+Vector2(raster)*40+Vector2(20,20)
 var delta:Vector2=(center-pos).abs()
 if delta.x<19.99 and delta.y<19.99 and chunk.reachable.has(raster) and not blocked(center,17):return center
 var nearest:=Vector2.ZERO
 var nearest_dist:=INF
 var tied:=false
 for index in chunk.reachable:
  var point:Vector2=base+Vector2(index)*40+Vector2(20,20)
  var distance:=point.distance_squared_to(pos)
  if distance<nearest_dist:
   nearest=point;nearest_dist=distance;tied=false
  elif distance==nearest_dist:tied=true
 if nearest_dist<INF and not tied and not blocked(nearest,17):return nearest
 var candidates=[]
 for index in chunk.reachable:candidates.append(base+Vector2(index)*40+Vector2(20,20))
 candidates.sort_custom(func(a,b):return a.distance_squared_to(pos)<b.distance_squared_to(pos))
 for point in candidates:
  if not blocked(point,17):return point
 return pos
