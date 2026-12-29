extends RefCounted
const C=preload("res://scripts/jobs/catalog.gd")
const Binding=preload("res://scripts/books/job_bindings.gd")
const Reader=preload("res://scripts/books/portable_reader.gd")
const Editions=[
 preload("res://scripts/jobs/guides/routes.gd"),
 preload("res://scripts/jobs/guides/services.gd"),
 preload("res://scripts/jobs/guides/signal.gd"),
 preload("res://scripts/jobs/guides/retail.gd"),
 preload("res://scripts/jobs/guides/craft.gd"),
 preload("res://scripts/jobs/guides/yard.gd"),
]
static func volume(id:String,bookmark:int=0,progress:Dictionary={}):
 var info=Binding.ITEMS[id]
 var chapters:Array=[]
 for ed in Editions:
  var manuscript=ed.pages(id)
  if not manuscript.is_empty():
   chapters=manuscript.duplicate()
   break
 if chapters.size()!=(9 if id=="guard" else 6):
  push_error("Missing field guide: "+id)
  return null
 var starter="%s\n%s\n\nРаботодатель: %s.\nСтавка: до $%d за смену.\n\nПроведи от внешнего края листа к корешку. Пока книга открыта, работа ждёт."%[info[4],C.title(id),C.employer(id),C.wage(id)]
 chapters.push_front(starter)
 var manual=Reader.new()
 manual.setup("job_"+id,info[4],chapters,bookmark,progress,{"leather":"#"+info[0],"accent":"#"+info[1],"mark":info[2],"subtitle":info[3]})
 return manual
