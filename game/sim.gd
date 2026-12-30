extends RefCounted

const LEVELS = [
	{ # A clear three-pearl shot into the left rail.
		"shots": 5, "start": [200, 588],
		"pearls": [[154,493], [108,398], [62,303], [198,167], [321,265]],
		"bumpers": [[141,250], [274,424]], "urchins": []
	},
	{ # Two lanes, a bank into the right pocket.
		"shots": 6, "start": [90, 597],
		"pearls": [[93,480], [96,364], [99,248], [261,181], [322,278], [306,510]],
		"bumpers": [[168,166], [254,369,29], [184,495]], "urchins": []
	},
	{ # An urchin splits the approach.
		"shots": 6, "start": [200,595],
		"pearls": [[134,512], [68,429], [249,513], [298,431], [69,204], [200,155], [331,204]],
		"bumpers": [[112,320,28], [288,320,28]], "urchins": [[200,390]]
	},
	{ # The figure eight.
		"shots": 6, "start": [315, 573],
		"pearls": [[232,498], [149,423], [66,348], [80,158], [200,211], [320,264], [315,373], [100,566]],
		"bumpers": [[158,290], [244,350], [193,569]],
		"urchins": [[284,161], [71,465]]
	},
	{ # The whirlpool.
		"shots": 6, "start": [200, 375],
		"pearls": [[200,147], [292,202], [338,298], [274,389], [321,506], [230,592], [137,561], [62,478], [68,243]],
		"bumpers": [[106,157], [218,268], [196,482], [81,593]],
		"urchins": [[94,359], [325,603], [333,154]]
	},
	{ # Thread the three columns.
		"shots": 6, "start": [63, 597],
		"pearls": [[63,458], [63,318], [63,178], [153,236], [200,329], [247,422], [200,553], [332,197], [332,338], [332,482]],
		"bumpers": [[153,137], [246,237], [151,427], [307,579]],
		"urchins": [[127,344], [272,332], [127,533]]
	},
	{ # Break the diamond.
		"shots": 6, "start": [200,616],
		"pearls": [[136,555], [72,494], [78,308], [139,227], [200,146], [261,227], [322,308], [328,494], [264,555], [200,379], [200,462]],
		"bumpers": [[74,164], [326,164], [119,399], [281,399], [200,541]],
		"urchins": [[152,307], [248,307], [73,598], [327,598]]
	},
	{ # Two interlocking crescents.
		"shots": 6, "start": [200,610],
		"pearls": [[146,540], [92,470], [301,549], [334,452], [61,326], [116,270], [171,214], [226,158], [330,222], [263,282], [196,342], [215,450], [71,161]],
		"bumpers": [[81,581], [158,416], [286,367], [232,545], [148,132]],
		"urchins": [[77,397], [325,139], [282,477], [64,237], [208,281]]
	}
]

const UPGRADES = {
	"magnet": {"name": "Магнит", "desc": "Радиус сбора жемчуга вырастет на треть."},
	"pulse": {"name": "Пульсар", "desc": "Отскок от актинии собирает жемчуг вокруг неё."},
	"spark": {"name": "Искра", "desc": "Каждая жемчужина притягивает ещё одну рядом."},
	"jet": {"name": "Турбина", "desc": "Каждая жемчужина ускоряет тебя на 15%."},
	"lens": {"name": "Сонар", "desc": "Линия прицела станет на 72% длиннее."},
	"air": {"name": "Жабры", "desc": "+1 бросок в начале каждой глубины."},
	"shell": {"name": "Панцирь", "desc": "Обезвреживает одного ежа за глубину."},
	"tide": {"name": "Прилив", "desc": "Комбо ×3 возвращает один бросок."},
	"echo": {"name": "Эхо", "desc": "Отскок от стены собирает жемчуг поблизости."},
	"crown": {"name": "Корона", "desc": "+50% очков за каждую жемчужину."}
}
const CAPS = {
	"magnet": 3, "pulse": 2, "spark": 2, "jet": 2, "lens": 2,
	"air": 2, "shell": 2, "tide": 1, "echo": 2, "crown": 3
}

const DT := 1.0 / 180.0
const R := 16.0
const DECEL := 595.0
const MAX_SPEED := 995.0
const MIN_SPEED := 275.0

class Flight:
	var pos: Vector2
	var velocity: Vector2
	var orbs: Array
	var age := 0.0
	var left: int
	var air: int
	var armor: int
	var chain := 0
	var live := false
	var stung := false

var depth := 1
var score := 0
var shots := 0
var startShots := 0
var combo := 0
var shields := 0
var total := 0
var remaining := 0
var phase := "aim"
var player: Dictionary
var objects: Array = []
var choices: Array = []
var upgrades: Array = []
var events: Array = []

