extends "res://tests/district_pilot_walk.gd"
const QB=preload("res://scripts/world/obstacles.gd")
const QuarterMark=preload("res://scripts/world/quarter_dressing.gd")

func _run()->void:
 Input.emulate_mouse_from_touch=true
 root.size=Vector2i(960,540)
 g=Game.new();game=g;root.add_child(g)
 await process_frame
 if g.level.model.generation!=9 or g.level.model.district_pilot.is_empty():
  _check(false,"run with --district-world-next --seed=42")
  quit(1);return
 g.sound.muted=true;g.set_immortal(true)
 var pilot:Dictionary=g.level.model.district_pilot
 var plaza:Dictionary=pilot.plaza
 var model=g.level.model
 var data:Dictionary=model.chunks[plaza.cell]
 var rows:Array=data.get("quarter_art_sites",[]).filter(func(r):return r.render_variant=="market_square")
 print("Quarter seed=",g.world_seed," plaza=",plaza.get("id")," accepted art=",rows.size()," faction=",model.owner_at(plaza.cell))
 _check(rows.size()==1 and rows[0].rect==plaza.footprint,"exact plan plaza painted")
 if rows.is_empty():
  quit(1);return
 var expected:Array=["quarter_civic/stall_red","quarter_civic/stall_green"]
 var painted:Array=data.props.filter(func(p):return p.get("district_market_stall",false))
 _check(painted.size()==2,"only the two original carts")
 for i in mini(2,painted.size()):
  var cart:Dictionary=painted[i]
  _check(cart.type=="cart" and cart.position==plaza.stalls[i] and cart.scale==.9 and cart.angle==0.,"cart topology unchanged")
  _check(cart.get("regional_art","")==expected[i] and g.assets.get_texture(expected[i])!=null,"ImageGen art from native AssetBank")
 var original_count:int=data.props.size()
 QuarterMark.install(model,plaza.cell,"centre")
 _check(data.props.size()==original_count,"repeated install adds no carts")
 g.player.position=plaza.approach
 g.level.stream_at(g.player.position,true)
 await physics_frame;await physics_frame
 var chunk=g.level.loaded[plaza.cell]
 for i in mini(2,painted.size()):
  var bounds:=QB.prop_bounds(painted[i])
  var tree_shape:bool=false
  for item:Dictionary in chunk.props:
   if item.rect==bounds and item.regional_art==expected[i]:tree_shape=true;break
  _check(tree_shape and chunk.blocked(bounds.get_center(),0.),"streamed ChunkGeometry uses native collision and custom graphic")
 if not await _walk_street(PackedVector2Array([plaza.approach,plaza.workpoint]),"near stalls workpoint"):quit(1);return
 if not await _walk_street(pilot.market_walk,"square to physical shop"):quit(1);return
 print("Market actual Gen9: ",checks," checks, ",failures," failures; frames=",frames_walked)
 g.queue_free();await process_frame
 quit(1 if failures else 0)
