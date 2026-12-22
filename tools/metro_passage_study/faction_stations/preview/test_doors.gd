extends SceneTree
const Fixture:=preload("res://fixture.gd")
var errors:=0
var count:=0
func check(cond:bool,msg:String)->void:
	count+=1
	if not cond: errors+=1;push_error(msg)
func _initialize():call_deferred("run")
func wait_phys(n:int):
	for i in n:await physics_frame
func run():
	var f:=Fixture.new();root.add_child(f)
	var folder:=OS.get_environment("RUIN_MODELS")
	f.install(folder,not folder.is_empty())
	check(not f.failed,"assets")
	var player:=CharacterBody3D.new();root.add_child(player)
	var shape:=CollisionShape3D.new();var capsule:=CapsuleShape3D.new();capsule.radius=.235;capsule.height=1.54;shape.shape=capsule;player.add_child(shape)
	player.collision_layer=1;player.collision_mask=6;player.position=Vector3(0,1.,0)
	await wait_phys(3)
	for name in f.doors:
		var d:Node=f.doors[name];var hinge:Vector3=d.hinge_world
		var centred:=hinge+Vector3(-.72,.80,d.width*.50)
		var probe:=Transform3D(Basis.IDENTITY,centred)
		check(player.test_move(probe,Vector3(1.40,0.,0.)),name+" closed does not stop capsule")
		check(not d.interact(Vector3(-12.,1.,0)),name+" remote use")
		check(f.use_nearby(centred+Vector3(.19,.28,.05)),name+" usable")
		await wait_phys(65)
		check(absf(d.angle-88.)<.1,name+" opens")
		check(not player.test_move(probe,Vector3(1.40,0.,0.)),name+" open blocks")
		# From the other side the very same door can be closed. An occupant within its swept arc holds it open.
		player.position=hinge+Vector3(.41,.82,d.width*.51)
		check(d.interact(d.handle()+Vector3(.11,.08,.04)),name+" reverse use")
		await wait_phys(62)
		check(d.contact_stops>0 and d.angle>1.,name+" crush protection")
		player.position=Vector3(0,1,0);await wait_phys(65)
		check(d.angle<.1 and player.test_move(probe,Vector3(1.40,0.,0.)),name+" close/relock")
	f.queue_free();player.queue_free();await wait_phys(2)
	print("PHYSICAL DOORS: ",count-errors,"/",count,"; errors=",errors)
	quit(1 if errors else 0)
