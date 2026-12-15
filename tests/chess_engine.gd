extends SceneTree

const Stockfish = preload("res://scripts/chess/stockfish.gd")
var io: Stockfish
var identity := ""
var failure := ""
var position := {}
var answer := ""
var suggestion := ""
var hint_phase := -1
var hint_count := 0
var checks := 0
var broken := 0

func _initialize() -> void:
 _run.call_deferred()

func _run() -> void:
 io = Stockfish.new()
 root.add_child(io)
 io.ready_for_play.connect(func(name: String):identity = name)
 io.failed.connect(func(reason: String):failure = reason)
 io.position_received.connect(func(fen: String, legal: Array[String], check: bool):position = {"fen":fen, "legal":legal, "check":check})
 io.best_move.connect(func(move: String):answer = move)
 io.hint_move.connect(func(move: String):
  suggestion = move
  hint_phase = io.phase
  hint_count += 1
 )
 _check(io.start({"level":0, "time_ms":150, "hint_time_ms":350}), "start actual stockfish executable")
 await _wait_until(func():return not identity.is_empty())
 _check(identity == "Stockfish 19", "official UCI identity")
 if identity.is_empty():
  printerr(failure)
  quit(1)
  return

 await _send_position([])
 _check(position.get("legal", []).size() == 20, "Stockfish perft 1 start count")
 _check("e2e4" in position.get("legal", []) and "e2e5" not in position.get("legal", []), "legal move authority")
 var first_moves: Array[String] = ["e2e4"]
 await _send_position(first_moves)
 var legal: Array = position.get("legal", [])
 _check(String(position.get("fen", "")).contains(" b ") and legal.size() == 20, "FEN and turn after e4")
 _check(io.request_best(first_moves), "query actual search")
 await _wait_until(func():return not answer.is_empty())
 _check(answer in legal, "engine search returns a legal reply")
 if not answer.is_empty():first_moves.append(answer)
 await _send_position(first_moves)
 _check(String(position.get("fen", "")).contains(" w "), "apply engine reply")
 _check(not io.request_best(["e2e4\nquit"]), "reject UCI command injection")

 await _send_position([], "r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1")
 _check("e1g1" in position.get("legal", []) and "e1c1" in position.get("legal", []), "both castlings from engine")
 await _send_position(["e1g1"], "r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1")
 _check(String(position.get("fen", "")).begins_with("r3k2r/8/8/8/8/8/8/R4RK1 "), "king and rook move together")
 await _send_position([], "4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 2")
 _check("e5d6" in position.get("legal", []), "en passant listed by engine")
 await _send_position([], "4k3/P7/8/8/8/8/8/4K3 w - - 0 1")
 _check("a7a8q" in position.get("legal", []) and "a7a8n" in position.get("legal", []), "choice of promotion piece")
 await _send_position([], "7k/6Q1/6K1/8/8/8/8/8 b - - 0 1")
 _check(position.get("legal", [0]).is_empty() and position.get("check", false), "recognize checkmate")
 await _send_position([], "7k/5Q2/6K1/8/8/8/8/8 b - - 0 1")
 _check(position.get("legal", [0]).is_empty() and not position.get("check", true), "recognize stalemate")

 const MATE_IN_ONE := "7k/8/5KQ1/8/8/8/8/8 w - - 0 1"
 var before_hint := answer
 _check(io.request_hint([], MATE_IN_ONE), "submit separate unrestricted hint")
 _check(not io.request_best([], MATE_IN_ONE), "no opponent search during hint")
 await _wait_until(func():return hint_count == 1)
 _check(suggestion == "g6g7", "unrestricted Stockfish 19 finds mate in one")
 _check(answer == before_hint and hint_phase == Stockfish.Phase.IDLE, "hint only emits after acknowledged restoration; no opponent reply")
 await _send_position([suggestion], MATE_IN_ONE)
 _check(position.get("legal", [0]).is_empty() and position.get("check", false), "hint is genuine checkmate")
 _check(io._strength_commands() == ["setoption name UCI_LimitStrength value false", "setoption name Skill Level value 0"], "hint restores requested beginner skill")
 _check(not io.request_hint(["e2e4\nquit"]), "reject newline in hint moves")

 identity = ""
 _check(io.start({"elo":1700, "time_ms":150, "hint_time_ms":350}), "restart engine at specific Elo")
 await _wait_until(func():return not identity.is_empty())
 before_hint = answer
 _check(io.request_hint([], MATE_IN_ONE), "request hint with Elo-limited opponent")
 await _wait_until(func():return hint_count == 2)
 _check(suggestion == "g6g7" and answer == before_hint and hint_phase == Stockfish.Phase.IDLE, "unrestricted hint also returns at Elo mode without a reply")
 _check(io._strength_commands() == ["setoption name UCI_Elo value 1700", "setoption name UCI_LimitStrength value true"], "restore original Elo and enable limit")

 _check(failure.is_empty(), "engine ran without errors: "+failure)
 io.stop()
 _check(io.phase == Stockfish.Phase.CLOSED, "entry-point teardown stops engine")
 io.queue_free()
 print("Chess / Stockfish 19: %d checks, %d failures." % [checks, broken])
 quit(0 if broken == 0 else 1)

func _check(test: bool, label: String) -> void:
 checks += 1
 if not test:
  broken += 1
  printerr("FAIL: ", label)

func _wait_until(condition: Callable) -> void:
 var deadline := Time.get_ticks_msec() + 14000
 while not condition.call() and failure.is_empty() and Time.get_ticks_msec() < deadline:
  await create_timer(0.01).timeout

func _send_position(moves: Array[String], fen := "") -> void:
 position = {}
 _check(io.request_position(moves, fen), "submit position")
 await _wait_until(func():return not position.is_empty())