var _rank := {}
var _carry := 0.0
var _settling := 0.0
var _flight: Flight
var _reach := 28.0

func _init() -> void:
	_load_room()

# The offer describes the next rank, including upgrades with diminishing gains.
func upgrade_desc(id: String) -> String:
	if _rank[id] > 0:
		match id:
			"magnet": return "Радиус сбора жемчуга вырастет ещё на %d%%." % roundi(900.0 / _reach)
			"pulse": return "Радиус волны от актинии вырастет на 39%."
			"spark": return "Искра притянет жемчужину на 50% дальше."
			"jet": return "Каждая жемчужина ускорит тебя уже на 30%."
			"lens": return "Линия прицела станет длиннее ещё на 42%."
			"shell": return "Обезвреживает уже двух ежей за глубину."
			"echo": return "Радиус волны от стены вырастет на 39%."
			"crown": return "Бонус за жемчуг вырастет до +%d%%." % (50 * (_rank[id] + 1))
	return UPGRADES[id].desc

func _load_room() -> void:
	var room: Dictionary = LEVELS[depth - 1]
	for id in UPGRADES:
		_rank[id] = upgrades.count(id)
	_reach = R + 12.0 + _rank.magnet * 9.0
	player = {"x": float(room.start[0]), "y": float(room.start[1]), "r": R, "vx": 0.0, "vy": 0.0}
	objects.clear()
	_add("pearl", room.pearls, 9.0)
	_add("bumper", room.bumpers, 25.0)
	_add("urchin", room.urchins, 19.0)
	shields = _rank.shell
	shots = room.shots + _rank.air
	startShots = shots
	total = room.pearls.size()
	remaining = total
	phase = "aim"
	choices.clear()
	combo = 0
	_carry = 0
	_settling = 0

func _add(kind: String, coords: Array, radius: float) -> void:
	for pair in coords:
		var pos := Vector2(pair[0], pair[1])
		objects.append({"kind": kind, "pos": pos, "x": pos.x, "y": pos.y,
			"r": float(pair[2]) if pair.size() > 2 else radius})

func choose(id: String) -> void:
	if phase != "choice" or id not in choices:
		return
	upgrades.append(id)
	depth += 1
	_load_room()
	_event("start", Vector2(player.x, player.y), depth)

func _deal() -> void:
	var pool: Array = []
	for id in UPGRADES:
		if _rank[id] < CAPS[id] and (id != "shell" or depth > 1):
			pool.append(id)
	pool.shuffle()
	choices = pool.slice(0, 3)
	phase = "choice"

func _event(type: String, pos: Vector2, value = 0) -> void:
	events.append({"type": type, "x": pos.x, "y": pos.y, "value": value})

func _launch(dx: float, dy: float, live: bool) -> Flight:
	var drag := Vector2(dx, dy)
	var length := drag.length()
	if length < 6.0 or not is_finite(length) or phase != "aim":
		return null
	var f := Flight.new()
	f.pos = Vector2(player.x, player.y)
	f.velocity = drag.normalized() * lerpf(MIN_SPEED, MAX_SPEED, minf(length * 0.01, 1.0))
	f.orbs = objects if live else objects.duplicate()
	f.armor = shields
	f.air = shots - 1
	f.left = remaining
	f.live = live
	return f

func shoot(dx: float, dy: float) -> void:
	var f := _launch(dx, dy, true)
	if not f:
		return
	_flight = f
	_sync(f)
	_carry = 0.0
	phase = "flight"
	_event("shoot", f.pos, minf(1, Vector2(dx, dy).length() / 100.0))

func preview(dx: float, dy: float) -> Array[Vector2]:
	var path: Array[Vector2] = []
	var f := _launch(dx, dy, false)
	if not f:
		return path
	path.append(f.pos)
	var limit: float = 345.0 + _rank.lens * 250.0
	var travelled := 0.0
	var mark := 11.0
	while travelled < limit and f.left > 0:
		var old := f.pos
		var moving := _tick(f)
		var length := f.pos.distance_to(old)
		if travelled + length >= mark and mark <= limit:
			path.append(old.lerp(f.pos, (mark - travelled) / length))
			mark += 11.0
		travelled += length
		if not moving:
			if path.back().distance_to(f.pos) >= 5:
				path.append(f.pos)
			break
	return path

func _sync(f: Flight) -> void:
	player.x = f.pos.x
	player.y = f.pos.y
	player.vx = f.velocity.x
	player.vy = f.velocity.y
	combo = f.chain
	shields = f.armor
	remaining = f.left
	shots = f.air

