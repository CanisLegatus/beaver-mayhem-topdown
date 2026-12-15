extends Node
## A nonblocking UCI bridge to the unmodified Stockfish 19 executable.
## Stockfish generates every legal move (perft 1) and every opponent move.
signal ready_for_play(identity: String)
signal position_received(fen: String, legal_moves: Array[String], in_check: bool)
signal best_move(move: String)
signal hint_move(move: String)
signal failed(reason: String)

## Bounds reported by the pinned Stockfish 19 runtime's UCI handshake.
const MIN_ELO := 1320
const MAX_ELO := 3190
const START_TIMEOUT_MS := 12000
const POSITION_TIMEOUT_MS := 8000
const MAX_READ := 32768
const ANDROID_LIBRARY := "chess_stockfish"

enum Phase {CLOSED, HANDSHAKE, CONFIGURE, IDLE, POSITION, SEARCH,
 HINT_CONFIGURE, HINT_SEARCH, HINT_RESTORE}
var phase: Phase = Phase.CLOSED
var identity := ""
var _pid := -1
var _io: FileAccess
var _stderr: FileAccess
var _pending := PackedByteArray()
var _error_text := ""
var _deadline := 0
var _fen := ""
var _checkers := false
var _legal: Array[String] = []
var _settings := {}
var _hint_position := ""
var _hint_result := ""
var _move_re := RegEx.create_from_string("^[a-h][1-8][a-h][1-8][qrbn]?$")
var _fen_re := RegEx.create_from_string("^[1-8prnbqkPRNBQK/]+ [wb] (-|[KQkq]{1,4}) (-|[a-h][36]) [0-9]{1,4} [0-9]{1,4}$")

static func installed_path() -> String:
 if OS.has_feature("android"):
  var runtime := Engine.get_singleton("AndroidRuntime")
  if runtime == null:return ""
  var activity = runtime.getActivity()
  if activity == null:return ""
  # Godot 4.7 cannot read ApplicationInfo instance fields directly.
  # Android's BaseDexClassLoader resolves the extracted package library.
  var loader = activity.getClassLoader()
  if loader == null:return ""
  var resolved = loader.findLibrary(ANDROID_LIBRARY)
  if not resolved is String:return ""
  var path := String(resolved)
  return path if path.is_absolute_path() and FileAccess.file_exists(path) else ""
 if not OS.has_feature("linux") or not OS.has_feature("x86_64"):return ""
 # Installed builds use only their own bundled binary; development builds
 # also accept the pinned development copy or a developer-supplied path.
 var candidates: Array[String] = [OS.get_executable_path().get_base_dir().path_join("stockfish")]
 if OS.has_feature("editor"):
  candidates.push_front(OS.get_environment("STOCKFISH_BIN"))
  candidates.append(ProjectSettings.globalize_path("res://builds/chess/stockfish"))
 for candidate in candidates:
  if candidate.is_absolute_path() and FileAccess.file_exists(candidate):return candidate
 return ""

func start(settings: Dictionary = {}) -> bool:
 stop()
 var path := installed_path()
 if path.is_empty():
  failed.emit("Stockfish 19 не найден в этой сборке.")
  return false
 _settings = settings.duplicate()
 var child := OS.execute_with_pipe(path, [], false)
 if child.is_empty():
  failed.emit("Не удалось запустить Stockfish 19.")
  return false
 _pid = int(child.pid)
 _io = child.stdio as FileAccess
 _stderr = child.stderr as FileAccess
 _deadline = Time.get_ticks_msec() + START_TIMEOUT_MS
 phase = Phase.HANDSHAKE
 set_process(true)
 return _send("uci")

func stop() -> void:
 set_process(false)
 if _pid > 0 and OS.is_process_running(_pid):
  # Terminate promptly even if a long search is still running.
  OS.kill(_pid)
 _pid = -1
 if _io != null:_io.close()
 if _stderr != null:_stderr.close()
 _io = null
 _stderr = null
 _pending.clear()
 _error_text = ""
 _deadline = 0
 identity = ""
 _hint_position = ""
 _hint_result = ""
 phase = Phase.CLOSED

