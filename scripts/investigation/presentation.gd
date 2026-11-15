extends Node2D
var game
var cell:Vector2i
var data
var pending_people=[]
func setup(g,key:Vector2i,incremental=false):
 game=g;cell=key;data=game.level.model.investigation;z_index=95
 if incremental:
  for p in data.people.values():
   if p.cell==cell and p.alive:pending_people.append(p.id)
 else:
  for p in data.people.values():add_person(p)
func add_person(p):
 if p.cell!=cell or not p.alive:return
 if is_instance_valid(game.keeper) and game.keeper.case_id==p.id:return
 var existing=false
 for resident in get_parent().npcs:
  if is_instance_valid(resident) and resident.case_id==p.id:existing=true;break
 if existing:return
 p.position=game.level.civilian_position(p.position)
 p["physical"]=true
 var npc=preload("res://scripts/systems/npc.gd").new();npc.setup(game,"keeper",p.position);npc.role="witness";npc.case_id=p.id;npc.configure_person(p)
 add_child(npc);get_parent().npcs.append(npc)
 var body=StaticBody2D.new();body.collision_layer=4;body.collision_mask=0;body.set_meta("civilian",npc)
 var shape=CollisionShape2D.new();var circle=CircleShape2D.new();circle.radius=17;shape.shape=circle;body.add_child(shape);npc.add_child(body)
func _process(_dt):
 if not game.simulating():return
 if not pending_people.is_empty():
  var id=pending_people.pop_front()
  if data.people.has(id):add_person(data.people[id])
 queue_redraw()
func _draw():
 var base=Vector2(cell)*800
 # Physical signpost on the same crossroads shown on the atlas.
 var sign=base+Vector2(465,390)
 draw_line(sign,sign+Vector2(0,35),Color("b38a57"),5)
 draw_style_box(game.road_style,Rect2(sign-Vector2(8,25),Vector2(220,28)))
 draw_string(ThemeDB.fallback_font,sign+Vector2(0,-6),data.district(cell),HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("fff0ca"))
 draw_string(ThemeDB.fallback_font,sign+Vector2(0,14),"LOT %d/%d"%[cell.x+1,cell.y+1],HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("fff0ca"))
 for clue in data.clues.values():
  if clue.cell!=cell or clue.found:continue
  var texture=game.assets.get_texture("projectile_blueprint")
  if texture:draw_texture_rect(texture,Rect2(clue.position-Vector2(18,18),Vector2(36,36)),false)
  if game.player and game.player.position.distance_to(clue.position)<100:draw_string(ThemeDB.fallback_font,clue.position+Vector2(-40,-25),"E / INSPECT",HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("ffe0a1"))
