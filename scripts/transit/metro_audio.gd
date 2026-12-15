extends Node3D
## Positional mix for the real, credited field recordings in assets/audio/metro.
## Positions are in this node's local space. The caller owns the listener and phases.
const TRACKS := {
 "platform": "platform_loop.ogg", "crowd": "crowd_loop.ogg",
 "escalator": "escalator_loop.ogg", "rolling": "rolling_loop.ogg",
 "traction": "traction_loop.ogg", "curve": "curve_loop.ogg",
 "approach": "approach.ogg", "brake": "brake.ogg", "departure": "departure.ogg",
 "door_open": "door_open.ogg", "door_close": "door_close.ogg",
}
const ROOT := "res://assets/audio/metro/"
var _loaded: Dictionary = {}

func _stream(cue: String, loop: bool) -> AudioStreamOggVorbis:
 var cache_key := "%s/%s" % [cue, loop]
 if not _loaded.has(cache_key):
  var leaf := str(TRACKS.get(cue, ""))
  var clip: AudioStreamOggVorbis
  if not leaf.is_empty() and ResourceLoader.exists(ROOT + leaf, "AudioStreamOggVorbis"):
   var source := load(ROOT + leaf) as AudioStreamOggVorbis
   if source != null:
    clip = source.duplicate() as AudioStreamOggVorbis
    clip.loop = loop
    clip.loop_offset = 0.0
  _loaded[cache_key] = clip
 return _loaded[cache_key] as AudioStreamOggVorbis

func has_recording(cue: String) -> bool:
 return _stream(cue, false) != null

func _at(cue: String, location: Vector3, db: float, radius: float, loop: bool, anchor: Node3D = null) -> AudioStreamPlayer3D:
 var player := AudioStreamPlayer3D.new()
 player.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
 player.stream = _stream(cue, loop)
 player.unit_size = 3.0
 player.max_distance = maxf(4.0, radius)
 player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
 player.attenuation_filter_cutoff_hz = 4200.0
 player.attenuation_filter_db = -12.0
 player.volume_db = db
 player.max_db = 0.0
 player.set_meta(&"metro_base_db", db)
 (self if anchor==null else anchor).add_child(player)
 player.position = location
 if player.stream != null:
  if not loop:
   player.finished.connect(player.queue_free)
  player.play()
 elif not loop:
  player.queue_free()
 return player

func loop_at(cue: String, location: Vector3, db: float = -14.0, radius: float = 16.0, anchor: Node3D = null) -> AudioStreamPlayer3D:
 return _at(cue, location, db, radius, true, anchor)

func play_at(cue: String, location: Vector3, db: float = -8.0, radius: float = 24.0, anchor: Node3D = null) -> AudioStreamPlayer3D:
 return _at(cue, location, db, radius, false, anchor)

func motion(player: AudioStreamPlayer3D, normalized_speed: float) -> void:
 if not is_instance_valid(player): return
 var speed := clampf(normalized_speed, 0.0, 1.0)
 player.pitch_scale = lerpf(0.76, 1.08, speed)
 player.volume_db = float(player.get_meta(&"metro_base_db", -14.0)) + linear_to_db(maxf(0.001, smoothstep(0.0, 0.8, speed)))

func zone(player: AudioStreamPlayer3D, listener: Vector3, gain: float, enabled: bool) -> void:
 if not is_instance_valid(player):return
 var on:=enabled and gain>.002 and player.global_position.distance_squared_to(listener)<player.max_distance*player.max_distance
 if player.stream_paused==on:player.stream_paused=not on
 player.volume_db=float(player.get_meta(&"metro_base_db",-14.))+linear_to_db(maxf(.0001,gain))
