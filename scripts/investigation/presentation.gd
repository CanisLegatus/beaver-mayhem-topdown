extends Node2D
var game
var cell:Vector2i
var data
var local_clues:Array[Vector2]=[]
var inspect_prompts:Array[int]=[]
func setup(g,key:Vector2i,incremental=false):
 game=g;cell=key;data=game.level.model.investigation;z_index=95
 data.clue_sites_changed.connect(refresh_clues)
 refresh_clues()
 # During streaming, the single runtime residency scheduler owns NPC creation.
 # Synchronous seeding is reserved for startup and save restoration.
 if not incremental:
  for p in data.people.values():add_person(p)
func add_person(p):
 if p.cell!=cell or not p.alive:return
 if is_instance_valid(game.keeper) and game.keeper.case_id==p.id:return
 var existing=false
 for resident in get_parent().npcs:
  if is_instance_valid(resident) and resident.case_id==p.id:existing=true;break
 if existing:return
 game.level.model.investigation.move_person(p,game.level.civilian_position(p.position))
 p["physical"]=true
 var npc=preload("res://scripts/systems/npc.gd").new();npc.setup(game,"keeper",p.position);npc.role="witness";npc.case_id=p.id;npc.configure_person(p)
 add_child(npc);get_parent().npcs.append(npc)
 var body=StaticBody2D.new();body.collision_layer=4;body.collision_mask=0;body.set_meta("civilian",npc)
 var shape=CollisionShape2D.new();var circle=CircleShape2D.new();circle.radius=17;shape.shape=circle;body.add_child(shape);npc.add_child(body)
func refresh_clues():
 var positions:Array[Vector2]=[]
 for clue in data.clues.values():
  if clue.cell==cell and not clue.found:positions.append(clue.position)
 if positions!=local_clues:
  local_clues=positions
  inspect_prompts.clear()
  update_inspect_prompts()
  queue_redraw()
 # A signpost with no available clue needs no frame processing.
 set_process(not local_clues.is_empty())

func _process(_dt):
 if game.simulating():update_inspect_prompts()

func update_inspect_prompts():
 var next:Array[int]=[]
 if is_instance_valid(game.player):
  for i in local_clues.size():
   if game.player.position.distance_squared_to(local_clues[i])<10000.0:next.append(i)
 if next!=inspect_prompts:
  inspect_prompts=next
  queue_redraw()
func _draw():
 var base=Vector2(cell)*800
 # Physical signpost on the same crossroads shown on the atlas.
 var site:bool=game.level.model.chunks[cell].has("outcast_site")
 var cell_data:Dictionary=game.level.model.chunks[cell]
 var hamlet:bool=cell_data.has("old_hamlet")
 var sign=base+(Vector2(39,350) if hamlet else Vector2(35,443) if site else Vector2(465,390))
 draw_line(sign,sign+Vector2(0,35),Color("b38a57"),5)
 if hamlet:
  draw_rect(Rect2(sign-Vector2(8,22),Vector2(142,25)),Color("657b71"))
  draw_rect(Rect2(sign-Vector2(6,20),Vector2(138,21)),Color("aaa68d"),false,1)
  draw_string(ThemeDB.fallback_font,sign+Vector2(3,-4),"БЕРЁЗОВКА",HORIZONTAL_ALIGNMENT_LEFT,130,16,Color("d9d3b9"))
 elif cell_data.has("campaign_name"):
  var at:Vector2=cell_data.campaign_walks[0].path[1]+Vector2(-61,-21)
  draw_rect(Rect2(at,Vector2(98,18)),Color("657b71"))
  draw_string(ThemeDB.fallback_font,at+Vector2(5,13),cell_data.campaign_name.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,88,11,Color("dfd9c4"))
 else:
  draw_style_box(game.road_style,Rect2(sign-Vector2(8,25),Vector2(220,28)))
  draw_string(ThemeDB.fallback_font,sign+Vector2(0,-6),data.district(cell),HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("fff0ca"))
  draw_string(ThemeDB.fallback_font,sign+Vector2(0,14),"LOT %d/%d"%[cell.x+1,cell.y+1],HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("fff0ca"))
 if local_clues.is_empty():return
 var texture=game.assets.get_texture("projectile_blueprint")
 for i in local_clues.size():
  var point=local_clues[i]
  if texture:draw_texture_rect(texture,Rect2(point-Vector2(18,18),Vector2(36,36)),false)
  if i in inspect_prompts:draw_string(ThemeDB.fallback_font,point+Vector2(-40,-25),"E / INSPECT",HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("ffe0a1"))
