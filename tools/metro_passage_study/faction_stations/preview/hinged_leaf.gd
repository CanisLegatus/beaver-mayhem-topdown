extends AnimatableBody3D
## Same fitted, non-teleporting, solid 3D leaf for every block/faction. Opening requires explicit interaction and clearance.
var target_open:=false
var angle:=0.0
var width:=1.18
var height:=2.20
var bottom:=.035
var hinge_world:=Vector3.ZERO
var swing:=1.
var interaction_radius:=1.75
var contact_stops:=0
var lockout:=false
var slab:=BoxShape3D.new()
var kin:=CollisionShape3D.new()
const MAX_ANGLE:=88.0
const ANGLE_SPEED:=128.
func install(hinge:Vector3,w:float,h:float,low:float,sgn:float=1.0)->void:
	sync_to_physics=false
	hinge_world=hinge;width=w;height=h;bottom=low;swing=sgn;position=hinge
	collision_layer=2;collision_mask=1
	slab.size=Vector3(.080,h-low-.035,w-.062)
	kin.shape=slab;kin.position=Vector3(0.,low+slab.size.y*.5,.030+slab.size.z*.5);add_child(kin)
func handle()->Vector3:return global_transform*Vector3(0,1.0,width-.13)
func interact(from:Vector3)->bool:
	if lockout or from.distance_to(handle())>interaction_radius:return false
	target_open=not target_open
	return true
func _physics_process(delta:float)->void:
	var target:=MAX_ANGLE if target_open else 0.
	if is_equal_approx(angle,target):return
	var next:=move_toward(angle,target,ANGLE_SPEED*delta)
	# Probe the whole arc in at most 2-degree slices: prevents tunnelling and crushing a player in the doorway.
	var steps:=maxi(1,ceili(absf(next-angle)/2.0))
	for it in steps:
		var step:=lerpf(angle,next,float(it+1)/steps)
		var rot:=Basis(Vector3.UP,deg_to_rad(swing*step))
		var q:=PhysicsShapeQueryParameters3D.new();q.shape=slab
		q.transform=Transform3D(rot,hinge_world+rot*kin.position);q.collision_mask=1;q.exclude=[get_rid()]
		q.collide_with_bodies=true;q.collide_with_areas=false;q.margin=.007
		if not get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():
			contact_stops+=1;return
	angle=next;rotation.y=deg_to_rad(swing*angle)
