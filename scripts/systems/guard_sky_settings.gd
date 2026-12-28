extends RefCounted
## Applies only to the guard cabin on the next entry; no global sky changes.
const PATH="user://guard-sky.cfg"
const NAMES=["Авто","Лёгкое","Объёмное"]
static func read(path:String=PATH)->int:
 var prefs:=ConfigFile.new()
 if prefs.load(path)!=OK:return 0
 return clampi(int(prefs.get_value("guard","sky",0)),0,2)

static func write(profile:int,path:String=PATH)->Error:
 if profile not in [0,1,2]:return ERR_INVALID_PARAMETER
 var prefs:=ConfigFile.new()
 prefs.load(path)
 prefs.set_value("guard","sky",profile)
 return prefs.save(path)

static func use_lite(mobile:bool,path:String=PATH)->bool:
 var value:=read(path)
 return value==1 or (value==0 and mobile)
