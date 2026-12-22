extends "res://scripts/social_dialogue/field_topics.gd"
# Only our branch stand instantiates this adapter. No production script changed.
func get_actor(g,id:String,mode:String)->Dictionary:
 var p:Dictionary=super.get_actor(g,id,mode)
 if p.is_empty():return {}
 var meeting:Vector2i=g.active_portal.cell if mode=="interior" else Vector2i((g.player.position/800.).floor())
 return g.social_dialogue.bind_local(p,g.level.model.investigation.people.get(id,{}),meeting,g.level.model.world_pack.layout_id)
