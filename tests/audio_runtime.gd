extends SceneTree
const Audio=preload("res://scripts/audio.gd")

func _initialize():run.call_deferred()

func run():
 var sound=Audio.new()
 root.add_child(sound)
 var sfx=AudioServer.get_bus_index("SFX")
 var capture=AudioEffectCapture.new()
 AudioServer.add_bus_effect(sfx,capture)
 var ok=sfx>=0 and AudioServer.get_bus_index("Music")>=0 and AudioServer.get_bus_index("Ambience")>=0
 ok=ok and not sound.music_player.playing
 sound.update_menu_music(true,.28)
 var menu_track=sound.music_player.stream
 ok=ok and menu_track is AudioStreamOggVorbis and menu_track.loop and sound.music_player.playing
 sound.update_menu_music(false,.23)
 ok=ok and not sound.music_player.playing and sound.menu_gain==0.
 sound.update_menu_music(true,.28)
 ok=ok and sound.music_player.stream==menu_track and sound.music_player.playing
 sound.music_muted=true
 ok=ok and sound.music_player.stream_paused and AudioServer.is_bus_mute(AudioServer.get_bus_index("Music"))
 sound.music_muted=false
 sound.update_menu_music(true,.28)
 ok=ok and sound.music_player.playing and not sound.music_player.stream_paused
 sound.muted=true
 ok=ok and not sound.play_sfx("shot") and sound.music_player.playing
 sound.muted=false
 ok=ok and sound.bank.shot.size()==3 and sound.play_sfx("shot") and sound.play_sfx("step_grass")
 ok=ok and sound.bank.dodge[0] not in sound.bank.axe
 for name in ["step_grass","step_stone","step_wood"]:
  sound.variant_bags.erase(name)
  sound.variants.erase(name)
  ok=ok and sound.bank[name].size()==6
  var seen={}
  var last=-1
  for i in range(96):
   var clip=sound.next_variant(name,6)
   ok=ok and clip!=last and not seen.has(clip)
   last=clip
   seen[clip]=true
   if (i+1)%6==0:seen.clear()
 await create_timer(.3).timeout
 var buffer=capture.get_buffer(capture.get_frames_available())
 var peak=0.0
 for frame in buffer:peak=maxf(peak,maxf(absf(frame.x),absf(frame.y)))
 ok=ok and peak>.01
 for i in range(sound.VOICES):sound.play_sfx("engine")
 ok=ok and sound.play_sfx("blind") and sound.get_child_count()==1+sound.VOICES*2
 AudioServer.remove_bus_effect(sfx,0)
 print("PASS " if ok else "FAIL ","menu-only loop, independent music mute, distinct dodge, six shuffled steps per surface, independent mute, SFX signal and voice reuse, peak=",peak)
 sound.queue_free()
 await process_frame
 await create_timer(.4).timeout
 quit(0 if ok else 1)
