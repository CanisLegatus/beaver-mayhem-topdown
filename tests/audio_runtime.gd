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
 var first=sound.music_player.stream
 sound.next_track()
 var second=sound.music_player.stream
 sound.next_track()
 var third=sound.music_player.stream
 ok=ok and sound.tracks.size()==3 and first!=second and second!=third and first!=third
 sound.muted=true
 ok=ok and not sound.play_sfx("shot") and sound.music_player.playing
 sound.muted=false
 ok=ok and sound.bank.shot.size()==2 and sound.play_sfx("shot") and sound.play_sfx("step_grass")
 await create_timer(.3).timeout
 var buffer=capture.get_buffer(capture.get_frames_available())
 var peak=0.0
 for frame in buffer:peak=maxf(peak,maxf(absf(frame.x),absf(frame.y)))
 ok=ok and peak>.01
 for i in range(sound.VOICES):sound.play_sfx("engine")
 ok=ok and sound.play_sfx("blind") and sound.get_child_count()==1+sound.VOICES*2
 AudioServer.remove_bus_effect(sfx,0)
 print("PASS " if ok else "FAIL ","three rotating tracks, independent mute, rendered SFX signal and voice reuse, peak=",peak)
 sound.queue_free()
 await process_frame
 await create_timer(.4).timeout
 quit(0 if ok else 1)
