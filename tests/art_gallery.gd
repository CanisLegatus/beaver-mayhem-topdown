extends SceneTree
var canvas
var assets
var records=[]
func _initialize():call_deferred("run")
func run():
 root.size=Vector2i(1440,1680);root.content_scale_size=root.size;root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
 assets=preload("res://scripts/systems/asset_bank.gd").new();assets.warm()
 records=JSON.parse_string(FileAccess.get_file_as_string("res://assets/source/art-refresh/manifest.json")).records
 canvas=Node2D.new();root.add_child(canvas);canvas.draw.connect(draw_gallery)
 await create_timer(.3).timeout;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("res://docs/evidence/art-refresh/game-scale-gallery.png")
 canvas.queue_free();await process_frame;quit()
func draw_gallery():
 canvas.draw_rect(Rect2(0,0,1440,1680),Color("18342e"))
 canvas.draw_string(ThemeDB.fallback_font,Vector2(24,28),"BEAVER MAYHEM — imagegen assets / original style anchors",HORIZONTAL_ALIGNMENT_LEFT,-1,22,Color("e9cc8b"))
 for i in range(4):
  var name=["player_0","lumberjack_0","keeper_0","tree"][i]
  var tex=assets.get_texture(name)
  if tex:
   var size=tex.get_size()/maxf(tex.get_width(),tex.get_height())*100
   canvas.draw_texture_rect(tex,Rect2(Vector2(90+i*180,100)-size/2,size),false)
  canvas.draw_string(ThemeDB.fallback_font,Vector2(30+i*180,165),name+" (original)",HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("b5c7af"))
 for i in range(records.size()):
  var entry=records[i];var tex=assets.get_texture(entry.name)
  var point=Vector2(30+(i%8)*177,205+(i/8)*180)
  canvas.draw_rect(Rect2(point,Vector2(160,150)),Color("29483c"))
  if tex:
   var side=125 if entry.name.begins_with("tree") else 105
   var size=tex.get_size()/maxf(tex.get_width(),tex.get_height())*side
   canvas.draw_texture_rect(tex,Rect2(point+Vector2(80,75)-size/2,size),false)
  canvas.draw_string(ThemeDB.fallback_font,point+Vector2(0,169),entry.name,HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("e8d09b"))
