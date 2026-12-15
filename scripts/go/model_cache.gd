extends RefCounted
## Models are read from exported resources, then atomically cached as real files
## so the package-owned native KataGo process can open them without a network.
const ROOT:="user://katago-1.18.0-verified"
const MODELS:={
 "main.txt.gz":"48d6754de3c4754f95bf6a5ca40957a49e5e915aaaeede133a17b9ccf8fa5fcb",
 "human.bin.gz":"637746e44f0efe00ad1245a50aa9bbf0716efe364c43965ead97bd6835d84ab5",
}

static func install()->String:
 var destination:=ProjectSettings.globalize_path(ROOT)
 if DirAccess.make_dir_recursive_absolute(destination)!=OK:return ""
 for model:String in MODELS:
  var asset:="res://assets/go-katago".path_join(model)
  var target:=destination.path_join(model)
  if FileAccess.file_exists(target) and FileAccess.get_sha256(target)==MODELS[model]:continue
  var source:=FileAccess.open(asset,FileAccess.READ)
  if source==null:return ""
  var part:="%s.%d.part"%[target,OS.get_process_id()]
  var writer:=FileAccess.open(part,FileAccess.WRITE)
  if writer==null:return ""
  var valid:=true
  while source.get_position()<source.get_length():
   var chunk:=source.get_buffer(mini(1024*1024,source.get_length()-source.get_position()))
   if chunk.is_empty() or not writer.store_buffer(chunk):
    valid=false
    break
  writer.close();source.close()
  if not valid or FileAccess.get_sha256(part)!=MODELS[model] or DirAccess.rename_absolute(part,target)!=OK:
   DirAccess.remove_absolute(part)
   return ""
 return destination
