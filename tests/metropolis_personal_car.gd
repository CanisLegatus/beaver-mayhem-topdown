extends SceneTree
# Isolated test data only. Run with -- --world-30x-metropolis.
const Game=preload("res://scripts/game.gd")
const Atlas=preload("res://scripts/home/residence_atlas.gd")
const Car=preload("res://scripts/transit/personal_car.gd")
const Save=preload("res://scripts/investigation/save_store.gd")
var g
var failures:=0
var checks:=0
func _initialize()->void:_run.call_deferred()
func check(t:bool,label:String)->void:
 checks+=1
 if not t:failures+=1;printerr("FAIL "+label)
 else:print("PASS "+label)
func key(code:Key)->void:
 var ev:=InputEventKey.new();ev.keycode=code;ev.physical_keycode=code;ev.pressed=true
 g._input(ev)
func touch_car(hud,index:int,key_name:String,down:bool)->void:
 var ev:=InputEventScreenTouch.new()
 ev.index=index;ev.position=hud.get_global_transform_with_canvas()*hud.regions[key_name].get_center();ev.pressed=down
 g._input(ev)
func drag_car(hud,index:int,at:Vector2)->void:
 var ev:=InputEventScreenDrag.new()
 ev.index=index;ev.position=hud.get_global_transform_with_canvas()*at
 g._input(ev)
func wait_for_physics(count:int)->void:
 for i in count:await physics_frame
