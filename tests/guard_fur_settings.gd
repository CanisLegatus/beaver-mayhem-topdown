extends SceneTree
const Settings=preload("res://scripts/systems/guard_fur_settings.gd")
func _initialize():
 var path="user://guard-fur-menu-test.cfg"
 DirAccess.remove_absolute(path)
 assert(Settings.read(path)==0,"missing prior file defaults Auto")
 var legacy:=ConfigFile.new()
 legacy.set_value("guard","fur",2)
 legacy.set_value("guard","future_key","keep")
 assert(legacy.save(path)==OK)
 assert(Settings.read(path)==2,"old booth setting still readable")
 assert(Settings.write(1,path)==OK)
 assert(Settings.read(path)==1,"new graphics selection persisted")
 assert(Settings.write(9,path)==ERR_INVALID_PARAMETER)
 assert(Settings.read(path)==1,"invalid value cannot overwrite")
 assert(legacy.load(path)==OK and legacy.get_value("guard","future_key")=="keep")
 DirAccess.remove_absolute(path)
 print("Guard fur settings 7/7")
 quit()
