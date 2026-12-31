# godot --headless --path drift --script ../Tools/drive_test.gd
extends SceneTree

const Drive = preload("res://drive.gd")
var failures := {}

func check(ok: bool, message: String) -> void:
	if not ok and not failures.has(message):
		push_error(message)
		failures[message] = true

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
	check(a.x > 2 and a.x < 0.1 * Drive.LANE, "Tap should only correct part of a lane")
	check(absf(a.angle) < 0.05 and absf(a.vx) < 5, "Tap did not settle")
	var settled := a.x
	a.step(0.3, 0)
	check(absf(a.x - settled) < 1, "Release incorrectly centered the vehicle")
	for seed_value in [3, 8, 41, 90]:
		var d := Drive.new(seed_value)
		for i in 16:
			d.step(0.5, 0.0)
		check(d.crashed and d.elapsed > 2.0 and d.elapsed < 8.0, "Opening bend")
		check(not d.events.is_empty() and d.events[-1].type == "crash" and not d.reason.is_empty(), "Missing crash details")
		var distance := d.s
		d.step(0.3, 1)
		check(distance == d.s, "Crash did not freeze the drive")

# Measure the angle against actual travel and use the same axle position as
# the skid marks. Simply rotating the body into the turn must fail this test.
func drift(side: int) -> void:
	var free := Drive.new(12)
	var caught := Drive.new(12)
	var outward := 0.0
	var min_slip := PI
	var trim := Drive.new(12)
	for tick in 108:
		var old_x := free.x
		var old_s := free.s
		free.step(Drive.DT, side)
		trim.step(Drive.DT, side * 0.3)
		check(absf(free.yaw_rate) <= 1.36, "Turn exceeded the yaw limit")
		if tick == 11:
			check(absf(free.angle) < deg_to_rad(5), "Short press snapped to full lock")
		var rear_x := free.x - Drive.HALF_WHEELBASE * sin(free.angle)
		if tick < 18:
			outward = maxf(outward, -side * rear_x)
		if tick >= 102:
			var heading := atan2(free.x - old_x, free.s - old_s)
			var slip := side * (free.angle - heading)
			min_slip = minf(min_slip, slip)
			check(absf(free.slip_angle * side - slip) < 0.001, "Reported drift angle disagrees with actual travel")
			check(free.wheel_angle * side < 0, "Front wheels failed to countersteer")
			check(free.skid > 0.5, "Sustained drift must leave skid marks")
	caught.step(0.5, side)
	caught.step(0.4, side)
	check(not free.crashed and not caught.crashed, "Progressive entry cannot fit")
	check(outward > 0.25, "Rear axle failed to kick out")
	check(trim.x * side > 3 and absf(trim.x) < absf(free.x) * 0.7, "Partial input must trim the path")
	check(absf(trim.angle) < absf(free.angle) * 0.55, "Partial input steered too hard")
	check(min_slip > deg_to_rad(15) and min_slip < deg_to_rad(24), "Unexpected drift angle")
	check(absf(free.angle) < deg_to_rad(46), "Excessive rotation")
	var mid := Drive.new(12)
	mid.step(0.5, 0.6 * side)
	mid.step(0.4, 0.6 * side)
	check(mid.slip_angle * side > deg_to_rad(13), "Partial turn failed to drift")
	mid.step(0.2, 0.0)
	check(mid.slip_angle * side > deg_to_rad(8), "Slide ended on lift-off")
	var release_x := free.x
	var release_speed := free.vx
	free.step(0.15, 0)
	caught.step(0.15, -side)
	var coast := side * (free.x - release_x)
	print("side=%+d swing=%.2f slip=%.2f° coast=%.2f vx=%.1f -> %.1f / counter %.1f" % [
		side, outward, rad_to_deg(min_slip), coast, release_speed, free.vx, caught.vx])
	check(coast > Drive.LANE * 0.08 and free.vx * side > 0.5 * absf(release_speed), "Rear grip snapped back on release")
	check(caught.angle * side > 0 and caught.vx * side > 0, "Countersteering snapped through centre")
	free.step(0.17, 0)
	caught.step(0.17, -side)
	check((free.vx - caught.vx) * side > 15, "Countersteering failed to catch slide")
	caught.step(0.42, -side)
	check(caught.vx * side < 0 and caught.angle * side < 0, "Cannot transfer drift between directions")

func road_width() -> void:
	check(Drive.HALF_ROAD == 216 and Drive.LANE == 136, "Unexpected road dimensions")
	for side in [-1, 1]:
		var d := Drive.new(12)
		d.x = side * 177.0
		d.step(Drive.DT, 0)
		check(not d.crashed, "Old curb still blocks the widened road")
		d.x = side * (Drive.HALF_ROAD - 5)
		d.step(Drive.DT, 0)
		check(d.crashed, "Missing curb collision")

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
					check(h.gate - prev >= 480, "Insufficient gate spacing")
					reachable = connected
					allowed = [-1, 0, 1]
					prev = h.gate
				check(h.lane in allowed, "Duplicate obstacle")
				check(absf(h.x - d.road(h.s) - h.lane * Drive.LANE) < 0.001, "Misaligned traffic")
				allowed.erase(h.lane)
				check(not allowed.is_empty(), "No lane left")
			d.hazards.clear()
			for j in 10:
				var z := d.s + j * 43.0
				check(absf(d.road(z + 1) - d.road(z)) < 0.34, "Unsafe road slope")
	check(kinds.size() == Drive.SIZES.size(), "Missing obstacle types")

# Exercise actual game steering at 12 input decisions per second, including
# the fastest bends. Predict coast and trim the line like a thumb drag.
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
			# Stay centrally placed if possible. Before taking a split,
			# look for a forced lane in the next visible row.
			if 0 in allowed:
				lane = 0
			elif allowed.size() == 1:
				lane = allowed[0]
			else:
				var next_gate := 0.0
				var next := [-1, 0, 1]
				for h in d.hazards:
					if h.gate <= goal:
						continue
					if not next_gate:
						next_gate = h.gate
					if next_gate == h.gate:
						next.erase(h.lane)
				if next.size() == 1 and next[0] != 0:
					lane = next[0]
				elif lane == 0:
					lane = -1 if d.x < d.road(goal) else 1
		var target := d.road(d.s + d.speed * 0.46) + Drive.LANE * lane
		var coast := d.vx * 0.18 + d.rack * d.speed * 0.05
		var input := clampf((target - d.x - coast) / (d.speed * 0.11), -1.0, 1.0)
		d.step(1.0 / 12.0, input)
		check(d.hazards.size() <= 14, "Unbounded traffic")
	if d.crashed:
		print("Pilot %d at %.1fs / %.0fpx: %s lane %d x %.1f dx %.1f" % [seed_value, d.elapsed, d.s, d.reason, lane, d.x, d.x - d.road(d.s)])
	check(not d.crashed and d.speed > 510.0 and d.s > 53000.0, "Failed pilot run %d" % seed_value)

func _init() -> void:
	steering()
	drift(1)
	drift(-1)
	road_width()
	collisions()
	layouts()
	pilot(777)
	pilot(778)
	var extra := 24 if "--stress" in OS.get_cmdline_user_args() else 0
	for seed_value in range(1, extra + 1):
		pilot(seed_value)
	if failures.is_empty():
		print("Passed steering, drift, countersteer, road width, collisions, 16 generated layouts and %d 126-second drives." % (extra + 2))
	quit(0 if failures.is_empty() else 1)
