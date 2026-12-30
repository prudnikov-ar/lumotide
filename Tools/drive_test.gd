# godot --headless --path drift --script ../Tools/drive_test.gd
extends SceneTree

const Drive = preload("res://drive.gd")
var failed := false

func check(ok: bool, message: String) -> void:
	if not ok and not failed:
		push_error(message)
		failed = true

func steering() -> void:
	var a := Drive.new(12)
	var b := Drive.new(12)
	# Drawing the distant road first must not consume any traffic randomness.
	b.road(30000.0)
	for i in 30:
		var steer := 1.0 if i < 3 else 0.0
		a.step(1.0 / 30.0, steer)
		for j in 4:
			b.step(1.0 / 120.0, steer)
	check(a.x == b.x and a.s == b.s and a.hazards == b.hazards, "Frame rate changed the drive")
	check(a.x > 20 and a.x < 30 and absf(a.angle) < 0.01, "Tap or heading recovery")
	a.step(0.3, 0)
	check(a.x > 20, "Release incorrectly centered the vehicle")
	a.step(0.3, -1)
	check(a.angle < -0.65 and a.vx < -180 and a.skid > 0.8, "Missing drift")
	a.step(0.1, 1)
	check(a.vx > 50 and a.angle > 0, "Slow countersteer")
	for seed_value in [3, 8, 41, 90]:
		var d := Drive.new(seed_value)
		for i in 10:
			d.step(0.5, 0.0)
		check(d.crashed and d.elapsed > 2.0 and d.elapsed < 5.0, "Opening bend")
		check(d.events[-1].type == "crash" and not d.reason.is_empty(), "Missing crash details")
		var distance := d.s
		d.step(0.3, 1)
		check(distance == d.s, "Crash did not freeze the drive")

# Isolate contact and near misses from procedural placement.
func fixture(kind: String, offset: float) -> Drive:
	var d := Drive.new(20)
	d.hazards.clear()
	d._next_gate = 100
	d._add(kind, 0, false)
	d._next_gate = 5000
	d.hazards[0].x = offset
	d.hazards[0].angle = 0.0
	return d

func collisions() -> void:
	for kind in Drive.SIZES:
		if kind == "oil":
			continue
		var d := fixture(kind, 0)
		d.step(0.5, 0)
		check(d.crashed and d.events.size() == 1, "Failed contact with " + kind)
	var close := fixture("taxi", 39)
	for i in 3:
		close.step(0.5, 0)
	check(not close.crashed and close.events.size() == 1 and close.events[0].type == "near", "Near miss")
	var wet := fixture("oil", 0)
	var dry := fixture("oil", 120)
	for d in [wet, dry]:
		d.step(0.3, 0)
		d.step(0.2, 1)
		d.step(0.3, 0)
	check(wet.vx > dry.vx and wet.oil > 0.0, "Oil did not reduce grip")
	wet.step(0.5, 0)
	check(wet.oil == 0 and not wet.crashed and wet.events.size() == 1 and wet.events[0].type == "oil", "Oil expiry")

func layouts() -> void:
	var kinds := {}
	for seed_value in range(24, 40):
		var d := Drive.new(seed_value)
		var prev := 0.0
		var allowed := [-1, 0, 1]
		var reachable := [0]
		for step_index in 300:
			d.s = 430.0 * step_index
			d.speed = minf(530, 230 + step_index * 5)
			d._populate()
			for h in d.hazards:
				kinds[h.kind] = true
				if h.gate != prev:
					var connected := []
					for lane in allowed:
						for old in reachable:
							if absi(lane - old) <= 1:
								connected.append(lane)
								break
					check(not connected.is_empty(), "Blocked all routes")
					check(h.gate - prev >= 438, "Insufficient gate spacing")
					reachable = connected
					allowed = [-1, 0, 1]
					prev = h.gate
				check(h.lane in allowed, "Duplicate obstacle")
				allowed.erase(h.lane)
				check(not allowed.is_empty(), "No lane left")
			d.hazards.clear()
			for j in 10:
				var z := d.s + j * 43.0
				check(absf(d.road(z + 1) - d.road(z)) < 0.34, "Unsafe road slope")
	check(kinds.size() == Drive.SIZES.size(), "Missing obstacle types")

# Exercise actual game steering at 15 input decisions per second, including
# the fastest bends. The pilot has only left, neutral and right.
func pilot(seed_value: int) -> void:
	var d := Drive.new(seed_value)
	var goal := 0.0
	var lane := 0
	while d.elapsed < 126.0 and not d.crashed:
		if d.s - 76.0 > goal or goal == 0.0:
			var allowed := [-1, 0, 1]
			for h in d.hazards:
				if h.gate > goal:
					goal = h.gate
					break
			for h in d.hazards:
				if h.gate == goal:
					allowed.erase(h.lane)
			var best := INF
			var previous := lane
			for l in allowed:
				var offset := absf(d.road(goal) + Drive.LANE * l - d.x)
				var penalty := offset + 52.0 * absi(l) + 250.0 * maxi(0, absi(previous - l) - 1)
				if penalty < best:
					best = penalty
					lane = l
		var target := d.road(d.s + d.speed * 0.21) + Drive.LANE * lane
		var error := target - (d.x + d.vx * 0.124)
		d.step(1.0 / 15.0, signf(error) if absf(error) > 9.0 else 0.0)
		check(d.hazards.size() <= 14, "Unbounded traffic")
	check(not d.crashed and d.speed > 510.0 and d.s > 53000.0, "Failed pilot run %d" % seed_value)

func _init() -> void:
	steering()
	collisions()
	layouts()
	pilot(777)
	pilot(778)
	if not failed:
		print("Passed steering, collisions, 16 generated layouts and two 126-second drives.")
	quit(1 if failed else 0)
