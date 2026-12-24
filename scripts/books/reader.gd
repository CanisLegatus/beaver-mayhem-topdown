extends Control
const FullFrame=preload("res://scripts/systems/full_frame.gd")
## Stable reader lifecycle; the entire interaction takes place on one physical book.
signal closed(last_page:int)
signal changed(page:int)
signal revealed

const Binding=preload("res://scripts/books/job_bindings.gd")
const Cover=preload("res://scripts/books/cover.gd")
const PAPER=preload("res://assets/audio/sfx/page.ogg")
# Avoid the source recording's sharp initial crack. The last, much softer
# contact in this same take is appropriate for the leaf meeting the stack.
const RUSTLE_FROM:=0.065
const LAND_FROM:=0.322
const TEXTURE_SIZE:=Vector2i(640,816)
const LEFT:=0
const RIGHT:=1
const FACE:=2
const REVERSE:=3
var pages:Array[String]=[]
var book_title:=""
var book_style:="zamshel"
## Zero is the title spread's right page. Later spreads use their left page index.
var page_index:=0
var _target_page:=0
var _direction:=0
var _pointer:=-2 # -1 is mouse, nonnegative is a touch ID.
var _edge:=0
var _scroll_side:=-1
var _axis:=0
var _origin:=Vector2.ZERO
var _last:=Vector2.ZERO
var _last_ms:=0
var _raw_speed:=0.0
var _fold:=0.0
var _speed:=0.0
var _goal:=0.0
var _drag_goal:=0.0
var _drag_y:=0.0
var _closed:=false
var _screens:Array[SubViewport]=[]
var _texts:Array[RichTextLabel]=[]
var _drawn_index:Array[int]=[-2,-2,-2,-2]
var _inspection:SubViewportContainer
var _inspection_view:SubViewport
var _cover:Cover
var _close:Button
var _reading:=false
var _opening:=false
var _orbit_dragged:=false
var _rustle:AudioStreamPlayer
var _landing:AudioStreamPlayer
var _rustle_started:=false
var _canceled_turn:=false
var _travel_peak:=0.0
var _approach_speed:=0.0
var effects_muted:=false:
 set(value):
  effects_muted=value
  if value:_stop_paper()

func setup(title:String, manuscript:Array, start_page:int=0,style:String="zamshel")->void:
 book_title=title
 book_style=style
 pages.assign(manuscript)
 if pages.is_empty():pages.append("")
 var saved:=clampi(start_page,0,pages.size()-1)
 page_index=saved if saved==0 or saved%2==1 else saved-1
 _target_page=page_index
 _closed=false
 _stop_paper()
 if is_node_ready():
  _direction=0
  _reading=false
  _opening=false
  _pointer=-2
  _cover.set_binding(book_title,book_style)
  _cover.reset_view()
  _paint_spread(page_index)

