extends RefCounted
## In-game virtual filesystem: no OS, shell execution, host files or network.
const LIMIT_FILES:=32
const LIMIT_TEXT:=4096
var cwd:="/home/bobr"
var dirs:Dictionary={"/":true,"/home":true,"/home/bobr":true,"/site":true,"/proc":true}
var files:Dictionary={
 "/home/bobr/README.txt":"КОПАТЕЛЬ 2000\nКарьер — тестовый участок.\ncat /site/plan.txt\ncat /proc/dig_status\nСмена не приносит денег в MVP.\n",
 "/site/plan.txt":"Участок 36 × 36 м, воксельный объём 31,2 м по вертикали. Спуск по центральному пандусу.\nЛопата на стойке в бытовке. Не выходить за ограждение.\nЭто игровая модель, не руководство по земляным работам.\n",
 "/site/tools.txt":"Лопата: бюджет 5 единиц работы за движение.\nРыхлый слой 1; глина 2; гравий 3; скальное основание недоступно.\n"}
var history:PackedStringArray=["DiggerOS 2.0  tty1","bobr login: bobr","Вход выполнен. help — команды."]
var last_error:=""
var metrics:Callable

func prompt()->String:return "bobr@digger:"+("~"+cwd.trim_prefix("/home/bobr") if cwd.begins_with("/home/bobr") else cwd)+"$ "
func _path(raw:String)->String:
 if raw.length()>128:return ""
 var src:=raw
 if src=="~" or src.begins_with("~/"):src="/home/bobr"+src.substr(1)
 if not src.begins_with("/"):src=cwd+"/"+src
 var parts:PackedStringArray=[]
 for p:String in src.split("/",false):
  if p in ["","."]:continue
  if p=="..":
   if not parts.is_empty():parts.remove_at(parts.size()-1)
  elif p.contains("\n") or p.contains("\r"):return ""
  else:parts.append(p)
 return "/"+"/".join(parts)
func _parent(p:String)->String:
 var i:=p.rfind("/")
 return "/" if i<=0 else p.substr(0,i)
func _base(p:String)->String:return p.get_file()
func _protected(p:String)->bool:return p=="/proc" or p.begins_with("/proc/") or p=="/site" or p.begins_with("/site/")
func _exists(p:String)->bool:return dirs.has(p) or files.has(p) or p=="/proc/dig_status"

func _args(line:String)->PackedStringArray:
 var out:PackedStringArray=[];var token:="";var quote:="";var escaped:=false;var present:=false
 for i in line.length():
  var c:=line.substr(i,1)
  if escaped:token+=c;escaped=false;present=true;continue
  if c=="\\":escaped=true;continue
  if not quote.is_empty():
   if c==quote:quote=""
   else:token+=c
   present=true;continue
  if c=="'" or c=="\"":quote=c;present=true;continue
  if c==" " or c=="\t":
   if present:out.append(token);token="";present=false
   continue
  if c==">":
   if present:out.append(token);token="";present=false
   out.append(">");continue
  token+=c;present=true
 if not quote.is_empty() or escaped:return PackedStringArray(["__invalid_quote__"])
 if present:out.append(token)
 return out

func _listing(p:String)->String:
 if files.has(p) or p=="/proc/dig_status":return _base(p)
 if not dirs.has(p):return "ls: нет такого файла или каталога"
 var rows:PackedStringArray=[]
 for k:String in dirs:
  if k!=p and _parent(k)==p:rows.append(_base(k)+"/")
 for k:String in files:
  if _parent(k)==p:rows.append(_base(k))
 if p=="/proc":rows.append("dig_status")
 rows.sort();return "  ".join(rows)

func _status()->String:
 if metrics.is_valid():return str(metrics.call())
 return "Карьер не подключён."

func _run(args:PackedStringArray)->String:
 if args.is_empty():return ""
 var cmd:=args[0]
 if cmd=="__invalid_quote__":return "sh: незакрытая кавычка"
 var p:=_path(args[1]) if args.size()>1 else cwd
 match cmd:
  "pwd":return cwd
  "ls":return _listing(p)
  "cd":
   p=_path(args[1]) if args.size()>1 else "/home/bobr"
   if not dirs.has(p):return "cd: нет такого каталога"
   cwd=p;return ""
  "cat":
   if args.size()!=2:return "cat: укажите путь"
   if p=="/proc/dig_status":return _status()
   return str(files.get(p,"cat: нет такого файла"))
  "mkdir":
   if args.size()!=2 or p.is_empty():return "mkdir: укажите имя"
   if _protected(p):return "mkdir: только чтение"
   if _exists(p):return "mkdir: уже существует"
   if not dirs.has(_parent(p)):return "mkdir: родительский каталог не существует"
   if dirs.size()>=24:return "mkdir: лимит каталогов"
   dirs[p]=true;return ""
  "touch":
   if args.size()!=2 or p.is_empty():return "touch: укажите путь"
   if _protected(p) or dirs.has(p):return "touch: недоступный путь"
   if not dirs.has(_parent(p)):return "touch: каталог не существует"
   if not files.has(p) and files.size()>=LIMIT_FILES:return "touch: лимит файлов"
   if not files.has(p):files[p]=""
   return ""
  "echo":
   var redirect:=args.find(">")
   if redirect<0:return " ".join(args.slice(1))
   if redirect!=args.size()-2:return "echo: форма echo ТЕКСТ > ФАЙЛ"
   p=_path(args[-1])
   if p.is_empty() or _protected(p) or dirs.has(p) or not dirs.has(_parent(p)):return "echo: недоступный путь"
   if not files.has(p) and files.size()>=LIMIT_FILES:return "echo: лимит файлов"
   files[p]=" ".join(args.slice(1,redirect)).left(LIMIT_TEXT)+"\n";return ""
  "dig":
   return _status() if args.size()==2 and args[1]=="status" else "dig status"
  "help":
   return "pwd  ls [путь]  cd [путь]  cat путь\nmkdir путь  touch путь\necho текст [> файл]  clear  dig status\nДомашний каталог — виртуальная ФС текущей смены."
  _:return cmd+": команда не найдена"

func execute(raw:String)->String:
 var line:=raw.strip_edges().left(256)
 if line=="clear":
  history.clear();return ""
 history.append(prompt()+line)
 var result:=_run(_args(line))
 if not result.is_empty():
  for s:String in result.split("\n"):history.append(s)
 while history.size()>80:history.remove_at(0)
 return result
func output(max_lines:=20)->String:
 var start:=maxi(0,history.size()-max_lines)
 return "\n".join(history.slice(start))
