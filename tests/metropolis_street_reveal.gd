extends SceneTree
# godot --headless --path . --script res://tests/metropolis_street_reveal.gd
const Reveal=preload("res://scripts/world/metropolis_street_reveal.gd")
var failures:=0
var checks:=0

func _initialize()->void:
 _run.call_deferred()

func _run()->void:
 var scene:=Node2D.new();root.add_child(scene)
 var wall:=StaticBody2D.new();wall.collision_layer=1;wall.position=Vector2(90.,0.)
 var blocker:=CollisionShape2D.new()
 var rectangle:=RectangleShape2D.new();rectangle.size=Vector2(18.,144.)
 blocker.shape=rectangle;wall.add_child(blocker);scene.add_child(wall)
 var other:=StaticBody2D.new();other.collision_layer=4;other.position=Vector2(0.,-50.)
 var fake_actor_shape:=CollisionShape2D.new()
 var circle:=CircleShape2D.new();circle.radius=17.
 fake_actor_shape.shape=circle;other.add_child(fake_actor_shape);scene.add_child(other)
 for i in 2:await physics_frame
 var space:PhysicsDirectSpaceState2D=root.world_2d.direct_space_state
 var mask=Reveal.new()
 var box:=Rect2(-80.,-50.,300.,120.)
 var other_box:=Rect2(-140.,-120.,80.,99.)
 var far_box:=Rect2(1000.,0.,80.,99.)
 mask.step(space,Vector2.ZERO,1,.016)
 _expect(mask._material==null,"no ray work unless a streamed facade needs a mask")
 _expect(mask.material_for(box,Vector2.ZERO)==null,"initial geometry sample happens in physics, not render")
 mask.step(space,Vector2.ZERO,1,.016)
 _expect(mask.material_for(box,Vector2.ZERO)!=null and mask.material_for(box,Vector2.ZERO)==mask.material_for(other_box,Vector2.ZERO),"affected roofs share one material and one stencil")
 _expect(mask.material_for(far_box,Vector2.ZERO)==null,"distant roof keeps ordinary render state")
 _expect(_distance(mask,0)<85. and _distance(mask,0)>77.,"line of sight stops at the actual wall, not at a drawing")
 _expect(_distance(mask,18)>290. and _distance(mask,36)>290.,"open street and shoulder retain a continuous view beyond the hero")
 _expect(_distance(mask,108)>290.,"actors do not change the terrain stencil")
 _expect(mask.material_for(box,Vector2(170.,0.))==null,"teleport cannot reuse the previous street's view")
 mask.step(space,Vector2(167.,0.),1,.016)
 _expect(_distance(mask,72)<70. and _distance(mask,72)>64.,"opposite side uses its own true wall intersections")
 wall.queue_free()
 for i in 3:await physics_frame
 mask.material_for(box,Vector2(167.,0.))
 mask.step(space,Vector2(167.,0.),2,.016)
 _expect(_distance(mask,72)>290.,"published/removed geometry refreshes the stencil")
 mask.suspend()
 _expect(mask.material_for(box,Vector2(167.,0.))==null,"leaving the playable street invalidates the stencil")
 print("METROPOLIS_STREET_REVEAL checks=",checks," failures=",failures)
 quit(failures)

func _distance(mask,i:int)->float:
 return mask._ranges.get_pixel(i,0).r*Reveal.RADIUS

func _expect(condition:bool,what:String)->void:
 checks+=1
 if not condition:failures+=1;printerr("FAIL "+what)
