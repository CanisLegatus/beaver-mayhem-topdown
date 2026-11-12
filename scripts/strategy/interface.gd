extends RefCounted
var view
var game
var page=2
var selected=""
var faction="beaver"
func setup(v):view=v;game=v.game
func row(container,text,action=null):
 if action==null:
  var l=Label.new();l.text=text;l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;l.custom_minimum_size=Vector2(430,0);l.add_theme_font_size_override("font_size",18);container.add_child(l);return l
 var b=Button.new();b.text=text;b.custom_minimum_size=Vector2(440,48);b.add_theme_font_size_override("font_size",17);b.pressed.connect(action);container.add_child(b);return b
func open(tab="overview",message=""):
 game.controls.reset();game.mode="strategy";view.clear_panel()
 var s=game.strategy.state
 view.label(view.panel,"FACTION WARS",Vector2(30,25),30,Color("efca88"))
 for i in range(4):
  var t=["overview","territory","diplomacy","news"][i]
  view.button(view.panel,["FACTIONS","LAND","PACT","NEWS"][i],Vector2(30+i*122,83),Vector2(114,45),func():open(t))
 var scroll=ScrollContainer.new();scroll.position=Vector2(30,145);scroll.size=Vector2(480,685);view.panel.add_child(scroll)
 var list=VBoxContainer.new();list.custom_minimum_size=Vector2(450,0);list.add_theme_constant_override("separation",12);scroll.add_child(list)
 if message!="":row(list,message)
 if tab=="overview":
  row(list,"World hour %.2f · treasury is independent of carried cash $%d"%[s.time/3600,game.money])
  for f in s.FACTIONS:
   var b=s.factions[f];var count=0
   for id in s.intel:
    if s.intel[id].owner==f:count+=1
   row(list,"%s · reputation %d · trust %d\n%d known territories · %s"%[f.to_upper(),s.reputation[f],s.trust[f],count,b.intent])
   if f==faction:row(list,"Treasury $%d · wood %d · industry %d · tech %d\nIncome %.1f / upkeep %.1f"%[b.cash,b.wood,b.industry,b.tech,b.income,b.expenses])
   row(list,"Represent "+f,func():faction=f;open())
  row(list,"Available operations / contracts")
  var missions=0
  for o in s.operations.values():
   if o.status in ["Preparing","Traveling","Assaulting"]:
    row(list,"%s: %s → lot %s (%s)"%[o.id,o.faction,s.place(o.target),o.status]);missions+=1
  if missions==0:row(list,"No active assaults. Explore, invest or negotiate.")
  for offer in s.contracts.offers(s):
   row(list,"Accept "+offer.kind+" at "+s.place(offer.territory)+" / $"+str(offer.reward),func():s.contracts.accept(offer);open("overview","Contract accepted."))
  for id in s.contracts.accepted:
   row(list,"Claim contract "+id,func():
    var amount=s.contracts.claim(s,id);game.money+=amount;open("overview","Paid $%d. Completion requires your contribution and the original world conditions."%amount))
  row(list,"Contribute $40 to "+faction,func():
   if game.money<40:open("overview","Need $40.");return
   game.money-=40;s.factions[faction].cash+=40
   var id="investment-"+faction+"-"+str(int(s.time/300))
   s.reward(faction,id,8);open("overview","Contribution recorded; trust rewards limited to once per five world minutes."))
  row(list,"Long-term projects: "+str(s.achievements.keys()))
  row(list,"Great Beaver Dam ($500 + 500 faction wood)",func():
   var b=s.factions.beaver;var forts=0
   for t in s.territories.values():
    if t.owner=="beaver" and s.level(t,"fort")>0:forts+=1
   if game.money<500 or b.wood<500 or forts<3:open("overview","Need $500, 500 wood and three beaver forts.");return
   if not s.achievements.has("great-dam"):
    game.money-=500;b.wood-=500;s.achievements["great-dam"]=true;s.event("The Great Beaver Dam was completed.")
   open())
 elif tab=="territory":
  row(list,"Select a lot. Reports show last known control.\nGreen: beaver · amber: redneck · blue: SpaceX\nGray: unreported. No player location.")
  var pages=HBoxContainer.new();list.add_child(pages)
  for i in range(4):
   var p=i;var b=Button.new();b.text=["NW","NE","SW","SE"][i];b.custom_minimum_size=Vector2(105,44);b.pressed.connect(func():page=p;open("territory"));pages.add_child(b)
  var grid=GridContainer.new();grid.columns=8;list.add_child(grid)
  var offset=Vector2i(page%2,page/2)*8
  for y in range(8):
   for x in range(8):
    var id=s.key(offset+Vector2i(x,y));var report=s.intel.get(id,{})
    var b=Button.new();b.text="%d\n%d"%[offset.x+x+1,offset.y+y+1];b.custom_minimum_size=Vector2(51,48)
    var color=s.COLORS.get(report.get("owner","neutral"))
    b.add_theme_stylebox_override("normal",game.style(color.darkened(.6),4));b.add_theme_color_override("font_color",Color("fff0ca"))
    b.pressed.connect(func():selected=id;open("territory"));grid.add_child(b)
  if selected!="":
   var t=s.territories[selected];var known=s.intel.get(selected,{})
   row(list,game.level.model.investigation.district(t.cell)+" · lot %d/%d"%[t.cell.x+1,t.cell.y+1])
   row(list,"No report. Visit or obtain allied intelligence." if known.is_empty() else "%s · %s · garrison %d\nReport age %.0f seconds · buildings %s"%[known.owner,known.status,known.garrison,s.time-known.time,str(known.buildings.keys())])
   if not known.is_empty():
    row(list,"Begin physical capture for "+faction,func():
     var nearby=game.player.position.distance_to(t.control)<220
     if nearby and game.strategy.begin_capture(selected,faction):game.resume()
     else:open("territory","Approach the control flag of an enemy lot. Eliminate its finite garrison, then hold for 75 seconds."))
    for troops in [3,6,10]:
     row(list,"Fund %d-soldier assault ($%d)"%[troops,troops*20],func():
      if game.money<troops*20 or s.reputation[faction]<15:open("territory","Need funding and friendly command access (reputation 15).");return
      var oid=s.order(faction,selected,troops,true)
      if oid=="":open("territory","Command needs an adjacent supplied territory, soldiers, materials and an available operation slot.");return
      game.money-=troops*20;open("territory","Operation commissioned: "+oid))
   if t.owner==faction and not s.hostile("player",faction):
    for kind in s.BUILDINGS:
     row(list,"Build "+kind+" ($50 investment)",func():
      if game.money<50:open("territory","Need $50.");return
      if s.build(selected,kind,faction):
       game.money-=50;s.reward(faction,"build-"+selected+"-"+kind+"-"+str(s.level(t,kind)),5);open("territory","Construction started; faction materials reserved.")
      else:open("territory","Insufficient faction materials, construction in progress or level limit."))
    row(list,"Repair fort ($40 faction funds)",func():
     if s.repair(selected,faction):
      for id in s.contracts.accepted:
       if s.contracts.accepted[id].territory==selected:s.contracts.contribute(id)
     open("territory"))
    row(list,"Escort nearby Trump to this fort",func():
     if game.strategy.escort(selected):game.resume()
     else:open("territory","Stand near Trump and choose a friendly completed fort."))
 elif tab=="diplomacy":
  for f in s.FACTIONS:
   row(list,f.to_upper()+" · reputation "+str(s.reputation[f])+" · trust "+str(s.trust[f]))
   row(list,"Current treaty: "+str(s.treaties.get(s.pair("player",f),{})))
   for kind in ["Non-Aggression","Trade","Military Access","Alliance","Joint Operation"]:
    row(list,"Sign "+kind+" with "+f,func():
     var ok=s.agreement(f,kind)
     open("diplomacy","Agreement signed." if ok else "Improve reputation and trust through investment or successful operations."))
 else:
  for i in range(s.news.size()-1,-1,-1):
   var n=s.news[i];row(list,"[%02d:%02d] %s"%[int(n.time)/60,int(n.time)%60,n.text])
 view.button(view.panel,"BACK TO WORLD",Vector2(30,860),Vector2(480,54),game.resume)
