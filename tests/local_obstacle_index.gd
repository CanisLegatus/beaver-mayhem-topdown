extends SceneTree

const Game=preload("res://scripts/game.gd")
var comparisons=0
var mismatches=0

func _initialize():call_deferred("run")

func compare(chunk,p:Vector2,padding:float):
 comparisons+=1
 if chunk.blocked(p,padding)==chunk.blocked_exact(p,padding):return
 mismatches+=1
 if mismatches<=5:push_error("Obstacle mismatch %s at %s padding %s" % [chunk.data.cell,p,padding])

func run():
 var g=Game.new()
 root.add_child(g)
 g.start_level(42)
 g.sound.muted=true
 g.strategy.set_process(false)
 g.level.set_process(false)
 var rng=RandomNumberGenerator.new()
 rng.seed=491
 var sampled={}
 var sample_chunks=[]
 for anchor in [g.player.position,Vector2(3600,1240),Vector2(6000,4440)]:
  g.player.position=anchor
  g.level.stream_at(anchor,true)
  for c in g.level.loaded.values():
   if sampled.has(c.data.cell):continue
   sampled[c.data.cell]=true
   var origin=Vector2(c.data.cell)*800
   for i in range(220):
    var p=origin+Vector2(rng.randf_range(-50,850),rng.randf_range(-50,850))
    for padding in [0.0,18.0,22.0,40.0,70.0,-2.0]:compare(c,p,padding)
   var probes=[]
   for b in c.buildings:
    for rect in b.walls:probes.append(Rect2(rect.position+b.position,rect.size))
    for f in b.furniture:probes.append(Rect2(f.rect.position+b.position,f.rect.size))
   for prop in c.props:probes.append(prop.rect)
   for rect in probes:
    for padding in [0.0,18.0,40.0]:
     var r:Rect2=rect.grow(padding)
     for point in [r.position,r.end,Vector2(r.end.x,r.get_center().y),Vector2(r.get_center().x,r.end.y),r.get_center()]:
      compare(c,point,padding)
 sample_chunks.assign(g.level.loaded.values())
 var bench=[]
 for i in range(12000):
  var chunk=sample_chunks[i%sample_chunks.size()]
  var p=Vector2(chunk.data.cell)*800+Vector2(rng.randf_range(-50,850),rng.randf_range(-50,850))
  bench.append([chunk,p])
 var started=Time.get_ticks_usec()
 var exact_hits=0
 for sample in bench:exact_hits+=int(sample[0].blocked_exact(sample[1],18.0))
 var exact_us=Time.get_ticks_usec()-started
 started=Time.get_ticks_usec()
 var indexed_hits=0
 for sample in bench:indexed_hits+=int(sample[0].blocked(sample[1],18.0))
 var indexed_us=Time.get_ticks_usec()-started
 print("OBSTACLE INDEX chunks=",sampled.size()," comparisons=",comparisons," mismatches=",mismatches,
  " queries=",bench.size()," exact_us=",exact_us," indexed_us=",indexed_us," hits=",indexed_hits)
 var success=mismatches==0 and exact_hits==indexed_hits and comparisons>1000
 print("PASS exact obstacle parity" if success else "FAIL obstacle parity")
 g.queue_free()
 await process_frame
 await process_frame
 quit(0 if success else 1)
