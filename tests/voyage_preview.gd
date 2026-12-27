extends Control
const Lab=preload("res://scripts/jobs/maritime/lab.gd")
var low_quality:=false
func _ready()->void:
 var l:=Lab.new();add_child(l);l.begin(self,self)
 l.closed.connect(get_tree().quit)