func _ready()->void:
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 process_mode=Node.PROCESS_MODE_ALWAYS
 mouse_filter=Control.MOUSE_FILTER_STOP
 if pages.is_empty():pages.append("")
 _rustle=_paper_player()
 _landing=_paper_player()
 for i in 4:
  var surface:=SubViewport.new()
  surface.size=TEXTURE_SIZE
  surface.render_target_update_mode=SubViewport.UPDATE_ONCE
  surface.canvas_item_default_texture_filter=Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
  add_child(surface)
  _screens.append(surface)
  var paper:=TextureRect.new()
  paper.size=Vector2(TEXTURE_SIZE)
  paper.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
  var grain:=GradientTexture2D.new()
  grain.width=64
  grain.height=12
  grain.fill_from=Vector2.ZERO if i in [LEFT,REVERSE] else Vector2.RIGHT
  grain.fill_to=Vector2.RIGHT if i in [LEFT,REVERSE] else Vector2.ZERO
  grain.gradient=Gradient.new()
  grain.gradient.offsets=PackedFloat32Array([0.0,0.10,0.8,1.0])
  grain.gradient.colors=PackedColorArray([Color("#e7d4a9"),Color("#f0e2c0"),Color("#f0e1bd"),Color("#caba95")])
  paper.texture=grain
  surface.add_child(paper)
  var body:=RichTextLabel.new()
  body.position=Vector2(48,52)
  body.size=Vector2(544,718)
  body.add_theme_font_size_override("normal_font_size",28)
  body.add_theme_constant_override("line_separation",4)
  body.add_theme_color_override("default_color",Color("#2b251c"))
  surface.add_child(body)
  var invisible:=StyleBoxEmpty.new()
  for style in ["scroll","scroll_focus","grabber","grabber_highlight","grabber_pressed"]:
   body.get_v_scroll_bar().add_theme_stylebox_override(style,invisible)
  if Binding.valid(book_style):
   var press=Binding.ITEMS[book_style.substr(4)]
   var ink=Color(press[0]).darkened(.14)
   body.bbcode_enabled=true
   body.position=Vector2(48,70)
   body.size=Vector2(544,695)
   body.add_theme_font_size_override("normal_font_size",29)
   var imprint=Label.new()
   imprint.text=press[3];imprint.position=Vector2(48,15)
   imprint.add_theme_font_size_override("font_size",22);imprint.add_theme_color_override("font_color",ink)
   surface.add_child(imprint)
   for y in [52,780]:
    var rule=ColorRect.new();rule.position=Vector2(48,y);rule.size=Vector2(544,3);rule.color=ink;surface.add_child(rule)
   var folio=Label.new();folio.name="Folio";folio.position=Vector2(485,15);folio.size=Vector2(107,30)
   folio.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;folio.add_theme_font_size_override("font_size",22)
   folio.add_theme_color_override("font_color",ink);surface.add_child(folio)
  _texts.append(body)
 _inspection=SubViewportContainer.new()
 _inspection.stretch=true
 _inspection.mouse_filter=Control.MOUSE_FILTER_IGNORE
 add_child(_inspection)
 _inspection_view=SubViewport.new()
 _inspection_view.own_world_3d=true
 _inspection_view.msaa_3d=Viewport.MSAA_2X
 _inspection_view.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE
 _inspection.add_child(_inspection_view)
 _cover=Cover.new()
 _cover.binding_id=book_style
 _inspection_view.add_child(_cover)
 _cover.set_binding(book_title,book_style)
 _close=Button.new()
 _close.flat=true
 _close.text="×"
 _close.tooltip_text="Закрыть книгу"
 _close.focus_mode=Control.FOCUS_NONE
 _close.add_theme_font_size_override("font_size",25)
 _close.modulate=Color(1.0,0.96,0.83,0.72)
 _close.pressed.connect(close_reader)
 add_child(_close)
 resized.connect(_layout)
 _layout()
 _paint_spread(page_index)

func _paper_player()->AudioStreamPlayer:
 var player:=AudioStreamPlayer.new()
 player.bus=&"SFX"
 player.stream=PAPER
 add_child(player)
 return player

func _stop_paper()->void:
 if is_instance_valid(_rustle):_rustle.stop()
 if is_instance_valid(_landing):_landing.stop()

func _paper_motion(previous:float,delta:float)->void:
 var travel_speed:=absf(_fold-previous)/maxf(0.001,delta)
 _travel_peak=maxf(_travel_peak,_fold)
 if _pointer==-2 and absf(_fold-_goal)<0.14 and absf(_fold-_goal)<absf(previous-_goal):
  _approach_speed=maxf(_approach_speed,travel_speed)
 if effects_muted:return
 if not _rustle_started and _fold>=0.085 and travel_speed>=0.82:
  _rustle_started=true
  _landing.stop()
  _rustle.volume_db=lerpf(-20.0,-10.0,clampf(travel_speed/5.0,0.0,1.0))
  _rustle.pitch_scale=lerpf(0.88,1.17,clampf(travel_speed/5.0,0.0,1.0))
  _rustle.play(RUSTLE_FROM)
 elif _rustle.playing:
  var target_db:=lerpf(-34.0,-10.0,clampf(travel_speed/5.0,0.0,1.0))
  _rustle.volume_db=lerpf(_rustle.volume_db,target_db,clampf(10.0*delta,0.0,1.0))

func _paper_lands(committed:bool)->void:
 if effects_muted or _canceled_turn or _travel_peak<0.24 or _approach_speed<0.28:return
 if _rustle.playing:_rustle.volume_db=minf(_rustle.volume_db,-30.0)
 _landing.volume_db=lerpf(-24.0,-16.0,clampf(_approach_speed/2.5,0.0,1.0))
 if not committed:_landing.volume_db-=5.0
 _landing.pitch_scale=lerpf(0.92,1.13,clampf(_approach_speed/2.5,0.0,1.0))
 _landing.play(LAND_FROM)

func _layout()->void:
 _inspection.size=size
 _cover.frame_aspect(size.x/maxf(1.0,size.y))
 var safe:=FullFrame.local_safe(self)
 if not safe.has_area():safe=Rect2(Vector2.ZERO,size)
 _close.position=Vector2(maxf(safe.position.x,safe.end.x-52.0),safe.position.y+5.)
 _close.size=Vector2(48,48)

func _right(index:int)->int:
 return 0 if index==0 else index+1

