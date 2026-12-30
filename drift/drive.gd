extends RefCounted

# World coordinates are (x, s). Forward is +s, angles turn clockwise from +s.
const DT := 1.0 / 120.0
const SPAN := 510.0
const LANE := 136.0
const HALF_ROAD := 216.0
const HALF_WHEELBASE := 22.5
const HALF_TRACK := 15.21
const TRAFFIC_RATIO := 0.30
const SIZES := {
	"taxi": Vector2(34, 68), "sedan": Vector2(34, 68), "van": Vector2(38, 76),
	"barrier": Vector2(82, 28), "cone": Vector2(24, 26), "oil": Vector2(62, 42)
}

var x := 0.0
var s := 0.0
var speed := 230.0
var angle := 0.0
var vx := 0.0
var yaw_rate := 0.0
var slip_angle := 0.0
var wheel_angle := 0.0
var wheelspin := 0.0
var elapsed := 0.0
var crashed := false
var reason := ""
var skid := 0.0
var oil := 0.0
var hazards: Array = []
var events: Array = []

var _carry := 0.0
var _turns := RandomNumberGenerator.new()
var _traffic := RandomNumberGenerator.new()
var _slopes: Array[float] = [0.0]
var _centers: Array[float] = [0.0]
var _uid := 0
var _next_gate := 660.0
var _last_open := 0
var _rows := 0

func _init(seed_value: int = 0) -> void:
	if seed_value == 0:
		seed_value = randi()
	_turns.seed = seed_value
	_traffic.seed = seed_value ^ 0x69531479
	var sign_x := -1.0 if _turns.randf() < 0.5 else 1.0
	_knot(0.216 * sign_x)
	_knot(0.235 * sign_x)
	_knot(-0.19 * sign_x)
	_last_open = -int(sign_x)
	_populate()

func _knot(slope: float) -> void:
	_centers.append(_centers[-1] + SPAN * 0.5 * (_slopes[-1] + slope))
	_slopes.append(slope)

func _ensure(index: int) -> void:
	while _slopes.size() <= index + 1:
		var last := signf(_slopes[-1])
		var flip := _turns.randf() < 0.58
		if signf(_slopes[-2]) == last and signf(_slopes[-3]) == last:
			flip = true
		var strength := minf(1.0, _slopes.size() / 18.0)
		var slope := _turns.randf_range(0.115, 0.245 + 0.085 * strength)
		_knot(slope * (-last if flip else last))

# Integrate smoothstep between bounded slopes. Both tangent and curvature
# match at each join, and no segment can be steeper than its endpoints.
func road(z: float) -> float:
	if z <= 0.0:
		return 0.0
	var i := int(z / SPAN)
	_ensure(i)
	var t := z / SPAN - i
	var a := _slopes[i]
	var b := _slopes[i + 1]
	return _centers[i] + SPAN * (a * t + (b - a) * t * t * t * (1.0 - 0.5 * t))

func slope(z: float) -> float:
	if z <= 0.0:
		return 0.0
	var i := int(z / SPAN)
	_ensure(i)
	var t := z / SPAN - i
	return lerpf(_slopes[i], _slopes[i + 1], t * t * (3.0 - 2.0 * t))

func _place(h: Dictionary) -> void:
	# A gate identifies where the hero will catch this row. All its cars
	# arrive there together, regardless of changes to the hero's speed.
	# Stage distant cars behind the preceding row, avoiding overlap with
	# stationary obstacles before they enter the player's view.
	var z: float = h.gate - minf((h.gate - s) * h.ratio, 342.0)
	h.s = z
	h.x = road(z) + h.lane * LANE
	h.angle = atan(slope(z))

func _add(kind: String, lane: int, moving: bool) -> void:
	var size: Vector2 = SIZES[kind]
	_uid += 1
	var h := {"kind": kind, "lane": lane, "gate": _next_gate, "uid": _uid,
		"w": size.x, "h": size.y, "ratio": TRAFFIC_RATIO if moving else 0.0,
		"near": false, "done": false}
	_place(h)
	hazards.append(h)

func _populate() -> void:
	while _next_gate < s + 1550.0:
		if _rows == 0:
			_add("taxi", 0, true)
		else:
			var pressure := smoothstep(0.0, 17000.0, _next_gate)
			# Leave a continuous path: the next guaranteed opening is
			# never more than one lane away from the previous opening.
			var open := _last_open
			if _traffic.randf() < 0.72:
				open = 0 if open != 0 else (1 if _traffic.randf() < 0.5 else -1)
			var lanes := [-1, 0, 1]
			lanes.erase(open)
			if _traffic.randf() < 0.5:
				lanes.reverse()
			var count := 2 if _rows >= 3 and _traffic.randf() < 0.24 + 0.35 * pressure else 1
			var moving := _traffic.randf() < 0.62
			var slick := false
			for i in count:
				var roll := _traffic.randf()
				var kind: String
				if moving:
					kind = "sedan" if roll < 0.46 else ("taxi" if roll < 0.76 else "van")
				elif roll < 0.19 and not slick and _rows > 2:
					kind = "oil"
					slick = true
				else:
					kind = "cone" if roll < 0.48 else "barrier"
				_add(kind, lanes[i], moving)
			_last_open = open
		_rows += 1
		# Even when overtaking a pair, leave enough space for their tails
		# to clear before the next lane change. The rows spread out at speed.
		var gap := maxf(480.0, 1.24 * speed)
		_next_gate += gap + _traffic.randf_range(0.0, 80.0)

