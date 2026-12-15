extends RefCounted

static func mounted(game:Node,property:String,deadline_ms:int=7000)->bool:
 var deadline:=Time.get_ticks_msec()+deadline_ms
 while (not is_instance_valid(game.get(property)) or is_instance_valid(game.get("activity_veil"))) and Time.get_ticks_msec()<deadline:
  await game.get_tree().process_frame
 return is_instance_valid(game.get(property)) and not is_instance_valid(game.get("activity_veil"))
