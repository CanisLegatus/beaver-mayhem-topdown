extends RefCounted

static func prop_bounds(prop)->Rect2:
 var size=Vector2(26,26) if prop.type.begins_with("tree") else Vector2(60,34) if prop.type in ["logs","timber","tractor","cart","fallen_tree","workbench","sawmill_machine"] else Vector2(30,30)
 return Rect2(prop.position-size*.5,size)

static func solid_prop(type:String)->bool:
 return type not in ["wheat","corn","flowers","roots","garden"]