func step(dt: float, steer: float) -> void:
	if crashed or dt <= 0.0 or not is_finite(dt):
		return
	_carry += minf(dt, 0.5)
	var input := clampf(steer, -1.0, 1.0) if is_finite(steer) else 0.0
	while _carry + 1.0e-10 >= DT and not crashed:
		_carry -= DT
		_tick(input)

# Arcade bicycle model. Longitudinal speed follows the race clock; lateral
# momentum and yaw are integrated separately. Positive yaw points right.
func _slide(steer: float) -> void:
	var wet := smoothstep(0.0, 0.35, oil)
	var under_power := absf(steer) > 0.001
	var catching := steer * vx < 0.0
	var course := atan2(vx, speed)
	var cs := cos(angle)
	var sn := sin(angle)
	var longitudinal := maxf(50.0, speed * cs + vx * sn)
	var sideways := vx * cs - speed * sn
	var turning := HALF_WHEELBASE * yaw_rate
	var front_path := atan2(sideways + turning, longitudinal)
	var rear_path := atan2(sideways - turning, longitudinal)

	# Power consumes the rear tyres' lateral grip. Restoring it gradually
	# keeps the rear sliding after the player lifts off the steering button.
	var spin_time := 0.058 if under_power else 0.24 + wet * 0.2
	wheelspin = lerpf(wheelspin, absf(steer), 1.0 - exp(-DT / spin_time))
	var rear_grip := (1.0 - 0.94 * wheelspin) * (1.0 - 0.62 * wet)
	# Automatic opposite lock holds the drift. Reversing the input gives
	# the player stronger countersteering than letting go.
	var lock := steer * (0.64 - speed * 0.00012) - angle + 0.025 * yaw_rate
	wheel_angle = clampf(lock, -1.03, 1.03)
	var front := clampf((wheel_angle - front_path) * 6.8, -3.3, 3.3)
	var rear := -clampf(rear_path * 4.6, -2.0, 2.0) * rear_grip
	var grip := 1.0 - 0.48 * wet
	front *= grip
	var yaw_goal := steer * (1.095 + 0.075 * wet) if under_power else course * 0.74
	var yaw_spring := 133.0 if under_power else 90.0 * grip
	var moment := 8.5 * (front - rear) + yaw_spring * (yaw_goal - angle)
	yaw_rate = clampf(yaw_rate + (moment - 15.0 * yaw_rate) * DT, -6.8, 6.8)
	angle = clampf(angle + yaw_rate * DT, -1.23, 1.23)

	var response := 0.88 if under_power else 0.73
	if catching: response = 1.16
	var acceleration := (front + rear) * response + 0.9 * wheelspin * sn
	acceleration -= 0.85 * vx / speed
	if catching:
		acceleration += (1.1 * steer - 5.3 * vx / speed) * grip
	vx += acceleration * speed * DT
	x += vx * DT
	slip_angle = angle - atan2(vx, speed)
	# Smoke, engine flare and tyre tracks respond to actual rear slip.
	var scrub := absf(slip_angle) + 0.28 * absf(rear_path - front_path)
	skid = smoothstep(0.10, 0.51, scrub) * (0.55 + 0.45 * wheelspin)

func _tick(steer: float) -> void:
	elapsed += DT
	speed = 530.0 - 300.0 * exp(-elapsed / 43.0)
	s += speed * DT
	oil = maxf(0.0, oil - DT)
	_slide(steer)
	var forward := Vector2(sin(angle), cos(angle))
	# Rounded nose and rear: don't punish grazing a curb with a mirror.
	for offset in [-27.0, 27.0]:
		var edge := absf(x + forward.x * offset - road(s + forward.y * offset))
		if edge > HALF_ROAD - 12.5:
			_crash("Вылет с дороги")
			return
	while not hazards.is_empty() and hazards[0].s < s - 520.0:
		hazards.pop_front()
	_populate()
	for h in hazards:
		if h.ratio > 0.0:
			_place(h)
		if h.done:
			continue
		var ds: float = h.s - s
		if ds < -90.0:
			h.done = true
			if h.near:
				_event("near", h.x, h.s)
			continue
		if ds > 90.0 or absf(h.x - x) > 102.0:
			continue
		var gap := _clearance(h, forward)
		if gap <= 0:
			if h.kind == "oil":
				h.done = true
				oil = 1.05
				_event("oil", h.x, h.s)
			else:
				var why := "Столкновение"
				if h.kind == "barrier":
					why = "Наезд на ограждение"
				elif h.kind == "cone":
					why = "Наезд на конус"
				_crash(why)
				return
		elif gap < 16.0 and h.kind != "oil":
			h.near = true

# Signed separation on each oriented rectangle's local axes. Slight insets
# account for rounded silhouettes and prevent a hairline clip ending a run.
func _clearance(h: Dictionary, forward: Vector2) -> float:
	var delta := Vector2(h.x - x, h.s - s)
	var along := Vector2(sin(h.angle), cos(h.angle))
	var c := absf(forward.dot(along))
	var q := absf(forward.cross(along))
	var w: float = h.w * 0.5 - 2.0
	var l: float = h.h * 0.5 - 2.0
	const HW := 13.5
	const HL := 30.0
	var side1 := absf(forward.cross(delta)) - (HW + c * w + q * l)
	var end1 := absf(forward.dot(delta)) - (HL + q * w + c * l)
	var side2 := absf(along.cross(delta)) - (w + c * HW + q * HL)
	var end2 := absf(along.dot(delta)) - (l + q * HW + c * HL)
	return maxf(maxf(side1, side2), maxf(end1, end2))

func _event(type: String, px: float, z: float) -> void:
	events.append({"type": type, "x": px, "s": z})

func _crash(message: String) -> void:
	crashed = true
	reason = message
	_event("crash", x, s)
