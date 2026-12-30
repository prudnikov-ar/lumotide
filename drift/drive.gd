extends RefCounted

# World coordinates are (x, s). Forward is +s, angles turn clockwise from +s.
const DT := 1.0 / 120.0
const SPAN := 510.0
const LANE := 96.0
const HALF_ROAD := 150.0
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
		var gap := maxf(438.0, 1.02 * speed)
		_next_gate += gap + _traffic.randf_range(0.0, 80.0)

func step(dt: float, steer: float) -> void:
	if crashed or dt <= 0.0 or not is_finite(dt):
		return
	_carry += minf(dt, 0.5)
	var input := clampf(steer, -1.0, 1.0) if is_finite(steer) else 0.0
	while _carry + 1.0e-10 >= DT and not crashed:
		_carry -= DT
		_tick(input)

func _tick(steer: float) -> void:
	elapsed += DT
	speed = 530.0 - 300.0 * exp(-elapsed / 43.0)
	s += speed * DT
	oil = maxf(0.0, oil - DT)
	var slip := smoothstep(0.0, 0.35, oil)
	var limit := 120.0 + 0.44 * speed
	# A turn builds slide; countersteering arrests momentum faster than
	# releasing. Neither response pulls the car towards a lane or road.
	var counter := steer * vx < 0.0
	var tau := 0.108 if steer != 0.0 else 0.132
	if counter:
		tau = 0.062
	tau *= 1.0 + 0.9 * slip
	vx = lerpf(vx, steer * limit, 1.0 - exp(-DT / tau))
	if steer == 0.0 and absf(vx) < 0.1:
		vx = 0.0
	x += vx * DT
	var yaw := (0.53 * steer + 0.25 * vx / limit) * (1.0 + 0.14 * slip)
	angle = lerpf(angle, yaw, 1.0 - exp(-DT / (0.063 + 0.035 * slip)))
	var slide := 0.63 * absf(vx / limit) + 0.37 * absf(angle / 0.78)
	skid = smoothstep(0.055, 0.88, slide + slip * 0.27)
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
