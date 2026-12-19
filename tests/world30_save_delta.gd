extends SceneTree
const Codec=preload("res://scripts/investigation/fixed_world_save.gd")
const Save=preload("res://scripts/investigation/save_store.gd")
func _init():
 var base={"p":{"first":{"hp":10,"path":[1,2],"visits":0},"remove":{"id":"drop"}},"flag":false}
 var changed=base.duplicate(true)
 changed.p.first.hp=8;changed.p.first.erase("visits")
 changed.p.erase("remove");changed.p["new"]={"token":9};changed.flag=true
 var patch=Codec.changes(base,changed)
 assert(not patch.is_empty() and not var_to_str(patch).contains("path"))
 var restored=base.duplicate(true)
 assert(Codec.overlay(restored,patch) and restored==changed)
 assert(Codec.changes(base,base).is_empty())
 assert(not Codec.overlay({},{"patch":{"absent":{}}}))
 var row={"id":"frontier","buildings":{"fort":{"hp":18}}}
 for k in Codec.TERRAIN_KEYS:row[k]=[1,2]
 var terrain={"frontier":row};var compact=Codec.territory_state(terrain)
 assert(compact.frontier.has("buildings") and not compact.frontier.has("cells"))
 var strategy={"territories":compact}
 assert(Codec.hydrate_geo(strategy,terrain) and strategy.territories==terrain)
 var houses={"a":{"rect":Rect2(),"hp":2,"destroyed":true},"b":{"rect":Rect2()}}
 var b=Codec.building_state(houses)
 assert(b=={"a":{"hp":2,"destroyed":true}} and Codec.valid_buildings(b,houses))
 assert(not Codec.valid_buildings({"b":{"rect":Rect2()}},houses))
 assert(Save.WORLD_30X_PATH not in [Save.PATH,Save.WORLD_10X_PATH,Save.DISTRICT_LARGE_TEST_PATH])
 print("WORLD30_SAVE_DELTA_OK");quit()
