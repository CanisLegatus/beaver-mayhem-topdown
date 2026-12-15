extends Node
## Non-blocking, numbered GTP over a native subprocess. Never synthesizes moves.
signal answered(tag:String,ok:bool,message:String)
signal failed(message:String)
const ModelCache=preload("res://scripts/go/model_cache.gd")
const MAX_PLY_TIMEOUT:=30_000
const RANKS := ["20k","19k","18k","17k","16k","15k","14k","13k","12k","11k","10k","9k","8k","7k","6k","5k","4k","3k","2k","1k","1d","2d","3d","4d","5d","6d","7d","8d","9d","engine"]
var _pid:=-1
var _io:FileAccess
var _stderr:FileAccess
var _buffer:=PackedByteArray()
var _last_error:=""
var _deadline:=0
var _seq:=0
var _tag:=""
var _temp_config:=""

static func assets_dir()->String:
 if OS.has_feature("android"):return ModelCache.install()
 var options:Array[String]=[OS.get_executable_path().get_base_dir().path_join("katago")]
 if OS.has_feature("editor"):
  options.push_front(OS.get_environment("KATAGO_DIR"))
  options.append(ProjectSettings.globalize_path("res://builds/go/katago"))
 for d in options:
  if d.is_absolute_path() and FileAccess.file_exists(d.path_join("main.txt.gz")) and FileAccess.file_exists(d.path_join("human.bin.gz")):
   return d
 return ""

static func binary_path(d:String)->String:
 if OS.has_feature("android"):
  var runtime:=Engine.get_singleton("AndroidRuntime")
  if runtime==null:return ""
  var activity=runtime.getActivity()
  if activity==null:return ""
  var loader=activity.getClassLoader()
  if loader==null:return ""
  var path=loader.findLibrary("go_katago")
  return String(path) if path is String and FileAccess.file_exists(path) else ""
 var path:=d.path_join("katago")
 return path if FileAccess.file_exists(path) else ""

func start(rank:int,seconds:float)->bool:
 stop()
 var directory:=assets_dir()
 var executable:=binary_path(directory) if not directory.is_empty() else ""
 if executable.is_empty():return false
 var human:=rank<RANKS.size()-1
 var params:Dictionary={
  "rules":"chinese", "numSearchThreads":"1",
  "nnMaxBatchSize":"1","nnCacheSizePowerOfTwo":"12","nnMutexPoolSizePowerOfTwo":"10",
  "maxVisits":str(256 if not human else 8),"maxTime":str(seconds),
  "lagBuffer":"0.0","logToStderr":"true","logAllGTPCommunication":"false",
  "logSearchInfo":"false","logSearchInfoForChosenMove":"false",
  "rootNumSymmetriesToSample":"1","ponderingEnabled":"false",
 }
 if human:
  params.merge({"humanSLProfile":"preaz_"+RANKS[rank],"humanSLChosenMoveProp":"1.0",
   "humanSLChosenMoveIgnorePass":"false","humanSLChosenMovePiklLambda":"100000000",
   "humanSLRootExploreProbWeightless":"0.0","humanSLRootExploreProbWeightful":"0.0",
   "humanSLPlaExploreProbWeightless":"0.0","humanSLPlaExploreProbWeightful":"0.0",
   "humanSLOppExploreProbWeightless":"0.0","humanSLOppExploreProbWeightful":"0.0",
   "chosenMoveTemperature":"0.70","chosenMoveTemperatureEarly":"0.85"})
 _temp_config="user://katago-%s-%s.cfg"%[OS.get_process_id(),Time.get_ticks_usec()]
 var file:=FileAccess.open(_temp_config,FileAccess.WRITE)
 if file==null:return false
 for key:String in params:file.store_line("%s = %s"%[key,params[key]])
 file.close()
 var args:=PackedStringArray(["gtp","-model",directory.path_join("main.txt.gz"),"-config",ProjectSettings.globalize_path(_temp_config)])
 if human:args.append_array(["-human-model",directory.path_join("human.bin.gz")])
 var child:=OS.execute_with_pipe(executable,args,false)
 if child.is_empty():stop();return false
 _pid=int(child.pid)
 _io=child.stdio as FileAccess
 _stderr=child.stderr as FileAccess
 set_process(true)
 return request("version","version",MAX_PLY_TIMEOUT)

func stop()->void:
 set_process(false)
 if _pid>0 and OS.is_process_running(_pid):OS.kill(_pid)
 _pid=-1
 if _io!=null:_io.close()
 if _stderr!=null:_stderr.close()
 _io=null
 _stderr=null
 _buffer.clear()
 _last_error=""
 _tag=""
 _deadline=0
 if not _temp_config.is_empty():
  DirAccess.remove_absolute(_temp_config)
  _temp_config=""

func _exit_tree()->void:
 stop()

func busy()->bool:
 return not _tag.is_empty()

func request(tag:String,command:String,timeout:=MAX_PLY_TIMEOUT)->bool:
 if _io==null or busy() or command.contains("\n") or command.contains("\r"):return false
 _seq+=1
 _tag=tag
 _deadline=Time.get_ticks_msec()+timeout
 if _io.store_buffer(("%s %s\n"%[_seq,command]).to_utf8_buffer()):return true
 _failure("Не удалось отправить команду KataGo.")
 return false

func _read(stream:FileAccess)->PackedByteArray:
 if stream==null:return PackedByteArray()
 var size:=mini(stream.get_length(),32768)
 return stream.get_buffer(size) if size>0 else PackedByteArray()

func _process(_dt:float)->void:
 if _pid<=0:return
 var stderr:=_read(_stderr)
 if not stderr.is_empty():_last_error=(_last_error+stderr.get_string_from_utf8()).right(8192)
 _buffer.append_array(_read(_io))
 var message:=_buffer.get_string_from_utf8().replace("\r","")
 var split:=message.find("\n\n")
 if split>=0:
  var frame:=message.left(split).strip_edges()
  _buffer=message.substr(split+2).to_utf8_buffer()
  if not _tag.is_empty():
   var id:=str(_seq)
   var ok:=frame.begins_with("="+id)
   var bad:=frame.begins_with("?"+id)
   if (ok or bad) and (frame.length()==id.length()+1 or frame[id.length()+1] in [" ","\n"]):
    var old_tag:=_tag
    var body:=frame.substr(id.length()+1).strip_edges()
    _tag=""
    _deadline=0
    answered.emit(old_tag,ok,body)
 if _pid<=0:return
 if not OS.is_process_running(_pid):
  _last_error+=_read(_stderr).get_string_from_utf8()
  _pid=-1
  _failure("KataGo завершился: "+_last_error.strip_edges())
 elif _deadline>0 and Time.get_ticks_msec()>=_deadline:
  _failure("KataGo не ответил вовремя.")
 elif _buffer.size()>65536:
  _failure("Слишком длинный ответ KataGo.")

func _failure(reason:String)->void:
 stop()
 failed.emit(reason)
