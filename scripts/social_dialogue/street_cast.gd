extends Node2D
## The world reads eight fixed anchors, not the resident census. At most the
## people within the local stream are materialized. Each anchor has one native
## talk target and never registers as a merchant, story witness or combat actor.
const Places=preload("res://scripts/social_dialogue/placements.gd")
const Octants=preload("res://scripts/visual/octant_art.gd")
const Size=preload("res://scripts/visual/actor_proportions.gd")
const ART={"beaver":"civilian_beaver","redneck":"civilian_redneck","spacex":"civilian_spacex","outcast":"district_outcast/resident","neutral":"district_hamlet/stepan"}
class Meeting extends Node2D:
 var case_id:String
 var afraid:=false
 var role:="social_meeting"
 var display_name:String
 var art_key:String
 var octants:=Octants.new()
 var sprite:Sprite2D
var game
var live:Dictionary={}
func setup(g)->void:
 game=g;name="AuthoredDialogueCast"
 # Match the existing streamed ring. No extra per-frame process or timer.
 game.level.local_pages_changed.connect(refresh_local)
 refresh_local()
func refresh_local()->void:
 if not Places.supported(game) or not is_instance_valid(game.player):return
 for at:Dictionary in Places.SITES:
  if at.place!="street":continue
  var id:String=at.id;var xy:Vector2=at.at
  var active=live.get(id)
  if not game.level.loaded.has(Vector2i((xy/800.).floor())):
   if is_instance_valid(active):
    remove_child(active);active.queue_free()
   live.erase(id);continue
  if is_instance_valid(active):continue
  if game.level.blocked(xy,16.):continue
  var source:=Places.row(game,at)
  if source.is_empty():continue
  var actor:=Meeting.new()
  actor.case_id=id;actor.display_name=source.name;actor.position=xy;actor.z_index=80
  actor.set_meta("person_id",id)
  var art:=Sprite2D.new()
  actor.art_key=ART.get(source.faction,"civilian_worker");actor.sprite=art
  art.texture=load("res://assets/"+actor.art_key+".png") as Texture2D
  if art.texture!=null:
   art.scale=Vector2.ONE*Size.fit(art.texture,Size.CIVILIAN)
   art.offset=Size.center(art.texture)
   actor.add_child(art)
   actor.octants.bearing=posmod(id.hash(),8)
   actor.octants.render_sprite(art,actor.art_key,Size.CIVILIAN)
  add_child(actor);live[id]=actor
func closest(before:Node2D,radius:float)->Node2D:
 var selected:=before
 for actor:Node2D in live.values():
  if not is_instance_valid(actor) or actor.is_queued_for_deletion() or not actor.is_visible_in_tree():continue
  var d:float=actor.position.distance_to(game.player.position)
  if d<radius and game.line_clear(game.player.position,actor.position):
   selected=actor;radius=d
 if selected is Meeting and is_instance_valid(selected.sprite):
  selected.octants.advance(Vector2.ZERO,1.,game.player.position-selected.position,true)
  selected.octants.render_sprite(selected.sprite,selected.art_key,Size.CIVILIAN)
 return selected
func owns(actor:Node2D)->bool:
 return is_instance_valid(actor) and actor.get_parent()==self and live.get(actor.case_id)==actor
