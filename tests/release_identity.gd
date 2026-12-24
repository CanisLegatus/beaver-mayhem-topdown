extends SceneTree
## Start the actual game entry; compare its visible labels with the release artifact's identity.
const Game=preload("res://scripts/game.gd")

func _initialize()->void:
 run.call_deferred()

func run()->void:
 var path:=OS.get_environment("BEAVER_RELEASE_IDENTITY")
 if path.is_empty() or not FileAccess.file_exists(path):
  push_error("Set BEAVER_RELEASE_IDENTITY to generated RELEASE.json.")
  quit(2)
  return
 var identity:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
 if not identity is Dictionary:
  push_error("Invalid release identity JSON.")
  quit(2)
  return
 var game:=Game.new()
 root.add_child(game)
 await process_frame
 var menu:Control=game.view.panel.get_node_or_null("FrontMenu")
 var chip:Label=menu.get_node_or_null("BuildVersion") if menu!=null else null
 var title:Label=menu.get_node_or_null("ReleaseTitle") if menu!=null else null
 var expected:="v"+str(identity.get("version",""))
 var edition:=str(identity.get("edition",""))
 var ok:=game.mode=="menu" and chip!=null and title!=null and not edition.is_empty()
 if ok:
  ok=chip.is_visible_in_tree() and title.is_visible_in_tree() \
   and chip.text==expected and chip.text==identity.get("tag","") and title.text==edition
 if ok:
  var theme_font:=title.get_theme_font("font")
  ok=theme_font.get_string_size(title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,title.get_theme_font_size("font_size")).x<=title.size.x
  if not ok:push_error("Release title would be truncated.")
 if not ok:push_error("Visible main-menu identity does not match the release artifact.")
 else:print("Release identity OK: "+chip.text+" · "+title.text)
 quit(0 if ok else 1)
