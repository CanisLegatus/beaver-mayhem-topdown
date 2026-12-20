extends RefCounted
## Mount authored station meshes without adding a simulation, collider or light.
## A hall may move during a train journey; mounts always stay in hall-local space.
const ROOT := "res://assets/metro/station_art/"
const STYLES := ["beaver", "redneck", "spacex", "neutral", "outcast"]
const REAR_TRIM_END := 16.97
const REAR_TRIM_WIDTH := 14.55
const REAR_OPENING := 2.54
const NEAR := Vector3(0., -6.4, 15.77)
const FAR := Vector3(0., -6.4, 52.77)
const WATER := preload("res://scripts/transit/metro_creek.gdshader")
# Small shared relief sets for captures. Assign by district's story,
# not mutable ownership or unstable station enumeration.
const OUTCAST_BY_STOP := {
 "medny":"reliquary", "park":"vigils", "sosny":"vigils", "rynok":"ossuary",
 "sad":"vigils", "delyanka":"ossuary", "zaprud":"reliquary", "plotina":"vigils",
 "zarech":"ossuary", "kosmo":"reliquary", "ples":"reliquary", "vysota":"vigils",
 "lug":"ossuary", "depo":"ossuary", "lukomorye":"reliquary", "vyshka":"vigils",
 "kurgan":"ossuary", "ozera":"vigils", "utes":"reliquary"
}


var near := Node3D.new()
var far := Node3D.new()
var entrance := Node3D.new()
var entrance_style := ""
var platform_source := ""
var landmark_source := ""
var wing_source := ""
var active_style := ""
var _entrance_source := ""
var _key := ""
var _creek: ShaderMaterial

func install(parent: Node3D) -> void:
 near.name = "ScultaNearPlatform"
 near.position = NEAR
 parent.add_child(near)
 far.name = "ScultaFarPlatform"
 far.position = FAR
 far.rotation.y = PI
 parent.add_child(far)
 entrance.name = "ScultaEntrance"
 parent.add_child(entrance)

static func source(style: String, slug: String) -> String:
 if style not in STYLES or not safe_slug(slug):return ""
 return ROOT + style + "/" + slug + ".glb"

static func safe_slug(slug: String) -> bool:
 if slug.is_empty() or slug.length() > 56:return false
 for c: String in slug:
  if not ((c >= "a" and c <= "z") or (c >= "0" and c <= "9") or c == "_" or c == "-"):return false
 return true

static func _valid_visual(node: Node) -> bool:
 if not node is Node3D or node.get_script() != null:return false
 if node is CollisionObject3D or node is CollisionShape3D or node is CollisionPolygon3D or node is Camera3D or node is Light3D:return false
 if node is AudioStreamPlayer3D or node is GPUParticles3D or node is CPUParticles3D or node is NavigationRegion3D:return false
 for child: Node in node.get_children():
  if not _valid_visual(child):return false
 return true

static func _has_mesh(node: Node) -> bool:
 if node is MeshInstance3D and node.mesh != null:return true
 for child: Node in node.get_children():
  if _has_mesh(child):return true
 return false

static func _read(path: String) -> PackedScene:
 if path.is_empty() or not ResourceLoader.exists(path, "PackedScene"):return null
 return load(path) as PackedScene

static func _make(scene: PackedScene) -> Node3D:
 if scene == null:return null
 var node := scene.instantiate()
 if not _valid_visual(node) or not _has_mesh(node):
  node.free()
  return null
 return node as Node3D

static func _clear(holder: Node3D) -> void:
 for child: Node in holder.get_children():
  holder.remove_child(child)
  child.free()

func _prepare(node: Node, flow: bool) -> void:
 if node is MeshInstance3D:
  # Depend on existing metro luminaires and cheap baked material shading.
  # Each imported hall model is kept to a small count of batched surfaces.
  node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  if flow and node.mesh != null:
   for i in node.mesh.get_surface_count():
    var material: Material = node.get_active_material(i)
    if material == null or not material.resource_name.to_lower().begins_with("creek_water_calm"):continue
    if _creek == null:
     _creek = ShaderMaterial.new()
     _creek.shader = WATER
    node.set_surface_override_material(i, _creek)
 for child: Node in node.get_children():_prepare(child, flow)

func _pair(path: String) -> bool:
 var scene := _read(path)
 var left := _make(scene)
 if left == null:return false
 var right: Node3D = scene.instantiate()
 _prepare(left, false)
 _prepare(right, false)
 near.add_child(left)
 far.add_child(right)
 return true

func apply(stop: Dictionary, style: String) -> void:
 var family: String = style if style in STYLES else "neutral"
 var slug := str(stop.get("pa_key", ""))
 var key := "%s/%s/%s" % [stop.get("id", ""), family, slug]
 if key == _key:return
 _key = key
 active_style = family
 var full := source(family, slug)
 var base := source(family, "platform")
 var landmark := source(family, slug + "_landmark") if not slug.is_empty() else ""
 _clear(near)
 _clear(far)
 platform_source = ""
 landmark_source = ""
 wing_source = ""
 if safe_slug(slug) and slug not in ["platform", "entrance", "wings"] and _pair(full):platform_source = full
 elif _pair(base):platform_source = base
 if not platform_source.is_empty():
  var wings := source(family, "wings")
  if _pair(wings):wing_source = wings
  if _pair(landmark):landmark_source = landmark
  elif family == "outcast":
   var variants := ["ossuary", "vigils", "reliquary"]
   var variant: String = OUTCAST_BY_STOP.get(slug, variants[posmod(str(stop.get("id","")).hash(), variants.size())])
   var alternate := source("outcast", variant + "_landmark")
   if _pair(alternate):landmark_source = alternate
 var entry := source(family, "entrance")
 if entry == _entrance_source:return
 _clear(entrance)
 entrance_style = ""
 _entrance_source = entry
 var model := _make(_read(entry))
 if model != null:
  _prepare(model, family == "beaver")
  entrance.add_child(model)
  entrance_style = family

func blocks_rear_trim(canonical_pose: Vector2) -> bool:
 var x:=absf(canonical_pose.x)
 if platform_source.is_empty() or canonical_pose.y>=REAR_TRIM_END:return false
 if x>REAR_OPENING and x<REAR_TRIM_WIDTH:return true
 # Stop the camera clipping the wing's back wall, but leave the mouths
 # of the east and west transfer passages completely walkable.
 return not wing_source.is_empty() and x>=14.82 and x<27.55 and absf(x-20.)>1.62

func step(depth: float, aboard: bool) -> void:
 near.visible = depth >= 10.5 or aboard
 far.visible = depth >= 15.4 or aboard
 entrance.visible = depth < 27.42 and not aboard
