extends RefCounted
## Actual Sculta weapon, paws and projectile meshes. Sixteen reusable
## MeshInstance3D slots, local to this visit; one viewmodel-only fill.
const CLASSIC=preload("res://assets/interior_combat/classic_view.res")
const LOG=preload("res://assets/interior_combat/log.res")
const AXE=preload("res://assets/interior_combat/axe.res")
const BLUE=preload("res://assets/interior_combat/blueprint.res")
const SPARK=preload("res://assets/interior_combat/spark.res")
const MAX_FX:=16
var station
var weapon:MeshInstance3D
var muzzle:MeshInstance3D
var hand:Node3D
var fill:OmniLight3D
var edge:TextureRect
var pool:Array[MeshInstance3D]=[]
var gait:=0.
var walk_blend:=0.
var hurt:=0.
var recoil:=0.
var flash:=0.
var last_hp:=0
var hp_valid:=false
var motion_scale:=1.
var held_key:=""
var offset:=Vector3.ZERO
var roll:=0.
var pitch_kick:=0.
var cue:Label
var compass:Label
var outgoing:StandardMaterial3D
var incoming:StandardMaterial3D
var hit_time:=0.
var hit_kill:=false
var direction_time:=0.
var debris:Array[Dictionary]=[]
var impacts:Array[Dictionary]=[]

func mount(s)->void:
 station=s
 # Real authored Sculta mesh, including both gripped paws and sleeves.
 weapon=MeshInstance3D.new();weapon.name="HeldClassicLauncher3D";weapon.mesh=CLASSIC
 weapon.layers=1<<19;weapon.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 s.camera.add_child(weapon)
 weapon.rotation=Vector3(.090,-.04,.025);weapon.scale=Vector3.ONE*.60
 muzzle=MeshInstance3D.new();muzzle.name="HeldMuzzle3D";muzzle.mesh=SPARK
 muzzle.layers=1<<19;muzzle.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 muzzle.position=Vector3(0.,0.,-.367);weapon.add_child(muzzle);muzzle.hide()
 # A single soft camera fill on a dedicated layer; no station geometry
 # receives this light, no shadows or per-projectile lights.
 fill=OmniLight3D.new();fill.light_color=Color("#ffe6c0");fill.light_energy=.45
 fill.omni_range=1.6;fill.light_cull_mask=1<<19;fill.position=Vector3(-.25,.25,-.2)
 s.camera.add_child(fill);fill.hide()
 weapon.hide()
 edge=TextureRect.new();edge.name="ConfirmDamageEdge";edge.mouse_filter=Control.MOUSE_FILTER_IGNORE
 var tex:=GradientTexture2D.new();tex.width=64;tex.height=64;tex.fill=GradientTexture2D.FILL_RADIAL
 tex.fill_from=Vector2(.5,.5);tex.fill_to=Vector2(1.,1.)
 var grad:=Gradient.new();grad.offsets=PackedFloat32Array([0.,.54,.87,1.]);grad.colors=PackedColorArray([Color(1.,0.07,.06,0.),Color(1.,.07,.06,0.),Color(.86,.06,.04,.65),Color(.74,.04,.02,1.)])
 tex.gradient=grad;edge.texture=tex;edge.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 s.add_child(edge);s.move_child(edge,1);edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);edge.modulate=Color(1,1,1,0);edge.hide()
 cue=_screen_label("MetroCombatCrosshair",Vector2(.5,.5),Vector2.ZERO,23)
 compass=_screen_label("MetroHitDirection",Vector2(.5,.5),Vector2.ZERO,26)
 var plume:=BoxMesh.new();plume.size=Vector3(.034,.034,.64)
 outgoing=_tracer_material(Color("#ffd199"));incoming=_tracer_material(Color("#76e6ff"))
 for i in MAX_FX:
  var fx:=MeshInstance3D.new();fx.name="MetroGameFX3D%d"%i;fx.mesh=LOG
  fx.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;fx.hide();s.root_3d.add_child(fx);pool.append(fx)
  var tail:=MeshInstance3D.new();tail.name="TravelTrail";tail.mesh=plume
  tail.material_override=incoming;tail.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  fx.add_child(tail);tail.position.z=.42;tail.hide()

