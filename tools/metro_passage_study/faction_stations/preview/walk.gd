extends Node3D
## Focused annex hands-on station preview. Never overwrites or starts the real game.
const Fixture:=preload("res://fixture.gd")
var station:=Fixture.new();var visitor:=CharacterBody3D.new();var camera:=Camera3D.new()
var pitch:=0.;var state:=Label.new();var hint:=Label.new();var floors:=[0,0]
var visibility:=preload("res://section_visibility.gd").new()
var lighting:=preload("res://station_lighting.gd").new()
func _ready():
	var folder:=OS.get_environment("RUIN_MODELS")
	add_child(station);station.install(folder)
	if station.failed:return
	var defs:=preload("res://station_lighting.gd").read_views()
	if defs.is_empty():push_error("No fixture plan, refusing misleading walk preview");return
	lighting.install(station,OS.get_environment("FACTION"),defs)
	preload("res://walk_routes.gd").std(station)
	var col:=CollisionShape3D.new();var cap:=CapsuleShape3D.new();cap.radius=.235;cap.height=1.54;col.shape=cap;visitor.add_child(col);visitor.collision_layer=1;visitor.collision_mask=6;add_child(visitor)
	visitor.position=Vector3(3.41,.84,-4.35);visitor.add_child(camera);camera.position.y=.74;camera.current=true;visitor.rotation.y=-PI/2.;lighting.update(camera.global_position,true)
	add_child(state);state.position=Vector2(12,10);state.text="СТЕНД МЕТРО · WASD/стрелки · E / ЛКМ дверь · Esc отпустить мышь"
	add_child(hint);hint.position=Vector2(12,40)
func _unhandled_input(ev:InputEvent)->void:
	if ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_LEFT and ev.pressed:
		if Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
		else:_use()
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode==KEY_E:_use()
		if ev.keycode==KEY_ESCAPE:Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	if ev is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		visitor.rotation.y-=ev.relative.x*.0021;pitch=clampf(pitch-ev.relative.y*.0021,-1.2,1.2);camera.rotation.x=pitch
func _use():
	var from:=camera.global_position
	if station.use_nearby(from):hint.text="Створка движется"
	else:hint.text="Подойдите к ручке"
func _physics_process(delta:float):
	if station.failed:return
	var dir:=Vector3(float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),0.,float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))-float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
	dir=visitor.global_transform.basis*dir.normalized();visitor.velocity.x=dir.x*2.7;visitor.velocity.z=dir.z*2.7;visitor.velocity.y-=delta*9.8;visitor.move_and_slide();lighting.update(camera.global_position);visibility.update(camera,station)
	if visitor.position.y< -10.:visitor.position=Vector3(3.4,.84,-4.35);visitor.velocity=Vector3.ZERO