func _run()->void:
 if OS.get_environment("XDG_DATA_HOME").is_empty() or (FileAccess.file_exists(Save.WORLD_30X_METROPOLIS_V2_PATH) or FileAccess.file_exists(Save.WORLD_30X_NEIGHBORHOODS_PATH) or FileAccess.file_exists(Save.WORLD_30X_DISTRICT_IDENTITY_PATH)):quit(2);return
 g=Game.new();root.add_child(g)
 var start:=Time.get_ticks_msec()
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()-start<80000:await process_frame
 if g.level==null or g.mode=="loading":quit(2);return
 var preferred:Dictionary={}
 for id:String in (["lumber-pine-128"] if "--single-residence-drive-qa" in OS.get_cmdline_user_args() else ["beaver-bank-127","spacex-orbit-078","lumber-pine-128"]):
  g.mode="residence";g._confirm_residence(id)
  if g.mode!="home" or not is_instance_valid(g.personal_car):quit(2);return
  g._close_home()
  await wait_for_physics(3)
  var c:Car=g.personal_car
  var site:Dictionary=g.level.home_site
  check(c.park_position.is_finite() and c.park_position==c.position and site.door.distance_to(c.position)<300.,"one car at actual nearby home: "+id)
  check(c.address==id and c.collision_mask==1 and not g.level.blocked(c.position,18.),"clear static-only driveway: "+id)
  var arrival:=c.position.move_toward(site.door,82.)
  g.player.position=arrival
  check(c.can_board(),"usable walk-in from actual residence: "+id)
  key(KEY_E);key(KEY_E)
  check(not c.driving and g.player.kit_avatar.visible and not g.player.visual.visible and g.player.position==arrival and not g.level.blocked(g.player.position,17.),"stationary E exits to exactly the valid boarding shoulder: "+id)
  preferred=site
 var car:Car=g.personal_car
 var approach:=car.position+Vector2(-74.,0.)
 if g.level.blocked(approach,18.) or not g.line_clear(approach,car.position):approach=car.position+Vector2(0.,60.)
 g.player.position=approach
 check(car.can_board(),"actual local enter eligibility")
 key(KEY_E)
 check(g.driving_personal_car() and not g.player.visual.visible and not g.player.kit_avatar.visible and g.player.position==car.position,"same player boarded via gameplay E")
 car.set_physics_process(false)
 car.hud._process(0.)
 touch_car(car.hud,1,"gas",true);touch_car(car.hud,4,"right",true)
 check(car.hud.axes()==Vector3(1.,0.,1.) and g.controls.left_id<0 and g.controls.right_id<0,"two simultaneous driving touches do not leak to walking/fire")
 drag_car(car.hud,4,car.hud.regions["left"].get_center())
 check(car.hud.axes()==Vector3(1.,0.,-1.),"same steering finger countersteers without touching gas")
 var right:Rect2=car.hud.regions["right"]
 drag_car(car.hud,4,Vector2(right.end.x+40.,right.get_center().y))
 check(car.hud.axes()==Vector3(1.,0.,0.) and g.controls.left_id<0,"drag out releases only steering without walking input")
 drag_car(car.hud,4,right.get_center())
 check(car.hud.axes()==Vector3(1.,0.,1.),"drag back restores steering")
 var cancel:=InputEventScreenTouch.new()
 cancel.index=4;cancel.canceled=true;cancel.position=car.hud.get_global_transform_with_canvas()*right.get_center()
 g._input(cancel)
 check(car.hud.axes()==Vector3(1.,0.,0.),"touch cancellation clears only captured steering")
 touch_car(car.hud,1,"gas",false)
 check(car.hud.axes()==Vector3.ZERO,"releasing touches clears steering and throttle")
 var road:Vector2=preferred.path
 car.position=road;car.rotation=PI*.5;car.speed=0.;g.player.position=road
 var enemy_car:=CharacterBody2D.new()
 enemy_car.collision_layer=4
 var body:=CollisionShape2D.new();var geom:=RectangleShape2D.new();geom.size=Vector2(50.,110.);body.shape=geom;enemy_car.add_child(body)
 enemy_car.position=road+Vector2(0.,111.);g.world.add_child(enemy_car)
 await wait_for_physics(3)
 var start_road:=car.position
 for i in 100:
  car.advance(1.,0.,0.,1./60.)
  if i%5==0:await process_frame
 check(car.position.y>enemy_car.position.y and car.hp==Car.HP and car.speed>200.,"crossed a real layer-4 vehicle collider without hesitation")
 check(car.position.distance_to(start_road)>80. and car.speed<Car.HANDLING_REFERENCE_SPEED*.70,"gradual throttle from rest")
 enemy_car.queue_free()
 car.position=road;car.rotation=PI*.5;car.speed=Car.HANDLING_REFERENCE_SPEED-1.
 car._reset_dynamics();car.drive_effort=1.
 # Already accelerating on a real road, before reaching the next junction.
 for i in 14:car.advance(1.,0.,0.,1./60.)
 print("ROAD_CAP_CROSSING ",car.speed," cap=",car.top_speed()," travelled=",car.position.distance_to(road))
 check(car.speed>Car.HANDLING_REFERENCE_SPEED+5. and car.speed<car.top_speed() and g.player.position==car.position,"passed the old cap on a physical road without camera/world separation")
 car.position=road;car.speed=180.
 for i in 55:car.advance(0.,1.,0.,1./60.)
 check(absf(car.speed)<.5,"service brake stops before selecting reverse")
 for i in 43:car.advance(0.,1.,0.,1./60.)
 check(car.speed<-25. and car.speed>=-Car.MAX_REVERSE,"reverse only after a deliberate hold")
 car.position=road;car.rotation=PI*.5;car.speed=260.
 var previous_turn:=car.rotation
 for i in 16:car.advance(1.,0.,1.,1./60.)
 check(car.rotation>previous_turn+.06,"steering tilts the real hull while in motion")
 var front:Vector2=preferred.rect.end-Vector2(preferred.rect.size.x*.5,0.)
 var contact_origin:=front+Vector2(0.,92.)
 car.position=contact_origin;car.rotation=-PI*.5;car.speed=Car.HANDLING_REFERENCE_SPEED*.54
 for i in 13:car.advance(1.,0.,0.,1./60.)
 check(car.hp<Car.HP and car.hp>20. and car.position.y>=front.y+55.,"medium impact hits physical house and lowers chassis HP")
 var after_medium:=car.hp
 var contact_count:=car.collision_count
 for i in 36:car.advance(1.,0.,0.,1./60.)
 check(car.hp==after_medium and car.collision_count==contact_count,"holding gas on the wall does not repeat the impact")
 car.position=road;car.rotation=PI*.5;car.speed=0.;g.player.position=road
 var save_return:=Save.new().save_game(g)
 check(save_return==OK,"normal isolated F5 save writes the owned-car state")
 var before_load_id:=car.get_instance_id()
 key(KEY_F9)
 if g.mode=="notice":g.resume()
 await wait_for_physics(4)
 car=g.personal_car
 check(car.get_instance_id()!=before_load_id and car.driving and car.hp==after_medium and car.position.distance_squared_to(road)<1.,"F9 restores one parked-in-place occupied car, chassis and gameplay")
 car.set_physics_process(false)
 car.position=contact_origin;car.rotation=-PI*.5;car.speed=Car.HANDLING_REFERENCE_SPEED
 car.hp=45.;car.impact_lock=0.
 var had_fx:int=g.explosions.size()
 for i in 10:car.advance(1.,0.,0.,1./60.)
 check(car.wrecked and car.hp==0. and g.player.dead and not car.driving and g.death_presentation_active(),"hard crash wrecks vehicle and enters common death presentation")
 check(g.explosions.size()>had_fx and g.death_presentation.source=="vehicle" and g.player.position==car.position,"verified explosion, source and camera subject")
 var wreck_at:=car.position
 var had_ride:=car.get_instance_id()
 for i in 110:
  if not g.death_presentation_active():break
  g.death_presentation._process(1./60.)
 if g.death_presentation_active():g.death_presentation._process(.4)
 check(car.wrecked and car.position==wreck_at,"wreck does not vanish at death/panel transition")
 if g.mode=="building":g._close_separate(false)
 if g.player.dead:g.player.dead=false
 g.mode="playing";g.player.position=wreck_at+Vector2(0.,1730.)
 g.camera.reset_smoothing();g.camera.force_update_scroll();g.actor_view_frame=-1
 car._physics_process(1./60.)
 check(car.get_instance_id()==had_ride and car.hp==Car.HP and not car.wrecked and car.position==car.park_position,"only same car is restored back at actual house after retreat")
 print("METROPOLIS_PERSONAL_CAR ",checks," checks, ",failures," failures")
 quit(0 if failures==0 else 1)
