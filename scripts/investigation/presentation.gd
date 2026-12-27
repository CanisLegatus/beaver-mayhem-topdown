extends Node2D
var game
var cell:Vector2i
var data
func setup(g,key:Vector2i,incremental=false,resident_seed=null):
 game=g;cell=key;data=game.level.model.investigation;z_index=95
 # During streaming, the single runtime residency scheduler owns NPC creation.
 # Synchronous seeding is reserved for startup and save restoration.
 if not incremental:
  var rows:Array=data.people.values() if resident_seed==null else resident_seed
  for p in rows:add_person(p)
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
