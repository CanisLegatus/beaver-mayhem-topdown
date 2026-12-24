extends "res://tests/kitchen_direct.gd"
# Exercise the real home entry; touch layout is forced by the parent fixture.
func test(args):
 if not desktop:
  check(room.panel_rect.get_theme_stylebox("panel") is StyleBoxEmpty,"no opaque bottom block")
  check(not room.hint.visible,"no persistent tutorial in HUD")
  await point_at("bowl")
  await waitf(20)
  check(room.object_card.visible and room.readout.text.contains("°C"),"looking at bowl shows temperature card")
  check(room.object_card.size.y<=75. and room.object_card.size.x<=360.,"compact card")
  await capture("focused")
  room.tap_focus=Vector2.INF
  stage.pitch=1.25
  await waitf(25)
  check(not room.object_card.visible,"looking at blank room hides card")
  await capture("no-target")
  room._say("Поставлено.")
  check(room.hint.visible,"short result appears")
  await waitf(210)
  check(not room.hint.visible,"toast disappears automatically")
 await super.test(args)
