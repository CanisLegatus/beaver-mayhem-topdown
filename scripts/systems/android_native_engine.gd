extends RefCounted
## Resolve package-owned executables via Android. Never run from user storage.

static func resolve(library: String) -> String:
 if not OS.has_feature("android"):return ""
 var runtime := Engine.get_singleton("AndroidRuntime")
 if runtime == null:return ""
 var context = runtime.getApplicationContext()
 if context == null:return ""
 var loader = context.getClassLoader()
 if loader == null:return ""
 var resolved = loader.findLibrary(library)
 if not resolved is String:return ""
 var path := String(resolved)
 if not path.is_absolute_path() or path.contains("!/"):return ""
 # Godot FileAccess filters /data/app out of its Android storage scopes.
 # java.io.File asks Android about the actual installed executable.
 var java := Engine.get_singleton("JavaClassWrapper")
 if java == null:return ""
 var file_class = java.wrap("java.io.File")
 if file_class == null:return ""
 var executable = file_class.File(path)
 if executable == null or not executable.isFile() or not executable.canExecute():return ""
 return path