func _left(index:int)->int:
 return -1 if index==0 else index

func _paint(surface:int,index:int)->void:
 var copy=pages[index] if index>=0 and index<pages.size() else ""
 if Binding.valid(book_style):
  _screens[surface].get_node("Folio").text="%02d / %02d"%[index+1,pages.size()] if copy!="" else ""
  if copy!="":
   var ink=Binding.ITEMS[book_style.substr(4)][0]
   var chunks=copy.split("\n",true,1)
   copy="[font_size=36][color=#%s]%s[/color][/font_size]\n\n%s"%[ink,chunks[0],chunks[1] if chunks.size()>1 else ""]
 _texts[surface].text=copy
 _texts[surface].get_v_scroll_bar().value=0
 _drawn_index[surface]=index
 _screens[surface].render_target_update_mode=SubViewport.UPDATE_ONCE

func _paint_spread(index:int)->void:
 _paint(LEFT,_left(index))
 _paint(RIGHT,_right(index))
 _cover.set_facing_pages(_screens[LEFT].get_texture(),_screens[RIGHT].get_texture(),_left(index)>=0)

func open_book()->void:
 if _closed or _reading or _opening:return
 _opening=true
 _pointer=-2
 _cover.start_open()

func close_reader()->void:
 if _closed:return
 _closed=true
 _stop_paper()
 _pointer=-2
 closed.emit(page_index)

func request_turn(direction:int)->void:
 ## Programmatic/keyboard accessibility route only; no page navigation UI.
 if _closed or not _reading or _direction!=0:return
 if _start_turn(signi(direction)):
  _goal=1.0
  _speed=0.8

func _start_turn(direction:int)->bool:
 var next:=_right(page_index)+1 if direction>0 else maxi(0,page_index-2)
 if direction==0 or next==page_index or next>=pages.size():return false
 _target_page=next
 _direction=direction
 _rustle.stop()
 _rustle_started=false
 _canceled_turn=false
 _travel_peak=0.0
 _approach_speed=0.0
 var moving_side:=RIGHT if direction>0 else LEFT
 var moving_index:=_right(page_index) if direction>0 else _left(page_index)
 var reverse_index:=_left(next) if direction>0 else _right(next)
 var next_index:=_right(next) if direction>0 else _left(next)
 var scroll_pos:=_texts[moving_side].get_v_scroll_bar().value
 _paint(FACE,moving_index)
 _texts[FACE].get_v_scroll_bar().value=scroll_pos
 _paint(REVERSE,reverse_index)
 _paint(moving_side,next_index)
 _cover.set_facing_pages(_screens[LEFT].get_texture(),_screens[RIGHT].get_texture(),_left(page_index)>=0 or direction<0)
 _fold=0.0
 _speed=0.0
 _drag_y=0.0
 _goal=0.0
 _drag_goal=0.0
 _cover.start_leaf(_screens[FACE].get_texture(),_screens[REVERSE].get_texture(),direction)
 return true

func _press(id:int,p:Vector2)->void:
 if _closed or _opening or _pointer!=-2 or _direction!=0:return
 if not Rect2(Vector2.ZERO,size).has_point(p):return
 if not _reading:
  _cover.hold_still()
  _orbit_dragged=false
 else:
  var local:=_cover.page_point(p)
  if not local.is_finite():return
  _edge=0
  _scroll_side=LEFT if local.x<Cover.SPINE_X else RIGHT
  if local.x>Cover.SPINE_X+Cover.LEAF_WIDTH*0.68:_edge=1
  elif local.x<Cover.SPINE_X-Cover.LEAF_WIDTH*0.68:_edge=-1
 _pointer=id
 _axis=0
 _origin=p
 _last=p
 _last_ms=Time.get_ticks_msec()
 _raw_speed=0.0

func _drag(id:int,p:Vector2)->void:
 if _pointer!=id:return
 var shift:=p-_origin
 var tick:=Time.get_ticks_msec()
 var elapsed:=clampf(float(tick-_last_ms)*0.001,0.008,0.25)
 if not _reading:
  if shift.length()>9.0:_orbit_dragged=true
  if _orbit_dragged:_cover.drag(p-_last,elapsed)
  _last=p
  _last_ms=tick
  return
 if _axis==0 and shift.length()>11.0:
  if _edge!=0 and -shift.x*float(_edge)>absf(shift.y)*1.12:
   _axis=1
   _start_turn(_edge)
  elif absf(shift.y)>absf(shift.x):
   _axis=2
 if _axis==1 and _direction!=0:
  var reach:=_cover.projected_leaf_width()*0.88
  _drag_goal=clampf(-shift.x*_direction/reach,0.0,1.0)
  _raw_speed=lerpf(_raw_speed,clampf(-float(_direction)*(p.x-_last.x)/(reach*elapsed),-7.5,7.5),0.52)
  _drag_y=clampf(shift.y/maxf(1.0,size.y),-0.18,0.18)
 elif _axis==2 and _scroll_side>=0:
  _scroll(_scroll_side,(_last.y-p.y)*float(TEXTURE_SIZE.y)/maxf(1.0,size.y))
 _last=p
 _last_ms=tick

