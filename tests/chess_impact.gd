extends SceneTree
const Stage=preload("res://scripts/chess/stage.gd")
var checks:=0
var failures:=0
func _initialize()->void:_test.call_deferred()
func verify(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL chess impact: ",label)
func _test()->void:
 var stage=Stage.new()
 root.add_child(stage);stage.effects_muted=true;stage.setup()
 stage.set_board("4k3/8/8/3p4/4P3/8/8/4K3 w - - 0 1")
 var victim:Node3D=stage.refs.d5
 stage.set_board("4k3/8/8/3P4/8/8/8/4K3 b - - 0 1","e4d5")
 verify(victim.visible and stage._launched.is_empty(),"victim remains in place until strike")
 await create_timer(.30).timeout
 verify(stage._launched.size()==1 and victim.get_parent() is RigidBody3D,"one physical body launches at contact")
 if victim.get_parent() is RigidBody3D:
  var body:RigidBody3D=victim.get_parent()
  verify(body.linear_velocity.length()>0.0 and body.angular_velocity.length()>0.0,"capture flies and tumbles")
 verify(not stage._sounds.strike.playing,"muted effects stay quiet")
 await create_timer(.20).timeout
 verify(stage.refs.d5.position.is_equal_approx(stage._point("d5")),"attacker ends on exact target")
 stage.set_board("4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1")
 var en_passant:Node3D=stage.refs.d5
 stage.set_board("4k3/8/3P4/8/8/8/8/4K3 b - - 0 1","e5d6")
 await create_timer(.29).timeout
 verify(stage._launched.size()==1 and en_passant.get_parent() is RigidBody3D,"en passant contacts the adjacent pawn once")
 stage.set_board("1r2k3/P7/8/8/8/8/8/4K3 w - - 0 1")
 var attacker:Node3D=stage.refs.a7
 stage.set_board("1Q2k3/8/8/8/8/8/8/4K3 b - - 0 1","a7b8q")
 verify(attacker.visible and not stage.refs.b8.visible,"promotion does not replace the attacking pawn before impact")
 await create_timer(.41).timeout
 verify(stage.refs.b8.visible and stage.refs.b8.get_meta("piece")=="Q" and stage._launched.size()==1,"promotion appears after one impact")
 stage.set_board("4k3/8/8/3p4/4P3/8/8/4K3 w - - 0 1")
 stage.set_board("4k3/8/8/3P4/8/8/8/4K3 b - - 0 1","e4d5")
 stage.set_board("8/4k3/8/3P4/8/8/8/4K3 w - - 1 2","e8e7")
 verify(stage._launched.size()==1,"new move cannot cancel or duplicate the preceding capture")
 stage.set_board("4k3/8/8/3q4/4P3/8/8/4K3 w - - 0 1")
 stage.set_board("4k3/8/8/3P4/8/8/8/4K3 b - - 0 1","e4d5")
 await create_timer(.30).timeout
 verify(stage.capture_tier("p")==0 and stage.capture_tier("B")==1 and stage.capture_tier("r")==2 and stage.last_capture_tier==3,"captured piece value drives four tiers")
 verify(stage._impact_sparks.amount==32 and stage._impact_rings[1].visible and stage._jolt>.035,"queen has visible secondary shockwave, abundant sparks and stronger camera shake")
 verify(stage._launched[0].linear_velocity.length()>4.5,"queen launches harder than a pawn")
 await create_timer(.70).timeout
 verify(is_zero_approx(stage.camera.h_offset) and is_zero_approx(stage.camera.v_offset) and not stage._impact_rings[0].visible,"camera and flashes decay completely")
 stage.set_side("black")
 verify(stage.refs.is_empty() and stage._launched.is_empty(),"reset clears actors and temporary bodies")
 stage.queue_free();await process_frame
 print("Chess capture effects: %d checks, %d failures."%[checks,failures])
 quit(1 if failures>0 else 0)
