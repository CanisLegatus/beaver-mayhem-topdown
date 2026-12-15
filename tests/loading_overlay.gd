extends SceneTree

const Overlay = preload("res://scripts/systems/loading_overlay.gd")

var problems: Array[String] = []
var keys: Array[Key] = []
var clicked := false

class CoveredInput extends Control:
 signal received_key(key: Key)
 func _unhandled_input(event: InputEvent) -> void:
  if event is InputEventKey and event.pressed:
   received_key.emit(event.keycode)

func _initialize() -> void:
 call_deferred("_verify")

func _require(condition: bool, issue: String) -> void:
 if not condition:
  problems.append(issue)

func _verify() -> void:
 var target := CoveredInput.new()
 target.received_key.connect(func(key: Key) -> void: keys.append(key))
 target.size = Vector2(960, 540)
 root.add_child(target)
 var behind := Button.new()
 behind.position = Vector2(32, 32)
 behind.size = Vector2(96, 40)
 behind.pressed.connect(func() -> void: clicked = true)
 target.add_child(behind)
 var overlay := Overlay.new()
 overlay.setup("Готовим кухню", 4)
 target.add_child(overlay)
 await process_frame
 _require(overlay.size == target.size, "covers the full parent")
 _require(overlay.mouse_filter == Control.MOUSE_FILTER_STOP, "blocks covered controls")
 _require(overlay._title.text == "Загрузка", "Russian title")
 _require(overlay._status.text == "Готовим кухню", "setup before tree adds text")
 _require(overlay.get_child(1).material.shader != null, "screen blur configured")
 var back := InputEventKey.new()
 back.keycode = KEY_ESCAPE
 var action := InputEventKey.new()
 action.keycode = KEY_SPACE
 back.pressed = true
 action.pressed = true
 root.push_input(action)
 root.push_input(back)
 _require(keys == [KEY_ESCAPE], "only Escape reaches the covered caller")
 var click := InputEventMouseButton.new()
 click.position = Vector2(45, 50)
 click.button_index = MOUSE_BUTTON_LEFT
 click.pressed = true
 root.push_input(click, true)
 click.pressed = false
 root.push_input(click, true)
 _require(not clicked, "covered pointer cannot activate a button")
 _require(overlay.process_mode == Node.PROCESS_MODE_ALWAYS, "works while paused")
 _require(overlay._look == null, "classic has real multiple walk frames")
 overlay.setup("Движок шахмат", 1)
 _require(overlay._look != null, "custom beaver uses actual player look")
 overlay.set_detail("Расставляем фигуры")
 _require(overlay._status.text == "Расставляем фигуры", "updates in place")
 target.size = Vector2(320, 420)
 await process_frame
 _require(overlay.size == target.size, "covers resized parent")
 _require(overlay._title.get_rect().end.x <= target.size.x, "title fits small screens")
 var before: float = overlay.elapsed
 paused = true
 await create_timer(0.035, true).timeout
 _require(overlay.elapsed != before, "animates during pause")
 overlay.queue_free()
 await process_frame
 _require(target.get_child_count() == 1, "can remove on readiness")
 paused = false
 click.pressed = true
 root.push_input(click, true)
 click.pressed = false
 root.push_input(click, true)
 _require(clicked, "pointer reaches same button after remove")
 if problems.is_empty():
  print("Loading overlay: 14 checks passed")
 else:
  for issue in problems:
   push_error(issue)
 quit(0 if problems.is_empty() else 1)
