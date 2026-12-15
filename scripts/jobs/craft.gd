extends RefCounted
## Tools, not recipes. Time-based trades run only while their bench is visible.
const Bakery=preload("res://scripts/jobs/bakery_shift.gd")
const Cleaner=preload("res://scripts/jobs/clean_shift.gd")
const Survey=preload("res://scripts/jobs/survey_shift.gd")
const KEYS=["fish","baker","surveyor","cleaner"]
const DIRS=[Vector2i.LEFT,Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN]
const GOLD=Color("f1c478")
const PAPER=Color("faefd0")
const JADE=Color("81debb")
const RED=Color("dd7259")

static func create(id:String,n:int,tier:int=0)->Dictionary:
 var s={"done":false,"errors":0,"note":"","n":n}
 match id:
  "fish":preload("res://scripts/jobs/fishing_shift.gd").create(s)
  "baker":return Bakery.create(n)
  "surveyor":Survey.create(s)
  "cleaner":Cleaner.create(s,tier)
 return s

static func tick(id:String,s:Dictionary,dt:float)->void:
 if s.done:return
 dt=minf(dt,.1)
 match id:
  "fish":preload("res://scripts/jobs/fishing_shift.gd").tick(s,dt)
  "baker":Bakery.tick(s,dt)

static func turn(id:String,s:Dictionary,i:int)->void:
 if s.done or i<0:return
 match id:
  "fish":preload("res://scripts/jobs/fishing_shift.gd").turn(s,i)
  "baker":Bakery.turn(s,i)
  "surveyor":Survey.turn(s,i)
  "cleaner":Cleaner.turn(s,i)

static func draw(id:String,s:Dictionary,ui)->void:
 match id:
  "fish":
   var fish=preload("res://scripts/jobs/fishing_shift.gd")
   if not s.has("fish_format"):
    var caught:=clampi(int(s.get("fish",0)),0,2)
    fish.create(s);s.fish=caught
    fish._order(s)
   fish.draw(s,ui)
   var foley=ui.get_meta("fish_foley") if ui.has_meta("fish_foley") else null
   if not is_instance_valid(foley) or not is_same(foley.state,s):
    if is_instance_valid(foley):foley.queue_free()
    foley=preload("res://scripts/jobs/fishing_sound.gd").new()
    ui.add_child(foley);foley.setup(ui,s)
    ui.set_meta("fish_foley",foley)
  "baker":Bakery.draw(s,ui)
  "surveyor":Survey.draw(s,ui)
  "cleaner":Cleaner.draw(s,ui)

static func animate(id:String,s:Dictionary,c:Control)->void:
 if id=="fish":preload("res://scripts/jobs/fishing_shift.gd").animate(s,c)
 if id=="baker":Bakery.animate(s,c)