func _screen_label(label_name:String,anchor:Vector2,offset_px:Vector2,font_px:int)->Label:
 var label:=Label.new();label.name=label_name;label.mouse_filter=Control.MOUSE_FILTER_IGNORE
 label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 label.add_theme_font_size_override("font_size",font_px)
 label.add_theme_color_override("font_outline_color",Color("#111b22"));label.add_theme_constant_override("outline_size",5)
 station.add_child(label);label.anchor_left=anchor.x;label.anchor_right=anchor.x;label.anchor_top=anchor.y;label.anchor_bottom=anchor.y
 label.offset_left=-22.+offset_px.x;label.offset_right=22.+offset_px.x;label.offset_top=-19.+offset_px.y;label.offset_bottom=19.+offset_px.y
 label.hide();return label

func _tracer_material(tint:Color)->StandardMaterial3D:
 var material:=StandardMaterial3D.new()
 material.albedo_color=tint;material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 return material

func set_friendly(fx:MeshInstance3D,friendly:bool)->void:
 var tail:MeshInstance3D=fx.get_node("TravelTrail")
 tail.material_override=outgoing if friendly else incoming
 tail.show()

func _visually_armed()->bool:
 return station.game.equipment.combat and station.game.equipment.uses_classic()

func update(dt:float,moved:float,walking:bool)->void:
 var game=station.game
 motion_scale=1.0 if game.graphics.interior_motion else 0.0
 if game.low_quality:motion_scale*=.70
 if hp_valid and game.player.hp<last_hp:confirm_damage()
 last_hp=game.player.hp;hp_valid=true
 hurt=move_toward(hurt,0.,dt*2.7);recoil=move_toward(recoil,0.,dt*8.6);flash=maxf(0.,flash-dt)
 if walking and moved>.0001:gait+=moved*5.7
 walk_blend=move_toward(walk_blend,1. if walking and moved>.0001 else 0.,dt*5.)
 var sway:=sin(gait)*walk_blend
 var lift:=(.5-.5*cos(gait*2.))*walk_blend
 offset=Vector3(.014*sway,.026*lift,0.)*motion_scale
 roll=(.007*sway+sin(hurt*8.)*.009*hurt)*motion_scale
 pitch_kick=(.017*hurt-.024*recoil)*motion_scale
 edge.visible=hurt>0.005;edge.modulate.a=.67*hurt
 weapon.visible=_visually_armed() and not game.player.dead
 weapon.scale=Vector3.ONE*.60
 weapon.position=Vector3(.090+.010*sway*motion_scale,-.225+.010*lift*motion_scale,-.625+recoil*.045*motion_scale)
 weapon.rotation=Vector3(.090+recoil*.035*motion_scale,-.04,.025+.014*sway*motion_scale)
 fill.visible=weapon.visible
 muzzle.visible=weapon.visible and flash>0.
 hit_time=maxf(0.,hit_time-dt);direction_time=maxf(0.,direction_time-dt)
 cue.visible=weapon.visible and station.field_hud_available();cue.text="✕" if hit_time>0. else "·"
 cue.modulate=Color("#ff9d67") if hit_time>0. and hit_kill else Color("#fff0c7") if hit_time>0. else Color(1.,1.,1.,.72)
 compass.visible=direction_time>0. and station.field_hud_available();compass.modulate=Color(1.,.33,.23,clampf(direction_time*3.,.0,1.))
 muzzle.scale=Vector3.ONE*(1.+.5*flash/.10)
 for item in debris.duplicate():
  item.age+=dt
  item.v.y-=12.5*dt
  var next:Vector3=item.fx.global_position+item.v*dt
  if next.y<item.floor:
   next.y=item.floor;item.v.y=absf(item.v.y)*.52;item.v.x*=.54;item.v.z*=.54
   item.contacts+=1
  item.fx.global_position=next
  item.fx.rotate_object_local(Vector3.RIGHT,dt*(7.-item.contacts*1.6))
  if item.contacts>=3 or item.age>1.23:item.fx.hide();debris.erase(item)
 for item in impacts.duplicate():
  item.left-=dt;item.sprite.scale=Vector3.ONE*maxf(.08,item.left/.14)
  if item.left<=0.:item.sprite.hide();impacts.erase(item)

