extends RefCounted
## Pure, seeded generator. No scene allocations while rejecting easy candidates.

const GRID := 9
const DIRS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]
const MIN_STEPS := 32
const MIN_TURNS := 12
const MIN_FORKS := 8
const MIN_DEAD_ENDS := 5
const LOOPS := 3
const MAX_CANDIDATES := 48
# Verified backup topologies: start x, exit x, then right/down exit bits per cell.
const RESERVE := [
	"08233123310302220132030303202302230322212113022323132302221212212023030232101011100",
	"18331123310223102032022132322301202232112122232310303102323010322221231012001101110",
	"70313123132030102312323122230201211222330112212213122232121202102222230312110110100",
	"32321132312211220222223013022311121122321112302211222132223030322222112222101011010",
	"80233231310222031112221103122222323302231022310211302032323030302222212222011101100",
	"26111132330331302032223221232202231002230221332110212222311030020311231212101011110",
	"45323310332230031022203103222121330222310213022312321220231012212212311032101011100",
	"08312133112233100320231231012230112310303210312030112232303222022310221222111011100",
	"22310311132311033100112320312230223102212110232231111020330323212223022312100110110",
	"67333113232020323202303022122311023022231301112033032322301021022311103022111110100",
	"10123112332322322222202213222322121222022211022301113222311122220231211012001111110",
	"75331310330221031012223113122210321302231012122013221202313011122330312112011101100",
]

static func key(point: Vector2i) -> int:
	return point.x + point.y * GRID

static func edge(a: Vector2i, b: Vector2i) -> int:
	return mini(key(a), key(b)) * GRID * GRID + maxi(key(a), key(b))

static func inside(point: Vector2i) -> bool:
	return point.x >= 0 and point.x < GRID and point.y >= 0 and point.y < GRID

static func neighbors(point: Vector2i, openings: Dictionary) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for direction in DIRS:
		var next := point + direction
		if inside(next) and openings.has(edge(point, next)):
			result.append(next)
	return result

static func measure(start: Vector2i, goal: Vector2i, openings: Dictionary) -> Dictionary:
	var queue: Array[Vector2i] = [start]
	var parent := {start: start}
	var distance := {start: 0}
	var dead_ends := 0
	var head := 0
	while head < queue.size():
		var at := queue[head]
		head += 1
		var adjacent := neighbors(at, openings)
		if adjacent.size() == 1 and at != start and at != goal:
			dead_ends += 1
		for next in adjacent:
			if not parent.has(next):
				parent[next] = at
				distance[next] = int(distance[at]) + 1
				queue.append(next)
	var finish := goal
	if not inside(finish):
		finish = Vector2i(0, 0)
		for x in range(1, GRID):
			var candidate := Vector2i(x, 0)
			if distance.get(candidate, -1) > distance.get(finish, -1):
				finish = candidate
	var path: Array[Vector2i] = []
	var turns := 0
	var forks := 0
	if parent.has(finish):
		var cursor := finish
		path.append(cursor)
		while cursor != start:
			cursor = parent[cursor]
			path.append(cursor)
		path.reverse()
		for i in range(1, path.size() - 1):
			if path[i] - path[i - 1] != path[i + 1] - path[i]:
				turns += 1
			if neighbors(path[i], openings).size() > 2:
				forks += 1
	return {"finish": finish, "path": path, "steps": path.size() - 1, "turns": turns,
		"forks": forks, "dead_ends": dead_ends, "reachable": queue.size()}

static func qualifies(stats: Dictionary) -> bool:
	return stats.reachable == GRID * GRID and stats.steps >= MIN_STEPS \
		and stats.turns >= MIN_TURNS and stats.forks >= MIN_FORKS and stats.dead_ends >= MIN_DEAD_ENDS

static func candidate(rng: RandomNumberGenerator) -> Dictionary:
	var start := Vector2i(rng.randi_range(0, GRID - 1), GRID - 1)
	var visited := {start: true}
	var openings := {}
	var stack: Array[Vector2i] = [start]
	while not stack.is_empty():
		var current: Vector2i = stack.back()
		var choices: Array[Vector2i] = []
		for facing in DIRS:
			var next := current + facing
			if inside(next) and not visited.has(next):
				choices.append(next)
		if choices.is_empty():
			stack.pop_back()
			continue
		var next := choices[rng.randi_range(0, choices.size() - 1)]
		openings[edge(current, next)] = true
		visited[next] = true
		stack.append(next)
	var stats := measure(start, Vector2i(-1, -1), openings)
	if not qualifies(stats):
		return {}
	var finish: Vector2i = stats.finish
	# Add loops, but never let a shortcut remove the difficulty floor.
	var closed: Array[int] = []
	for y in range(GRID):
		for x in range(GRID):
			var cell := Vector2i(x, y)
			for direction in [Vector2i.RIGHT, Vector2i.DOWN]:
				var next: Vector2i = cell + direction
				if inside(next) and not openings.has(edge(cell, next)):
					closed.append(edge(cell, next))
	var loops := 0
	while loops < LOOPS and not closed.is_empty():
		var index := rng.randi_range(0, closed.size() - 1)
		var choice := closed[index]
		closed[index] = closed[-1]
		closed.pop_back()
		openings[choice] = true
		var revised := measure(start, finish, openings)
		if qualifies(revised):
			stats = revised
			loops += 1
		else:
			openings.erase(choice)
	if loops != LOOPS:
		return {}
	stats["start"] = start
	stats["openings"] = openings
	return stats


static func signature(layout: Dictionary) -> String:
	var edges: Array = layout.openings.keys()
	edges.sort()
	return str(edges) + "/" + str(layout.start) + "/" + str(layout.finish)

static func reserve(index: int, mirror: bool) -> Dictionary:
	var code: String = RESERVE[index]
	var start := Vector2i(int(code[0]), GRID - 1)
	var finish := Vector2i(int(code[1]), 0)
	if mirror:
		start.x = GRID - 1 - start.x
		finish.x = GRID - 1 - finish.x
	var openings := {}
	for y in range(GRID):
		for x in range(GRID):
			var at := Vector2i(GRID - 1 - x if mirror else x, y)
			var flags := int(code[2 + y * GRID + x])
			if flags & 1:
				openings[edge(at, at + (Vector2i.LEFT if mirror else Vector2i.RIGHT))] = true
			if flags & 2:
				openings[edge(at, at + Vector2i.DOWN)] = true
	var stats := measure(start, finish, openings)
	stats["start"] = start
	stats["openings"] = openings
	return stats

static func build(seed_value: int, previous: String = "") -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in range(MAX_CANDIDATES):
		var layout := candidate(rng)
		if not layout.is_empty() and (previous.is_empty() or signature(layout) != previous):
			return layout
	# Bound generation time on old phones without ever lowering the difficulty.
	var slot := rng.randi_range(0, RESERVE.size() - 1)
	var mirror := bool(rng.randi() & 1)
	var backup := reserve(slot, mirror)
	if not previous.is_empty() and signature(backup) == previous:
		return reserve((slot + 1) % RESERVE.size(), mirror)
	return backup
