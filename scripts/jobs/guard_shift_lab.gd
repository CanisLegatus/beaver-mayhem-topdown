extends "res://scripts/jobs/board.gd"
## Disposable shift board. No world lookup, campaign contract, payroll, or save writes.
signal closed
var closing:=false
var lab_kind:="guard"
const SITE:="guard-shift-lab"

func begin(owner:Node,host:Control,job:="guard")->void:
 game=owner;lab_kind=job
 set_process(false) # No real-world workplace polling in disposable shifts.
 var variant:=randi_range(0,9999)
 var shift:Dictionary={}
 match job:
  "guard":
   shift=Night.create_shift(variant,randi_range(1,0x7ffffffe));guard_room=SITE
  "clerk":shift=Market.create(variant,false,_store(SITE,variant))
  "loader":shift=Depot.build(variant,0)
  "baker":shift=Craft.create(job,variant)
  _:leave();return
 contract={"site":SITE,"id":job,"shift":shift,"variant":variant,"number":1,"debit":0}
 screen=Screen.new();screen.board=self;screen.disposable_shift=true
 screen.guard_lab_diagnostics=game.lab_front and preload("res://scripts/jobs/guard_lab_gate.gd").enabled()
 host.add_child(screen);screen.shift()
 if job=="guard":screen.content.back_button.text="К тестам"

func resolve(id:String)->Dictionary:
 return {"id":SITE,"label":"Тестовая каморка","cell":Vector2i.ZERO} if id==SITE else {}

func distance(_site:Dictionary)->int:return 0
func at_site(site:Dictionary)->bool:return site.get("id","")==SITE

func back()->void:
 if is_instance_valid(screen.manual):screen.close_manual();return
 if screen.page=="guard_reset":screen.shift();return
 if lab_kind=="guard" and screen.page=="shift" and is_instance_valid(screen.content.durak_panel) and screen.content.durak_panel.visible:
  screen.content.durak_panel.close_game();return
 if lab_kind=="guard" and screen.page=="shift" and board_has_new_shift():
  if screen.content.close_guard_overlay():return
  screen.content._set_notice("Отметьтесь на терминале и выйдите через калитку.",screen.content.GOLD)
  return
 leave()

func board_has_new_shift()->bool:
 return contract.get("shift",{}).get("night",{}).has(GuardPayroll.KEY)

func leave()->void:
 if closing:return
 closing=true
 closed.emit.call_deferred()

func settle(_result:String,_bonus:=0)->void:
 # No award, save slot, or campaign counters in a disposable test shift.
 leave()