func step(elapsed: float) -> void:
	if phase != "flight" or elapsed <= 0 or not is_finite(elapsed):
		return
	_carry += minf(elapsed, 0.25)
	while _carry >= DT:
		_carry -= DT
		if _settling > 0:
			_settling -= DT
			if _settling <= 0:
				if remaining == 0:
					if depth == LEVELS.size():
						phase = "won"
					else:
						_deal()
				else:
					phase = "lost"
					_event("lost", _flight.pos)
				break
		elif not _tick(_flight) or _flight.left == 0:
			_flight.velocity = Vector2.ZERO
			_sync(_flight)
			if remaining == 0:
				score += 100 * shots
				_event("clear", _flight.pos, 100 * shots)
				_settling = 0.55
			elif shots == 0:
				_settling = 0.42
			else:
				phase = "aim"
				break
	_sync(_flight)

# Remove exactly once, including sparks relayed by a pulse.
func _collect(f: Flight, index: int, relay := true) -> void:
	var pearl: Vector2 = f.orbs.pop_at(index).pos
	f.left -= 1
	f.chain += 1
	if f.live:
		var points: int = f.chain * (100 + 50 * _rank.crown)
		score += points
		_event("pearl", pearl, points)
	if _rank.tide and f.chain == 3:
		f.air += 1
		if f.live:
			_event("air", pearl, 1)
	if _rank.jet and f.age < 2.5:
		f.velocity = (f.velocity * (1.0 + 0.15 * _rank.jet)).limit_length(1250.0)
	if _rank.spark and relay:
		var radius: float = 108.0 + (_rank.spark - 1) * 54.0
		var nearest := -1
		var best := radius
		for i in f.orbs.size():
			var other: Dictionary = f.orbs[i]
			if other.kind != "pearl":
				continue
			var d := pearl.distance_to(other.pos)
			if d < best:
				nearest = i
				best = d
		if nearest >= 0:
			if f.live:
				_event("pulse", pearl, radius)
			_collect(f, nearest, false)

func _gather(f: Flight, center: Vector2, radius: float, wave := true) -> void:
	if f.live and wave:
		_event("pulse", center, radius)
	# Remaining pearls occupy the prefix of the array throughout a flight.
	var i := 0
	while i < f.left:
		if center.distance_squared_to(f.orbs[i].pos) <= radius * radius:
			_collect(f, i)
			i = 0 # A spark may also have removed an earlier index.
		else:
			i += 1

# Fixed substeps for identical prediction and play, even during boost chains.
func _tick(f: Flight) -> bool:
	f.age += DT
	# Taper repeated boosts to prevent trapping between resonant bumpers.
	var loss := (DECEL if f.age < 2.5 else 2.0 * DECEL) * DT
	f.velocity = f.velocity.move_toward(Vector2.ZERO, loss)
	if f.velocity == Vector2.ZERO:
		return false
	f.pos += f.velocity * DT
	var wall := false
	if f.pos.x < 13 + R or f.pos.x > 387 - R:
		f.pos.x = clampf(f.pos.x, 13 + R, 387 - R)
		f.velocity.x *= -1.0
		wall = true
	if f.pos.y < 85 + R or f.pos.y > 675 - R:
		f.pos.y = clampf(f.pos.y, 85 + R, 675 - R)
		f.velocity.y *= -1.0
		wall = true
	if wall:
		f.velocity *= 0.96
		if f.live:
			_event("wall", f.pos)
		if _rank.echo:
			_gather(f, f.pos, 60.0 + _rank.echo * 38.0)

	_gather(f, f.pos, _reach, false)
	if not f.left:
		return false
	for i in range(f.left, f.orbs.size()):
		var orb: Dictionary = f.orbs[i]
		var offset: Vector2 = f.pos - orb.pos
		var contact: float = R + orb.r
		if offset.length_squared() >= contact * contact:
			continue
		if orb.kind == "urchin" and f.armor > 0:
			f.armor -= 1
			f.orbs.remove_at(i)
			if f.live:
				_event("shield", orb.pos)
			break
		var normal := offset.normalized()
		f.pos = orb.pos + contact * normal
		if f.velocity.dot(normal) >= 0.0:
			break
		f.velocity = f.velocity.bounce(normal)
		if orb.kind == "bumper":
			if f.live:
				_event("bumper", orb.pos)
			if f.age < 2.5:
				var v := f.velocity.length()
				f.velocity *= clampf(v + 105.0, 625.0, 1250.0) / v
			if _rank.pulse:
				_gather(f, orb.pos, 75.0 + _rank.pulse * 48.0)
		else:
			var cost := 0 if f.stung else mini(1, f.air)
			f.stung = true
			f.air -= cost
			f.velocity *= 0.52
			if f.live:
				_event("urchin", orb.pos, cost)
		break
	return true
