extends Control
const Hub=preload("res://scripts/jobs/port_hub/lab.gd")
func _ready()->void:
 var p=Hub.new();add_child(p);p.begin(null,self);p.closed.connect(func():get_tree().quit())
