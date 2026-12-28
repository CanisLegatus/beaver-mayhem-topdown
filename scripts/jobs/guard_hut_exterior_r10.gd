extends RefCounted
## Existing interior, shutter, rear leaf, and their physics are authoritative.
## This one additive, exterior-only authored shell includes the pitched roof;
## no replacement node, floor, collider, or interaction logic is introduced.
const SHELL:="res://assets/jobs/guard/keeper-exterior-r10.glb"
static func mount(table:Control)->Node3D:
 if not is_instance_valid(table) or not is_instance_valid(table.get("booth_roof")):return null
 var existing:=table.booth_roof.get_node_or_null("GuardHutExteriorR10") as Node3D
 if is_instance_valid(existing):return existing
 var asset:=load(SHELL) as PackedScene
 if not asset:return null
 var hut:=asset.instantiate() as Node3D
 if not is_instance_valid(hut):return null
 hut.name="GuardHutExteriorR10"
 # The real tested booth and roof use the same metre-space coordinate
 # frame (identity transform). Parent to the roof for matching lifetime
 # and visibility, not to the swinging rear service door.
 table.booth_roof.add_child(hut)
 hut.transform=Transform3D.IDENTITY
 return hut
