extends RefCounted
## The existing dog-quality preference remains on disk under its original
## key; the graphics menu and booth both read the same source.
const PATH="user://guard-fur.cfg"
const NAMES=["Авто","Низкое","Высокое"]
static func read(path:String=PATH)->int:
 var prefs:=ConfigFile.new()
 if prefs.load(path)!=OK:return 0
 return clampi(int(prefs.get_value("guard","fur",0)),0,2)

static func write(profile:int,path:String=PATH)->Error:
 if profile not in [0,1,2]:return ERR_INVALID_PARAMETER
 var prefs:=ConfigFile.new()
 prefs.load(path)
 prefs.set_value("guard","fur",profile)
 return prefs.save(path)
