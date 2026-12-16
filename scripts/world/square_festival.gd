extends Node2D
## A weekly local observation at the native square: no extra NPC, button, physics,
## simulation, or save state. The festival does not operate a second shop.
const CivicClock=preload("res://scripts/strategy/civilian_life.gd")
const AUDIO_PATH="res://assets/quarter_civic/evening_bell.ogg"
const WEEK:=7
const START:=19.0*30.
const END:=21.0*30.
const BOARD_RADIUS:=165.
const ARRIVAL_RADIUS:=87.
const POLL:=.22
const WINDOW_TEXT:="19:00–21:00"

var game
var site:Dictionary={}
var bell:AudioStreamPlayer2D
var board_text:=""
var illuminated:=false
var heard_day:=-1
var skipped_day:=-1
var clock:=0.

static func calendar(at:float)->Dictionary:
 var t:=maxf(0.,at)+CivicClock.OPEN
 var daytime:=fposmod(t,CivicClock.DAY)
 var day:=1+floori(t/CivicClock.DAY)
 var active:=day%WEEK==0 and daytime>=START and daytime<END
 var upcoming:=day+posmod(-day,WEEK)
 if day==upcoming and daytime>=END:upcoming+=WEEK
 return {"day":day,"active":active,"today":day==upcoming,"next":upcoming}

func setup(owner)->bool:
 game=owner
 var model=game.level.model
 if model.generation<9 or model.district_pilot.is_empty():return false
 var plaza:Dictionary=model.district_pilot.get("plaza",{})
 if plaza.is_empty() or not model.chunks.has(plaza.cell):return false
 var parcel:Dictionary=model.chunks[plaza.cell]
 var matching:Array=parcel.get("quarter_art_sites",[]).filter(func(row):
  return row.get("parcel_id","")==plaza.id and row.get("render_variant","")=="market_square")
 if matching.is_empty() or matching[0].rect!=plaza.footprint:return false
 var point:Vector2=plaza.workpoint
 var court:Rect2=plaza.footprint
 if not court.has_point(point):return false
 var flame:=point
 for prop:Dictionary in parcel.props:
  if prop.get("regional_art","")=="quarter_civic/monument" and court.has_point(prop.position):
   flame=prop.position;break
 var toward:Vector2=plaza.normal
 site={"zone":plaza.zone,"rect":court,"point":point,"flame":flame,
  "board":point+toward*36.+toward.orthogonal()*21.+Vector2.DOWN*17.}
 name="SquareFestival"
 z_index=3486
 # Interior/transit pauses the parent world. This one presentation Node
 # remains able to stop its own tail, rather than pause/replay it on exit.
 process_mode=Node.PROCESS_MODE_ALWAYS
 visibility_changed.connect(_visibility_changed)
 if ResourceLoader.exists(AUDIO_PATH):
  var stream:=load(AUDIO_PATH) as AudioStream
  if stream!=null:
   bell=AudioStreamPlayer2D.new()
   bell.name="EveningBell";bell.bus="SFX";bell.position=flame;bell.stream=stream
   bell.max_distance=230.;bell.attenuation=1.3;bell.volume_db=-13.
   add_child(bell)
 return true

func _visibility_changed()->void:
 if not is_visible_in_tree():_quiet()

func _quiet()->void:
 if is_instance_valid(bell) and bell.playing:bell.stop()
 _presentation("",false)

func _presentation(text:String,light:bool)->void:
 if board_text==text and illuminated==light:return
 board_text=text;illuminated=light;queue_redraw()

func _process(dt:float)->void:
 if site.is_empty() or not is_instance_valid(game) or not is_instance_valid(game.strategy):return
 var on_street:bool=game.mode=="playing" and is_visible_in_tree() and is_instance_valid(game.player) and not game.player.dead
 var distance:float=game.player.position.distance_squared_to(Vector2(site.point)) if on_street else INF
 if not on_street or distance>BOARD_RADIUS*BOARD_RADIUS:_quiet()
 # Clear audio immediately on departure/mute, independently of board updates.
 elif is_instance_valid(bell) and bell.playing and (distance>ARRIVAL_RADIUS*ARRIVAL_RADIUS or game.sound.muted):
  bell.stop()
 clock-=dt
 if clock>0.:return
 clock=POLL
 var state=game.strategy.state
 var day:=calendar(state.time)
 # If the world is running a fight while the player looks at a map or is
 # across town, don't resurrect that evening on a late return after the fight.
 if day.active and skipped_day!=day.day and _siege(state):
  skipped_day=day.day
  if is_instance_valid(bell):bell.stop()
 if not on_street or distance>BOARD_RADIUS*BOARD_RADIUS:return
 if day.active and skipped_day==day.day:
  _presentation("Вечер огней отменён · в районе бой",false)
 elif day.active:
  _presentation("Вечер огней · до 21:00",true)
  if distance<=ARRIVAL_RADIUS*ARRIVAL_RADIUS and heard_day!=day.day:
   # Consume muted arrivals too. Not a sound queue waiting to surprise
   # the player when they unmute or return to the same evening.
   heard_day=day.day
   if is_instance_valid(bell) and not game.sound.muted:bell.play()
 else:
  if is_instance_valid(bell) and bell.playing:bell.stop()
  _presentation("Вечер огней · "+("сегодня" if day.today else "день %d"%day.next)+" · "+WINDOW_TEXT,false)

func _siege(state)->bool:
 var territory:Dictionary=state.territories.get(site.zone,{})
 return not territory.is_empty() and (territory.get("status","")=="Contested"
  or float(territory.get("capture",0.))>0. or not state.assault_at(site.zone).is_empty())

func _draw()->void:
 if illuminated:
  var p:Vector2=site.flame
  # Warm local pools and unmistakable amber lamps; no new light/physics objects.
  draw_circle(p,53.,Color(1.,.61,.21,.055),true,-1.,true)
  draw_circle(p,31.,Color(1.,.66,.30,.13),true,-1.,true)
  draw_arc(p,26.,.2,TAU-.18,33,Color(1.,.72,.39,.63),1.4,true)
  for off:Vector2 in [Vector2(-45,0),Vector2(45,0),Vector2(0,-36),Vector2(0,36)]:
   var at:=p+off
   if not Rect2(site.rect).grow(-9.).has_point(at):continue
   draw_circle(at,10.,Color(1.,.60,.23,.14),true,-1.,true)
   draw_circle(at,2.9,Color("#ffba61"),true,-1.,true)
   draw_circle(at+Vector2(0,-1.5),1.35,Color("#fff1a6"),true,-1.,true)
 if board_text.is_empty():return
 var font:=ThemeDB.fallback_font
 var width:=font.get_string_size(board_text,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+22.
 var panel:=Rect2(Vector2(site.board)-Vector2(width*.5,13.),Vector2(width,25.))
 var color:=Color("#ffe0a5" if illuminated else "#ccbaa0")
 draw_rect(panel,Color("#272b2ce8"))
 draw_rect(panel,color,false,1.15)
 draw_string(font,panel.position+Vector2(11.,17.),board_text,HORIZONTAL_ALIGNMENT_LEFT,-1,14,color)
