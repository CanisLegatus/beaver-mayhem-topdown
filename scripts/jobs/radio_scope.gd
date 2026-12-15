extends Control
## Stable live display/audio attached to the existing shift screen; never
## stores a Node, stream or PCM in the serializable job Dictionary.
const R=preload("res://scripts/jobs/radio_model.gd")
const GREEN:=Color("8ce7c7")
const WHITE:=Color("f7eed1")
const GOLD:=Color("f4bd6f")
const DIM:=Color("829996")
var ui
var state:Dictionary
var player:AudioStreamPlayer
var rendering:=0.
var sample_clock:=0.0
var tone:=0.
var noise:=0.
var rng:=RandomNumberGenerator.new()
var stream:AudioStreamGenerator
var record_button:Button
var decode_buttons:Array[Button]=[]

func setup(owner,s:Dictionary)->void:
 ui=owner;state=s
 mouse_filter=Control.MOUSE_FILTER_IGNORE
 size=Vector2(960,540)
 # Above the panel's painted area; never intercepts input.
 z_index=4
 rng.seed=int(s.n)+18361
 player=AudioStreamPlayer.new()
 player.bus=&"SFX"
 player.volume_db=-12.5
 stream=AudioStreamGenerator.new()
 stream.mix_rate=16000.;stream.buffer_length=.085
 player.stream=stream
 add_child(player)

func _process(dt:float)->void:
 if not is_instance_valid(ui) or ui.board.game.mode!="jobs" or ui.page!="shift" or ui.board.contract.get("id","")!="radio" or not is_same(ui.board.contract.get("shift",{}),state):
  player.stop();queue_free();return
 var muting:bool=ui.board.game.sound.muted or not state.monitor
 if muting:
  if player.playing:player.stop()
 elif not player.playing:
  sample_clock=state.clock
  player.play()
 if player.playing:_fill()
 rendering+=dt
 if rendering>=.045:
  rendering=0.
  if is_instance_valid(record_button):record_button.text="Прервать" if state.capture>=0 else "Запись"
  for button:Button in decode_buttons:
   if is_instance_valid(button):button.disabled=state.tape<0
  queue_redraw()

func _fill()->void:
 var play:=player.get_stream_playback() as AudioStreamGeneratorPlayback
 if play==null:return
 if absf(sample_clock-float(state.clock))>.17:sample_clock=state.clock
 var count:=mini(680,play.get_frames_available())
 if count<=0:return
 var p:=R.sense(state)
 var spk:=PackedVector2Array()
 spk.resize(count)
 var fixed:int=state.capture if state.capture>=0 else p.id
 var row:Dictionary=state.carriers[fixed] if fixed>=0 else {}
 var bits:Array=R.pulse_bits(row) if not row.is_empty() else []
 var clock_offset:float=float(state.record)-float(state.clock) if state.capture>=0 else -.77*fixed
 var quality:float=p.quality
 var amp:float=p.amp
 var floor_noise:float=p.noise
 var base:=438.+float(fixed)*25.+minf(p.align,11.)*21.
 for i in count:
  var frame:=0
  var tick:=fposmod(sample_clock+clock_offset,R.LENGTH)
  var t:=tick-R.LEAD
  if t>3.*R.CELL and t<3.*R.CELL+R.GROUP_GAP:
   frame=-1
  else:
   if t>=3.*R.CELL+R.GROUP_GAP:t-=R.GROUP_GAP
   frame=floori(t/R.CELL)
  var gate:=0.0
  if frame>=0 and frame<bits.size():
   var elapsed:=t-float(frame)*R.CELL
   gate=clampf(minf(elapsed*110.,(R.pulse_width(int(bits[frame]))-elapsed)*86.),0.,1.)
  noise=lerpf(noise,rng.randf_range(-1.,1.),.26 if not state.narrow else .13)
  var crackle:=noise*floor_noise*(1.05-.76*quality)
  var flutter:=1.-.1*pow(.5+.5*sin(sample_clock*18.0),5.)*(1.-quality)
  tone=fposmod(tone+TAU*(base+sin(sample_clock*17.)*(1.-quality)*35.)/16000.,TAU)
  var value:=crackle+sin(tone)*gate*.59*amp*flutter
  spk[i]=Vector2(value,value)
  sample_clock+=1./16000.
 play.push_buffer(spk)

