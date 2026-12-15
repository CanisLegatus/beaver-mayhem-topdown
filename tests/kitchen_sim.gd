extends SceneTree
const Sim=preload("res://scripts/kitchen/simulation.gd")
var checks:=0
var failures:=0
func _initialize()->void:_run.call_deferred()

func check(ok:bool,what:String)->void:
 checks+=1
 if not ok:
  failures+=1
  printerr("FAIL kitchen simulation: ",what)

func run_for(s:Sim, seconds:float)->void:
 for i in range(roundi(seconds*8.0)):
  s.tick(.125)

func part_of(s:Sim,id:String,ingredient:String)->Dictionary:
 for p:Dictionary in s.vessels[id].parts:
  if p.ingredient==ingredient:return p
 return {}

func _run()->void:
 var s:=Sim.new()
 check(s.vessels.size()>=12 and Sim.INGREDIENTS.size()==16,"starter catalog has ingredients and vessels")
 check(s.register_vessel("cup2","cup") and not s.register_vessel("cup2","bowl"),"additional vessel instances keep existing IDs")
 check(is_equal_approx(s.gross_grams("bowl"),340.0),"dry mass is visible before taring")
 s.tare("bowl")
 check(is_zero_approx(s.scale_grams("bowl")),"tare zeros dry bowl")
 check(is_equal_approx(s.add("bowl","milk",240.0),240.0) and is_equal_approx(s.scale_grams("bowl"),240.0),"tare displays actual ingredient weight")
 check(is_equal_approx(s.volume("bowl"),240.0/1.03),"grams convert by ingredient density")
 check(s.add("no_such_vessel","egg",20.0)==0.0 and s.add("bowl","unobtainium",20.0)==0.0 and s.add("bowl","milk",NAN)==0.0,"reject invalid operations")
 check(s.fill_water("cup",800.0)==500.0 and s.volume("cup")==500.0,"filling obeys vessel capacity")
 check(s.pour_tilt("cup","pot",16.0,1.0)==0.0,"upright vessel does not leak")
 var before:=s.mass("cup")+s.mass("pot")
 check(s.pour_tilt("cup","pot",65.0,0.3)>1.0 and is_equal_approx(before,s.mass("cup")+s.mass("pot")),"angled transfer preserves mass")
 var before_drain:=s.mass("cup")
 check(is_equal_approx(s.drain("cup",35.0),35.0) and is_equal_approx(s.spilled_grams,35.0) and is_equal_approx(before_drain-s.mass("cup"),35.0),"draining has an accounted mass loss")
 s.vessels.cup.dirty=.84
 check(is_equal_approx(s.wash("cup",1.0),.28) and s.vessels.cup.dirty>.5,"quick washing removes only some dirt")
 s.wash("cup",3.0)
 check(is_zero_approx(float(s.vessels.cup.dirty)),"sufficient washing removes dirt")

 s.add("bowl","egg",100.0)
 s.add("bowl","flour",145.0)
 s.add("bowl","sugar",18.0)
 s.add("bowl","salt",4.0)
 s.add("bowl","oil",10.0)
 var original_viscosity:=s.viscosity("bowl")
 for i in range(7):s.stir("bowl")
 run_for(s,50.0)
 check(s.vessels.bowl.mix>.96 and s.vessels.bowl.rest>=49.0 and s.viscosity("bowl")>original_viscosity,"mixing then resting hydrates batter")
 check(s.add("pan","butter",3.0)==3.0 and part_of(s,"pan","butter").melt<.01,"cold butter starts solid")
 s.flame("pan",.55)
 run_for(s,82.0)
 check(s.vessels.pan.temp>135.0 and part_of(s,"pan","butter").melt>.98,"pan heats and melts butter")
 check(s.transfer("bowl","pan",50.0)==50.0 and s.vessels.pan.pancakes.size()==1,"transferring poured batter forms one pancake, not a crafted reward")
 check(s.transfer("bowl","pan",50.0)==0.0 and not s.flip("pan"),"can't stack batter on pan or flip raw batter")
 var pancake: Dictionary=s.vessels.pan.pancakes[0]
 var diameter:=float(pancake.diameter_cm)
 var thickness:=float(pancake.thickness_mm)
 for i in range(15):s.spread("pan",Vector2(.6,-.3),.15)
 check(float(pancake.diameter_cm)>diameter and float(pancake.thickness_mm)<thickness and not Vector2(pancake.offset).is_zero_approx(),"physical tilt creates a wider and thinner irregular shape")
 var end:=s.elapsed+100.0
 while float(pancake.cook[0])<.77 and s.elapsed<end:s.tick(.125)
 check(float(pancake.cook[0])>=.77 and is_zero_approx(float(pancake.cook[1])),"face down cooks, exposed face remains raw")
 check(s.flip("pan") and int(pancake.side)==1 and not s.spread("pan",Vector2.RIGHT),"spatula flips, sets batter shape")
 end=s.elapsed+130.0
 while float(pancake.cook[1])<.77 and s.elapsed<end:s.tick(.125)
 check(float(pancake.cook[1])>=.77,"second face cooks individually")
 check(is_equal_approx(s.transfer("pan","plate",100.0),50.0) and s.vessels.pan.pancakes.is_empty() and s.vessels.plate.pancakes[0]==pancake,"plating transfers exact cooked physical object")
 check("raw_batter" not in s.quality("plate").errors and "lumps" not in s.quality("plate").errors,"results inspect actual cooked food")
 s.transfer("bowl","pan",72.0)
 check(s.vessels.pan.pancakes[0]!=pancake and s.vessels.pan.pancakes[0].ml!=pancake.ml,"a second independent pancake is a different portion and shape")
 s.flame("pan",1.0);run_for(s,160.0)
 check(float(s.vessels.pan.pancakes[0].burn[0])>.34 and s.vessels.pan.dirty>.0 and s.vessels.pan.smoke>.0,"overcooking burns exposed material, emits smoke, and dirties pan")
 s.transfer("pan","plate",100.0)
 check("burn" in s.quality("plate").errors and "raw_batter" in s.quality("plate").errors,"both causes persist for a burnt pancake whose other face was never cooked")

 var soup:=Sim.new()
 check(soup.fill_water("pot",1250.0)==1250.0,"cold stock pot holds measured water")
 soup.add("pot","chicken",280.0)
 soup.add("board","potato",240.0)
 soup.add("board","carrot",90.0)
 check(soup.prepare("board","potato","wash") and soup.prepare("board","potato","peel") and soup.prepare("board","potato","chop"),"wash, peel and cut are individual food operations")
 check(soup.vessels.board.parts.size()==3 and part_of(soup,"board","potato").washed and part_of(soup,"board","potato").peeled and part_of(soup,"board","potato").grams<240.0,"cut splits physical food into separate smaller batches; peeling removes weight")
 var raw_piece:Dictionary=part_of(soup,"board","potato")
 var piece_size:Vector3=raw_piece.shape_cm
 check(piece_size.x!=piece_size.y and piece_size.x>0.0,"cut pieces have individual real geometry")
 var board_size:int=soup.vessels.board.parts.size()
 check(not soup.transfer_piece("board","spoon",0) and soup.vessels.board.parts.size()==board_size,"an intact piece cannot fit into an undersized vessel")
 check(soup.transfer_piece("board","pot",0) and part_of(soup,"pot","potato")==raw_piece,"one intact piece moves without remixing mass, geometry or cooking state")
 soup.transfer("board","pot",700.0)
 check(soup.vessels.pot.parts.filter(func(entry:Dictionary):return entry.ingredient=="potato").size()==2,"prepared chunks stay separate after addition to soup")
 soup.add("pan","onion",70.0)
 soup.add("pan","oil",8.0)
 soup.flame("pan",.45)
 run_for(soup,150.0)
 check(float(part_of(soup,"pan","onion").cook)>.40,"vegetables can be sauteed separately")
 soup.flame("pan",0.0)
 soup.transfer("pan","pot",600.0)
 check(float(part_of(soup,"pot","onion").cook)>.40,"cooking state survives transfer to soup")
 soup.add("pot","vermicelli",55.0)
 soup.add("pot","salt",12.0)
 soup.add("pot","pepper",2.0)
 soup.add("pot","bay",.7)
 soup.add("pot","greens",10.0)
 check("raw_chicken" in soup.quality("pot").errors,"raw chicken is identified, regardless of recipe selection")
 soup.flame("pot",1.0)
 soup.cover("pot",true)
 run_for(soup,1000.0)
 check(float(soup.vessels.pot.steam)>.20 and soup.evaporated_grams>0.0 and float(soup.vessels.pot.boiling)>.30,"pot boils, produces steam and evaporates")
 check(float(part_of(soup,"pot","potato").cook)>.64 and float(part_of(soup,"pot","chicken").cook)>.64 and float(part_of(soup,"pot","vermicelli").cook)>.64,"different soup batches actually cook")
 check(float(soup.vessels.pot.foam)>.01 and soup.skim("pot",1.0)>.01 and soup.vessels.pot.foam<.001,"real foam forms and is removable")
 check(soup.transfer("pot","ladle",95.0)>90.0 and soup.transfer("ladle","soup_bowl",95.0)>90.0,"ladle and bowl transfer soups fluid and solids")
 var serving:=soup.quality("soup_bowl")
 check(serving.dish=="soup" and "raw_chicken" not in serving.errors and "raw_potato" not in serving.errors,"served soup preserves identity and cooked status")
 check(float(part_of(soup,"soup_bowl","water").stock)>.23,"broth flavor extracted and transferred into the serving")
 soup.add("soup_bowl","salt",15.0)
 check("salt" in soup.quality("soup_bowl").errors,"excess salt has an actual negative result")
 var hot_temp:=float(part_of(soup,"soup_bowl","water").temp)
 run_for(soup,240.0)
 check(float(part_of(soup,"soup_bowl","water").temp)<hot_temp,"served dish cools naturally")
 var jumped:=Sim.new()
 var small:=Sim.new()
 for other in [jumped,small]:
  other.add("pot","water",300.0)
  other.flame("pot",.6)
 for i in range(48):jumped.tick(.25)
 run_for(small,12.0)
 check(is_equal_approx(jumped.vessels.pot.temp,small.vessels.pot.temp),"fixed simulation steps are deterministic across frame rates")
 # Equal doses and packet counts at different input frame rates.
 var frame_results:Array[float]=[]
 for fps:int in [30,60,120]:
  var sample=Sim.new()
  sample.fill_water("pot",1500.)
  sample.add("pot","chicken",400.)
  sample.add("pot","potato",300.)
  for stroke in 4:sample.prepare("pot","potato","chop")
  var token:int=sample.new_dose()
  var remaining:=70.0
  var delivered:=0.0
  for frame in fps*5:
   if remaining<.0005:break
   var accepted:float=sample.add("pot","vermicelli",minf(120.*.31/float(fps),remaining),-999.0,token)
   remaining-=accepted
   delivered+=accepted
  check(absf(delivered-70.)<.001 and sample.vessels.pot.parts.size()<40,"slow pour retains accurate 70g at %d FPS"%fps)
  frame_results.append(delivered)
 var broth_only=Sim.new()
 broth_only.fill_water("soup_bowl",180.)
 broth_only.vessels.soup_bowl.parts[0].stock=.82
 var weak_plate:Dictionary=broth_only.quality("soup_bowl")
 check("broth_only" in weak_plate.errors and weak_plate.score<=44,"liquid-only plating never claims a good chicken noodle soup")
 var counterexample=Sim.new()
 counterexample.add("bowl","water",180.,58.)
 var grade:Dictionary=counterexample.quality("bowl")
 check("water_only" in grade.errors and grade.score<=14,"warm water is not plated food")
 counterexample.add("bowl","pepper",.2,58.)
 grade=counterexample.quality("bowl")
 check("water_only" in grade.errors and grade.score<=14,"a pinch of pepper is not a food base")
 counterexample.add("plate","chicken",60.,58.)
 grade=counterexample.quality("plate")
 check("raw_chicken" in grade.errors and grade.score<=12 and grade.text.begins_with("Курица сырая"),"warm raw chicken outside soup is not safe food")
 counterexample.add("cup","flour",90.,58.)
 grade=counterexample.quality("cup")
 check("raw_flour" in grade.errors and grade.score<=32,"warm raw flour without water is not food")
 counterexample.add("large_bowl","flour",90.,58.)
 counterexample.add("large_bowl","milk",130.,58.)
 counterexample.add("large_bowl","egg",50.,58.)
 grade=counterexample.quality("large_bowl")
 check("raw_batter" in grade.errors and "raw_egg" in grade.errors and grade.score<=22,"warm batter is raw before cooking even with good proportions")
 counterexample.add("small_bowl","carrot",105.,21.)
 counterexample.add("small_bowl","greens",10.,21.)
 check(counterexample.quality("small_bowl").score>=90,"fresh salad is a valid experiment without cooking or a recipe key")
 counterexample.add("pot","water",180.0,58.)
 counterexample.add("pot","potato",60.,58.)
 counterexample.add("pot","carrot",23.,58.)
 counterexample.add("pot","salt",1.,58.)
 for part:Dictionary in counterexample.vessels.pot.parts:
  if part.ingredient in ["potato","carrot"]:part.cook=.81
 check(counterexample.quality("pot").score>=90,"cooked vegetable soup is valid without chicken or prescribed noodles")
 var snapshot:Dictionary=bytes_to_var(var_to_bytes(soup.save_snapshot()))
 var roundtrip=Sim.new()
 roundtrip.restore_save(snapshot)
 check(is_equal_approx(roundtrip.mass("soup_bowl"),soup.mass("soup_bowl")),"kitchen state SaveStore Variant round-trip")
 roundtrip.restore_save({})
 check(is_equal_approx(roundtrip.mass("soup_bowl"),soup.mass("soup_bowl")),"missing legacy kitchen key is harmless")
 print("Kitchen simulation: %d checks, %d failures." % [checks,failures])
 quit(1 if failures>0 else 0)
