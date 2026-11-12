extends Node
var muted=false
var music_muted=false
var bank={}
var music_player: AudioStreamPlayer
func _ready():
 for name in ["shot","hit","windup","explosion","coin","victory","step","axe","blueprint","rocket_ignite","rocket_flight","death","wood"]:
  var p="res://assets/"+name+".wav"
  if ResourceLoader.exists(p): bank[name]=load(p)
 music_player=AudioStreamPlayer.new()
 add_child(music_player)
 if ResourceLoader.exists("res://assets/music.wav"):
  music_player.stream=load("res://assets/music.wav")
  music_player.volume_db=-21
  music_player.finished.connect(func(): music_player.play())
  music_player.play()
func play_sfx(name):
 if muted or not bank.has(name): return
 var p=AudioStreamPlayer.new()
 p.stream=bank[name]; p.volume_db=-14
 p.pitch_scale=randf_range(0.9,1.1)
 add_child(p)
 p.finished.connect(p.queue_free)
 p.play()
func toggle_music():
 music_muted=not music_muted
 music_player.stream_paused=music_muted

func _exit_tree():
 for child in get_children():
  if child is AudioStreamPlayer:
   child.stop()
   child.stream=null
 bank.clear()
