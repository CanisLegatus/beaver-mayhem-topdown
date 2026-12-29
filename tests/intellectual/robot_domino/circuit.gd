extends SceneTree
const G=preload("res://scripts/intellectual/robot_domino/provider.gd")
const D=preload("res://scripts/intellectual/electronics/digital.gd")
func _initialize():
	var board=D.fresh()
	D.add(board,"INPUT",[.15,.5],{"name":"OUT0"},"source")
	D.add(board,"NOT",[.5,.5],{},"gate")
	D.add(board,"OUTPUT",[.85,.5],{"name":"IN0"},"dest")
	D.connect_pin(board,"source.q","gate.a");D.connect_pin(board,"gate.q","dest.a")
	if not D.validate(board):printerr("Invalid actual digital board");quit(1);return
	var robot=G.new_game("programmable_robot","custom",33,{"digital_board":board,"program":"WRITE OUT0 1\nWAIT 8\nREAD R0 IN0\nWRITE OUT0 0\nWAIT 8\nREAD R1 IN0\nHALT"})
	robot=G.apply_action(robot,{"type":"run","id":"run"}).state
	for i in range(10):
		if not robot.running:break
		robot=G.apply_action(robot,{"type":"tick","count":8}).state
	var ok=robot.halted and robot.registers.R0==0 and robot.registers.R1==1 and robot.digital_board.time>10
	print("ROBOT CIRCUIT ",ok," regs ",robot.registers.R0," ",robot.registers.R1);quit(int(not ok))
