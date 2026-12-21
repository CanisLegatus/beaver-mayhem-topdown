extends "res://scripts/jobs/board.gd"
## Disposable shift board. No world lookup, campaign contract, payroll, or save writes.
signal closed
var closing:=false
const SITE:="guard-shift-lab"

func begin(owner:Node,host:Control)->void:
 game=owner
 set_process(false) # Field workplace locator has no job in an isolated booth.
 var variant:=randi_range(0,9999)
 var hand:=Freecell.create(variant)
 hand.night=Night.create(randi_range(1,0x7ffffffe))
 guard_room=SITE
 contract={"site":SITE,"id":"guard","shift":hand,"variant":variant,"number":1,"debit":0}
 screen=Screen.new();screen.board=self;screen.guard_lab_diagnostics=true;host.add_child(screen);screen.shift()
 screen.content.back_button.text="К тестам"

func resolve(id:String)->Dictionary:
 return {"id":SITE,"label":"Тестовая каморка","cell":Vector2i.ZERO} if id==SITE else {}

func distance(_site:Dictionary)->int:return 0
func at_site(site:Dictionary)->bool:return site.get("id","")==SITE

func back()->void:
 if is_instance_valid(screen.manual):screen.close_manual();return
 if screen.page=="guard_reset":screen.shift();return
 if screen.page=="shift" and is_instance_valid(screen.content.durak_panel) and screen.content.durak_panel.visible:
  screen.content.durak_panel.close_game();return
 leave()

func leave()->void:
 if closing:return
 closing=true
 closed.emit.call_deferred()

func settle(_result:String,_bonus:=0)->void:
 # No award, save slot, or campaign counters in a disposable test shift.
 leave()