func _exit_tree() -> void:
 stop()

func request_position(moves: Array[String], fen: String = "") -> bool:
 if phase != Phase.IDLE:return false
 var position := _position_command(moves, fen)
 if position.is_empty():return false
 _fen = ""
 _checkers = false
 _legal = []
 phase = Phase.POSITION
 _deadline = Time.get_ticks_msec() + POSITION_TIMEOUT_MS
 return _send(position + "\nd\ngo perft 1")

func request_best(moves: Array[String], fen: String = "") -> bool:
 if phase != Phase.IDLE:return false
 var position := _position_command(moves, fen)
 if position.is_empty():return false
 var milliseconds := clampi(int(_settings.get("time_ms", 650)), 100, 10000)
 phase = Phase.SEARCH
 _deadline = Time.get_ticks_msec() + milliseconds + POSITION_TIMEOUT_MS
 return _send(position + "\ngo movetime %d" % milliseconds)

## Give the player the real, unrestricted engine recommendation. Temporary
## settings and search traces must never influence the handicap-free opponent.
func request_hint(moves: Array[String], fen: String = "") -> bool:
 if phase != Phase.IDLE:return false
 var position := _position_command(moves, fen)
 if position.is_empty():return false
 _hint_position = position
 _hint_result = ""
 phase = Phase.HINT_CONFIGURE
 _deadline = Time.get_ticks_msec() + POSITION_TIMEOUT_MS
 return _send("setoption name UCI_LimitStrength value false\n" +
  "setoption name Skill Level value 20\nsetoption name Clear Hash\nisready")

func _strength_commands() -> Array[String]:
 if _settings.has("elo"):
  return [
   "setoption name UCI_Elo value %d" % clampi(int(_settings.elo), MIN_ELO, MAX_ELO),
   "setoption name UCI_LimitStrength value true",
  ]
 return [
  "setoption name UCI_LimitStrength value false",
  "setoption name Skill Level value %d" % clampi(int(_settings.get("level", 20)), 0, 20),
 ]

func _position_command(moves: Array[String], fen: String) -> String:
 if moves.size() > 600:return ""
 if not fen.is_empty() and _fen_re.search(fen) == null:return ""
 for move in moves:
  if _move_re.search(move) == null:return ""
 var command := "position startpos" if fen.is_empty() else "position fen " + fen
 if not moves.is_empty():command += " moves " + " ".join(moves)
 return command

func _send(command: String) -> bool:
 if _io != null and _io.store_buffer((command + "\n").to_utf8_buffer()):return true
 _report("Stockfish не принимает команды.")
 return false

func _read(stream: FileAccess) -> PackedByteArray:
 if stream == null:return PackedByteArray()
 var available := mini(stream.get_length(), MAX_READ)
 return stream.get_buffer(available) if available > 0 else PackedByteArray()

func _process(_delta: float) -> void:
 if phase == Phase.CLOSED:return
 var warnings := _read(_stderr)
 if not warnings.is_empty():
  _error_text = (_error_text + warnings.get_string_from_ascii()).right(320)
 var incoming := _read(_io)
 if not incoming.is_empty():
  _pending.append_array(incoming)
  var ready_lines: Array[String] = []
  var start_at := 0
  for i in range(_pending.size()):
   if _pending[i] != 10:continue
   ready_lines.append(_pending.slice(start_at, i).get_string_from_ascii().strip_edges())
   start_at = i + 1
  if start_at > 0:_pending = _pending.slice(start_at)
  var source_pid := _pid
  for line in ready_lines:
   _line(line)
   if source_pid != _pid:return # Callback may stop or replace the process.
  if _pending.size() > MAX_READ:
   _report("Слишком длинный ответ Stockfish.")
   return
 if _pid > 0 and not OS.is_process_running(_pid):
  _pid = -1 # The status poll has already reaped the child.
  _report("Stockfish завершился." if _error_text.is_empty() else "Stockfish завершился: " + _error_text.strip_edges())
 elif _deadline > 0 and Time.get_ticks_msec() >= _deadline:
  _report("Stockfish не ответил вовремя.")