func confirm_hit(killed:bool)->void:
 hit_time=.36 if killed else .24;hit_kill=killed

func confirm_damage(origin:=Vector3.INF)->void:
 # Persistent directional feedback remains with reduced motion enabled.
 hurt=1.
 if not origin.is_finite():return
 var local:Vector3=station.camera.to_local(origin)
 var side:=Vector2(local.x,local.z)
 if side.length_squared()<.001:side=Vector2.UP
 var point:=side.normalized()*55.
 compass.offset_left=point.x-22.;compass.offset_right=point.x+22.
 compass.offset_top=point.y-19.;compass.offset_bottom=point.y+19.
 compass.text=("›" if side.x>0. else "‹") if absf(side.x)>absf(side.y) else ("⌄" if side.y>0. else "⌃")
 direction_time=.62

func player_fired()->void:
 recoil=1.;flash=.09

func tip()->Vector3:
 return muzzle.global_position if is_instance_valid(muzzle) and weapon.visible else station.camera.global_position

func obtain(kind:String)->MeshInstance3D:
 for fx in pool:
  if fx.visible:continue
  fx.mesh=AXE if kind=="axe" else BLUE if kind=="blueprint" else SPARK if kind=="impact" else LOG
  fx.set_meta("metro_projectile_kind",kind);fx.scale=Vector3.ONE;fx.rotation=Vector3.ZERO
  fx.get_node("TravelTrail").hide()
  return fx
 return null

func place(fx:MeshInstance3D,p:Vector3)->void:
 if not is_instance_valid(fx):return
 fx.global_position=p;fx.show()

func orient(fx:MeshInstance3D,direction:Vector3,phase:float)->void:
 if not is_instance_valid(fx) or direction.length_squared()<.001:return
 var axis:=direction.normalized()
 var up:=Vector3.RIGHT if absf(axis.dot(Vector3.UP))>.97 else Vector3.UP
 fx.look_at(fx.global_position+axis,up)
 var kind:String=fx.get_meta("metro_projectile_kind","log")
 if kind=="axe":fx.rotate_object_local(Vector3.RIGHT,phase*TAU*1.35)
 elif kind=="blueprint":fx.rotate_object_local(Vector3.RIGHT,.32*sin(phase*TAU*2.));fx.rotate_object_local(Vector3.FORWARD,phase*TAU*.50)
 else:fx.rotate_object_local(Vector3.FORWARD,phase*TAU*.45)
 var tail:MeshInstance3D=fx.get_node("TravelTrail")
 if tail.visible:
  var length:=clampf(direction.length()*phase,.025,.64)
  var center:=fx.global_position-axis*(length*.5+.09)
  tail.global_transform=Transform3D(Basis.looking_at(axis,up).scaled_local(Vector3(1.,1.,length/.64)),center)

func clear_debris()->void:
 for piece in debris:
  if is_instance_valid(piece.fx):piece.fx.hide()
 debris.clear()

func rattle_log(floor_point:Vector3,heading:Vector3)->void:
 if debris.size()>=3:return
 var fx:=obtain("log")
 if not is_instance_valid(fx):return
 var drift:=Vector3(heading.x,0.,heading.z).normalized()*-.9
 fx.scale=Vector3.ONE*.88
 place(fx,floor_point+Vector3.UP*1.10)
 debris.append({"fx":fx,"v":drift+Vector3.UP*.25,"floor":floor_point.y+.14,"contacts":0,"age":0.})

func impact(p:Vector3)->void:
 var fx:=obtain("impact")
 if not is_instance_valid(fx):return
 fx.scale=Vector3.ONE*.85;place(fx,p);impacts.append({"sprite":fx,"left":.125})
