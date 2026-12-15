extends RefCounted
## Models are read from exported resources, then atomically cached as real files
## so the package-owned native KataGo process can open them without a network.
const ROOT:="user://katago-1.18.0-verified"
const ASSETS:="res://assets/go-katago"
const MODELS:={
 "main.txt.gz":"48d6754de3c4754f95bf6a5ca40957a49e5e915aaaeede133a17b9ccf8fa5fcb",
 "human.bin.gz":"637746e44f0efe00ad1245a50aa9bbf0716efe364c43965ead97bd6835d84ab5",
}

class Installer extends RefCounted:
 const CHUNK:=1024*1024
 var result:=""
 var _done:=false
 var _destination:=""
 var _model_index:=0
 var _target:=""
 var _part:=""
 var _digest:=""
 var _reader:FileAccess
 var _writer:FileAccess
 var _hash:HashingContext

 func _init(destination:=ROOT,assets:=ASSETS,models:=MODELS)->void:
  _destination=ProjectSettings.globalize_path(destination)
  _assets=assets
  _models=models
  _done=DirAccess.make_dir_recursive_absolute(_destination)!=OK

 var _assets:String
 var _models:Dictionary

 ## At most one bounded read/hash/write per call. The interactive room calls
 ## once per frame, allowing the loading overlay to animate even on first run.
 func advance()->bool:
  if _done:return true
  if _reader==null:
   if _model_index>=_models.size():
    result=_destination
    _done=true
    return true
   var model:String=_models.keys()[_model_index]
   _target=_destination.path_join(model)
   _digest=_models[model]
   if not _open_reader(_target) and not _begin_copy():
    cancel()
    return true
  var left:=_reader.get_length()-_reader.get_position()
  if left>0:
   var amount:=mini(CHUNK,left)
   var chunk:=_reader.get_buffer(amount)
   if chunk.size()!=amount or _hash.update(chunk)!=OK or (_writer!=null and not _writer.store_buffer(chunk)):
    cancel()
    return true
   return false
  _reader.close();_reader=null
  var valid:=_hash.finish().hex_encode()==_digest
  _hash=null
  if _writer!=null:
   _writer.close();_writer=null
   if not valid or DirAccess.rename_absolute(_part,_target)!=OK:
    cancel()
    return true
   _part=""
   _model_index+=1
  elif valid:_model_index+=1
  elif not _begin_copy():cancel()
  return _done

 func _open_reader(path:String)->bool:
  _reader=FileAccess.open(path,FileAccess.READ)
  if _reader==null:return false
  _hash=HashingContext.new()
  if _hash.start(HashingContext.HASH_SHA256)==OK:return true
  _reader.close();_reader=null;_hash=null
  return false

 func _begin_copy()->bool:
  if not _open_reader(_assets.path_join(_target.get_file())):return false
  # Each installer owns its temporary file. Only a verified digest is
  # published under the shared name, and readers never see a partial model.
  _part="%s.%d.%d.part"%[_target,OS.get_process_id(),get_instance_id()]
  _writer=FileAccess.open(_part,FileAccess.WRITE)
  return _writer!=null

 func cancel()->void:
  if _reader!=null:_reader.close();_reader=null
  if _writer!=null:_writer.close();_writer=null
  if not _part.is_empty():DirAccess.remove_absolute(_part);_part=""
  _hash=null
  _done=true

## Legacy synchronous entry point for headless/direct engine callers. In-game
## startup steps an Installer across frames and passes the verified directory.
static func install()->String:
 var installer:=Installer.new()
 while not installer.advance():pass
 return installer.result