func _line(line: String) -> void:
 if phase == Phase.HANDSHAKE:
  if line.begins_with("id name "):identity = line.trim_prefix("id name ")
  elif line == "uciok":
   if identity != "Stockfish 19":
    _report("Нужен официальный Stockfish 19, найден: " + identity)
    return
   phase = Phase.CONFIGURE
   var thread_limit := 2 if OS.has_feature("android") else 4
   var choices := [
    "setoption name Threads value %d" % clampi(int(_settings.get("threads", 1)), 1, thread_limit),
    "setoption name Hash value %d" % clampi(int(_settings.get("hash", 16)), 4, 64),
    "setoption name Ponder value false",
    "setoption name UCI_Chess960 value false",
   ]
   choices.append_array(_strength_commands())
   choices.append("ucinewgame")
   choices.append("isready")
   _send("\n".join(choices))
 elif phase == Phase.CONFIGURE and line == "readyok":
  phase = Phase.IDLE
  _deadline = 0
  ready_for_play.emit(identity)
 elif phase == Phase.POSITION:
  if line.begins_with("Fen:"):_fen = line.trim_prefix("Fen:").strip_edges()
  elif line.begins_with("Checkers:"):_checkers = not line.trim_prefix("Checkers:").strip_edges().is_empty()
  elif line.begins_with("Nodes searched:"):
   var count := line.trim_prefix("Nodes searched:").strip_edges()
   if _fen.is_empty() or not count.is_valid_int() or int(count) != _legal.size():
    _report("Неполная позиция Stockfish.")
    return
   phase = Phase.IDLE
   _deadline = 0
   position_received.emit(_fen, _legal, _checkers)
  else:
   var parts := line.split(": ", true, 1)
   if parts.size() == 2 and parts[1] == "1" and _move_re.search(parts[0]) != null:
    _legal.append(parts[0])
 elif phase == Phase.HINT_CONFIGURE and line == "readyok":
  var cap := 1600 if OS.has_feature("android") else 3000
  var milliseconds := clampi(int(_settings.get("hint_time_ms", 1200)), 300, cap)
  phase = Phase.HINT_SEARCH
  _deadline = Time.get_ticks_msec() + milliseconds + POSITION_TIMEOUT_MS
  _send(_hint_position + "\ngo movetime %d" % milliseconds)
 elif phase == Phase.HINT_RESTORE and line == "readyok":
  var move := _hint_result
  _hint_position = ""
  _hint_result = ""
  phase = Phase.IDLE
  _deadline = 0
  hint_move.emit(move)
 elif phase in [Phase.SEARCH, Phase.HINT_SEARCH] and line.begins_with("bestmove "):
  var move := line.get_slice(" ", 1)
  if move != "(none)" and move != "0000" and _move_re.search(move) == null:
   _report("Некорректный ход Stockfish.")
   return
  var legal_move := "" if move in ["(none)", "0000"] else move
  if phase == Phase.HINT_SEARCH:
   _hint_result = legal_move
   phase = Phase.HINT_RESTORE
   _deadline = Time.get_ticks_msec() + POSITION_TIMEOUT_MS
   var restore := _strength_commands()
   restore.append("setoption name Clear Hash")
   restore.append("isready")
   _send("\n".join(restore))
  else:
   phase = Phase.IDLE
   _deadline = 0
   best_move.emit(legal_move)

func _report(reason: String) -> void:
 stop()
 failed.emit(reason)
