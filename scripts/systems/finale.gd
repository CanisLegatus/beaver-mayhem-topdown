extends Node
var game
var script_index=0
var page=0
var age=0.0
var car:Sprite2D
var shadow:Node2D
var npc_start=Vector2.ZERO
var boarded=false
var flame:Node2D
var car_ground=Vector2.ZERO
var jet_clock=0.0
const SCRIPTS=[
 [["TRUMP","Your dam? Tremendous. Best dam I have ever seen."],["BEAVER","It's a puddle. Your rocket made the hole."],["TRUMP","Then we have the greatest puddle. I own the air rights."],["BEAVER","Fine. Pay the wood tax before takeoff."]],
 [["BEAVER","Your engineers threw 600 pages at me."],["TRUMP","Paperwork. Very powerful. Nobody knows paper like me."],["BEAVER","I ate the environmental assessment."],["TRUMP","Perfect. A paperless deal. Start the engines."]],
 [["TRUMP","I know the best beavers. Incredible teeth."],["BEAVER","Then stop financing the lumberjacks."],["TRUMP","We will build a dam. The rockets will pay for it."],["BEAVER","Cash first. No orbital cheques."]],
 [["BEAVER","Is that a sports car with rocket engines?"],["TRUMP","A tremendous car. Zero to the Moon. Very fast."],["BEAVER","Does it have a forestry permit?"],["TRUMP","We are about to leave that jurisdiction."]]]
func begin(g):
 game=g;page=0;script_index=posmod(game.world_seed,SCRIPTS.size());game.mode="comic";game.controls.reset();game.trump.talking=true
 render_page()
func render_page():
 var line=SCRIPTS[script_index][page]
 game.view.comic(line[0],line[1],page,SCRIPTS[script_index].size(),advance)
func advance():
 game.sound.play_sfx("page")
 page+=1
 if page<SCRIPTS[script_index].size():render_page()
 else:takeoff()
func takeoff():
 game.mode="cutscene";game.view.panel.hide();game.trump.talking=false
 npc_start=game.trump.position
 age=0;boarded=false;jet_clock=0
 game.trump.walking=true
 car_ground=game.level.model.trump.outside+Vector2(0,-210)
 car=Sprite2D.new();car.texture=game.assets.get_texture("roadster")
 car.position=car_ground;car.scale=Vector2.ONE*(preload("res://scripts/balance.gd").ROADSTER_WIDTH/car.texture.get_width());car.z_index=3800;game.world.add_child(car)
 shadow=Node2D.new();shadow.position=car.position;shadow.z_index=4;game.world.add_child(shadow)
 shadow.draw.connect(func():
  shadow.draw_set_transform(Vector2.ZERO,0,Vector2(1,.55));shadow.draw_circle(Vector2.ZERO,68,Color(0,0,0,.4)))
 # Preserve a clear exterior boarding route from every supported interior.
 flame=Node2D.new();car.add_child(flame);flame.z_index=-1
 flame.draw.connect(func():
  if not boarded:return
  var width=car.texture.get_width();var height=car.texture.get_height()
  for side in [-1,1]:
   var x=side*width*.18
   var tex=game.assets.get_texture("fx_jet")
   var length=height*(.4+sin(age*35)*.025)
   flame.draw_set_transform(Vector2(x,height*.43),-PI/2)
   if tex:flame.draw_texture_rect(tex,Rect2(-length,-length/2,length,length),false)
  flame.draw_set_transform(Vector2.ZERO))
 set_process(true)
func _process(dt):
 if not is_instance_valid(game) or game.mode!="cutscene":return
 age+=dt
 if flame:flame.queue_redraw()
 var exterior=game.level.model.trump.outside
 var entry=Vector2(game.level.model.trump.cell)*800+Vector2(600,420)
 if age<1.2:
  var first=entry if game.level.model.trump.inside else exterior
  game.trump.position=npc_start.lerp(first,smoothstep(0,1,age/1.2))
 elif age<2.4:game.trump.position=entry.lerp(exterior,smoothstep(0,1,(age-1.2)/1.2)) if game.level.model.trump.inside else exterior
 elif age<3.2:
  game.trump.position=exterior.lerp(car_ground+Vector2(45,30),smoothstep(0,1,(age-2.4)/.8))
  game.trump.visual.modulate.a=1-(age-2.4)/.8
 else:
  if not boarded:boarded=true;game.trump.walking=false;game.trump.hide();game.sound.play_sfx("rocket_ignite")
  jet_clock-=dt
  if jet_clock<=0:game.sound.play_sfx("rocket_flight");jet_clock=.75
  var t=age-3.2
  car.position=car_ground+Vector2(sin(t*16)*maxf(0,3-t),-t*t*50)
  car.scale=Vector2.ONE*(preload("res://scripts/balance.gd").ROADSTER_WIDTH/car.texture.get_width())*(1+t*.35)
  shadow.scale=Vector2.ONE*maxf(.05,1-t*.23);shadow.modulate.a=maxf(0,1-t*.24)
  if int(age*60)%3==0:
   for side in [-1,1]:
    var nozzle=car.position+Vector2(side*car.texture.get_width()*.18,car.texture.get_height()*.48)*car.scale
    game.burst(nozzle,Color("ffbc65"),3);game.smoke(nozzle)
   game.atmosphere.flash(car.position,Color("ffba69"),.12,2.2)
  if t>1.5:car.modulate.a=maxf(0,1-(t-1.5)/1.8)
  if age>6.8:
   game.strategy.state.achievements["roadster"]=true;game.strategy.state.target.state="Awaiting Transfer";game.strategy.state.target.last_move=game.strategy.state.time;game.strategy.state.event("The Roadster deal was completed. The sandbox continues.")
   game.camera.position=Vector2.ZERO;game.camera.reset_smoothing()
   game.sound.play_sfx("victory");game.show_screen("victory");car.queue_free();shadow.queue_free();set_process(false)
   return
 var focus=game.trump.position.lerp(car_ground,.5) if not boarded else car.position
 game.camera.global_position=game.camera.global_position.lerp(focus,1-exp(-dt*5))
