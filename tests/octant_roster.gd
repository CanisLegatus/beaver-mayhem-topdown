extends SceneTree
const O=preload("res://scripts/visual/octant_art.gd")
const Turn=preload("res://scripts/equipment/hero_turn.gd")
const ROSTER=["civilian_beaver","civilian_redneck","civilian_spacex","civilian_worker","district_hamlet/stepan","district_hamlet/agafya","district_outcast/resident","district_outcast/resident_seer","beaver","lumberjack","engineer","musk","outcast","outcast_leader","elder","raskolnikov","civilian_cook","keeper","worker","npc_cook","resident","npc_farmer","trump","district_frontier/beaver_resident","district_frontier/neutral_resident","district_frontier/outcast_resident"]
var require_full:=false
var capture_video:=false
var checks:=0
var bad:=0
var capt:=""
var actors:Array[Sprite2D]=[]
var controllers:Array=[]
func ck(ok:bool,what:String)->void:
 checks+=1
 if not ok:bad+=1;printerr("FAIL ",what)
func _initialize()->void:_run.call_deferred()
func _run()->void:
 for a in OS.get_cmdline_user_args():
  if a.begins_with("--capture-dir="):capt=a.trim_prefix("--capture-dir=")
  if a=="--require-full":require_full=true
  if a=="--capture-video":capture_video=true
 root.size=Vector2i(1280,720);root.content_scale_size=root.size
 var stage:=Node2D.new();root.add_child(stage)
 var bg:=ColorRect.new();bg.color=Color("344e49");bg.size=Vector2(1280,720);stage.add_child(bg)
 var title:=Label.new();title.text="BEAVER MAYHEM  /  DIRECTIONAL CAST  /  26 ACTIVE ARCHETYPES";title.position=Vector2(30,14);title.add_theme_font_size_override("font_size",22);stage.add_child(title)
 for ix in ROSTER.size():
  var key:String=ROSTER[ix];ck(O.animated(key),key+" animated atlas")
  var t:=O.sheet(key);var frames:=O.moving_frames(key)
  ck(t!=null and t.get_size()==Vector2(960,192*(frames+1)),key+" valid authored rectangles")
  if require_full:ck(frames>=8 and frames<=12,key+" at least eight whole gait sprites")
  var o=O.new();var s:=Sprite2D.new();stage.add_child(s)
  s.position=Vector2(90+(ix%9)*137,160+(ix/9)*211)
  var l:=Label.new();l.text=key.get_file();l.position=s.position+Vector2(-67,83);l.size=Vector2(134,22);l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;l.add_theme_font_size_override("font_size",13);stage.add_child(l)
  for yaw in range(8):
   o.bearing=yaw
   for pose in range(frames+1):
    o.walking=pose>0
    o.phase=O.phase_center(key,frames,pose)
    ck(o.frame_for(key)==pose,key+" exact frame selection")
    ck(o.render_sprite(s,key,126.),key+" drawable")
    ck(s.texture is AtlasTexture and s.rotation==0. and s.flip_h==(yaw>4),key+" upright exact direction")
    ck(s.texture.region.position==Vector2(Turn.canonical(yaw)*192,pose*192),key+" correct atlas cell")
    ck(s.scale.is_equal_approx(Vector2.ONE*126./O.CONTENT),key+" consistent scale")
  var a:=O.texture(key,2,1);var b:=O.texture(key,2,2)
  ck(a!=b and a!=O.texture(key,2,0),key+" different stance textures")
  var states:Dictionary={}
  for k in 180:
   o.advance(Vector2(.75,0.),.016);states[o.frame_for(key)]=true
  ck(o.bearing==2 and states.size()==(frames if frames>2 else 3),key+" displacement-driven gait")
  var distance:float=o.distance_walked;o.advance(Vector2.ZERO,.016)
  ck(o.frame_for(key)==0 and o.distance_walked==distance,key+" stop without treadmill")
  actors.append(s);controllers.append(o)
 for i in actors.size():
  var o=controllers[i];o.bearing=i%8;o.walking=false;o.render_sprite(actors[i],ROSTER[i],126.)
 if not capt.is_empty() and DisplayServer.get_name()!="headless":
  for f in range(192):
   var yaw:=int(f/24)%8
   for i in actors.size():
    var o=controllers[i];o.advance(Turn.BEARINGS[yaw]*3.5,.04);o.render_sprite(actors[i],ROSTER[i],126.)
   await process_frame;await RenderingServer.frame_post_draw
   var im:=root.get_texture().get_image()
   if capture_video:im.save_jpg(capt.path_join("frame-%03d.jpg"%f),.88)
   else:im.save_png(capt.path_join("frame-%03d.png"%f))
 print("CHARACTER OCTANTS ",checks-bad,"/",checks," checks; ",ROSTER.size()," active atlases")
 quit(1 if bad>0 else 0)