func _caption(text:String,point:Vector2,font_size:int,tint:Color)->void:
 draw_string(ThemeDB.fallback_font,point,text,HORIZONTAL_ALIGNMENT_LEFT,900,font_size,tint)

func _draw()->void:
 if state.is_empty() or not state.has("radio_format"):return
 var t:float=state.clock
 var r:=Rect2(28,186,536,167)
 draw_rect(r,Color("101e24"))
 draw_rect(r,Color("4c6865"),false,1.5)
 for i in 9:
  var x:=r.position.x+r.size.x*float(i)/8.
  draw_line(Vector2(x,198),Vector2(x,318),Color("274348"),1.)
 for i in 4:
  draw_line(Vector2(30,203.+i*37),Vector2(562,203.+i*37),Color("274348"),1.)
 var spectrum:=PackedVector2Array()
 for i in 113:
  var f:=float(i)*.50
  var a:=.05+.037*(.5+.5*sin(f*11.8+t*4.+sin(f*3.1)))
  for row:Dictionary in state.carriers:
   a+=R.field_strength(row,f,t,state.level,state.narrow)*.91
  spectrum.append(Vector2(r.position.x+r.size.x*f/R.TUNE_MAX,316.-108.*minf(a,1.0)))
 draw_polyline(spectrum,GREEN,2.4,true)
 var p:=R.sense(state)
 var tune:=28.+536.*float(state.dial)/R.TUNE_MAX
 var locked:=R._can_record(state,p)
 draw_line(Vector2(tune,195),Vector2(tune,322),GOLD if not locked else WHITE,2.5)
 var info:="ЗАХВАТ" if locked else "ШУМ" if p.amp<.22 else "ПОДСТРОЙКА"
 _caption("%02d / %02d    ·    %s    ·    S %d"%[state.dial,R.TUNE_MAX,info,roundi(p.amp*100.)],Vector2(39,342),16,GREEN if locked else GOLD)
 var tape:=Rect2(585,186,347,167)
 draw_rect(tape,Color("17272c"))
 draw_rect(tape,Color("4c6865"),false,1.5)
 if state.tape>=0:
  var actual:Dictionary=state.carriers[state.tape]
  _caption("КАССЕТА     ·     ПОЗЫВНОЙ",Vector2(601,212),14,DIM)
  _caption("ДАННЫЕ     ·     ВВЕДЕНО: "+R.label(state.entry),Vector2(601,278),14,DIM)
  _strip(R.CALLS[actual.code],248.)
  _strip(actual.data,314.)
 elif state.capture<0:
  _caption("КАССЕТА ПУСТА",Vector2(603,219),17,GOLD)
  _caption("Поймай пик, затем «Запись».",Vector2(603,255),16,DIM)
  _caption("Короткий импульс •   Длинный —",Vector2(603,288),15,WHITE)
 if state.capture>=0:
  var progress:float=clampf(float(state.record)/R.LENGTH,0.,1.)
  draw_rect(Rect2(591,320,334,27),Color("142026"))
  draw_rect(Rect2(592,340,330.*progress,4),GOLD)
  _caption("ПРИЁМ ПАКЕТА   %d %% "%roundi(progress*100.),Vector2(604,338),15,GOLD)

func _strip(bits:Array,y:float)->void:
 draw_line(Vector2(600,y),Vector2(913,y),Color("425956"),2.)
 for i in bits.size():
  var x:=606.+float(i)*104.
  draw_line(Vector2(x,y),Vector2(x+R.pulse_width(bits[i])*202.,y),GREEN,10.)