func _release(id:int,p:Vector2,canceled:=false)->void:
 if _pointer!=id:return
 var idle:=Time.get_ticks_msec()-_last_ms
 if p.distance_squared_to(_last)>2.0:_drag(id,p)
 _pointer=-2
 if not _reading:
  if idle>130:_cover.hold_still()
  if not canceled and not _orbit_dragged and _cover.hit(p):open_book()
  return
 if _direction!=0:
  var speed:=_raw_speed if idle<130 else 0.0
  var commit:=not canceled and (_drag_goal>=0.40 or (_drag_goal>0.09 and speed>1.55))
  _canceled_turn=canceled
  _goal=1.0 if commit else 0.0
  _speed=clampf(speed,-4.0,4.0) if not canceled else 0.0

func _scroll(side:int,amount:float)->void:
 if _drawn_index[side]<0 or _drawn_index[side]>=pages.size():return
 var scroller:=_texts[side].get_v_scroll_bar()
 scroller.value=clampf(scroller.value+amount,0.0,maxf(0.0,scroller.max_value-scroller.page))
 _screens[side].render_target_update_mode=SubViewport.UPDATE_ONCE

func _notification(what:int)->void:
 if what not in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED] or not is_node_ready():return
 # Android does not guarantee a final pointer release after backgrounding.
 if _pointer!=-2:_release(_pointer,_last,true)
 _stop_paper()

func _gui_input(event:InputEvent)->void:
 if event is InputEventScreenTouch:
  if event.pressed:_press(event.index,event.position)
  else:_release(event.index,event.position,event.canceled)
  accept_event()
 elif event is InputEventScreenDrag:
  _drag(event.index,event.position)
  accept_event()
 elif event is InputEventMouseButton and event.device!=InputEvent.DEVICE_ID_EMULATION:
  if event.button_index==MOUSE_BUTTON_LEFT:
   if event.pressed:_press(-1,event.position)
   else:_release(-1,event.position)
   accept_event()
  elif _reading and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
   var local:=_cover.page_point(event.position)
   if local.is_finite():_scroll(LEFT if local.x<Cover.SPINE_X else RIGHT,-75.0 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 75.0)
   accept_event()
 elif event is InputEventMouseMotion and event.device!=InputEvent.DEVICE_ID_EMULATION and _pointer==-1:
  _drag(-1,event.position)
  accept_event()

func _input(event:InputEvent)->void:
 if not is_visible_in_tree() or _closed:return
 if event is InputEventKey and event.pressed and not event.echo:
  if event.keycode==KEY_ESCAPE:close_reader()
  elif not _reading and event.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:open_book()
  elif event.keycode in [KEY_LEFT,KEY_PAGEUP]:request_turn(-1)
  elif event.keycode in [KEY_RIGHT,KEY_PAGEDOWN]:request_turn(1)
  else:return
  get_viewport().set_input_as_handled()

func _process(delta:float)->void:
 if _closed:return
 if not _reading:
  if _cover.advance(delta,_pointer!=-2):
   _reading=true
   _opening=false
   revealed.emit()
  return
 if _direction==0:return
 var target:=_drag_goal if _pointer!=-2 else _goal
 var previous:=_fold
 var remaining:=minf(delta,0.05)
 # Substep the spring so low-framerate and high-refresh phones behave alike.
 while remaining>0.0001:
  var dt:=minf(remaining,1.0/120.0)
  _speed+=((target-_fold)*(320.0 if _pointer!=-2 else 158.0)-_speed*21.0)*dt
  _fold=clampf(_fold+_speed*dt,0.0,1.0)
  remaining-=dt
 _cover.flex_leaf(_fold,_drag_y)
 _paper_motion(previous,minf(delta,0.05))
 if _pointer==-2 and absf(_fold-_goal)<0.004 and absf(_speed)<0.045:
  var commit:=_goal>0.5
  _paper_lands(commit)
  if commit:page_index=_target_page
  _direction=0
  _fold=0.0
  _cover.end_leaf()
  _paint_spread(page_index)
  if commit:changed.emit(page_index)
