extends SceneTree
# Desktop CPU benchmark: time actual paged geometry construction used by world streaming.
const Geo=preload("res://scripts/world/chunk_geometry.gd")
const Coast=preload("res://scripts/world/north_coast.gd")
func _initialize():
 var samples:Array[int]=[]
 var sig:=PackedByteArray()
 for run in 10:
  for x in [26,64,127,128,129,130,131,192,234]:
   var cell:=Vector2i(x,-2);var data:=Coast.page(cell)
   var start:=Time.get_ticks_usec()
   var geo=Geo.prepare(data,42)
   samples.append(Time.get_ticks_usec()-start)
   for y in 20:
    for col in 20:sig.append(1 if geo.nav.is_point_solid(Vector2i(col,y)) else 0)
 samples.sort()
 print("R27_COAST ",samples.size()," pages, 36000 nav cells signature=",sig.hex_encode().sha256_text()," p50/p95/p99/max (us)=",samples[44],"/",samples[85],"/",samples[89],"/",samples[-1])
 if sig.hex_encode().sha256_text()!="f831d99001b0ce6c199af5fb59cb8ad2fa6f8eef6757a8e1284108c9983df9ac":printerr("Navigation contact-grid mismatch");quit(1);return
 quit()
