# Run from repository root with Godot 4.7.2:
# godot --headless --path game --script ../Tools/sim_test.gd
extends SceneTree

const Sim = preload("res://sim.gd")
# Seed 12 fixes the mutation offers. These are launch vectors in game units.
const ROUTE = [
	[[-44, -90], [-58, 81]],
	[[3, -100], [35, -21], [5, 100]],
	[[32, -95], [-83, 56], [56, -83], [62, -79], [17, -99]],
	[[-35, -94], [52, 86]],
	[[5, -33]],
	[[29, -40], [94, -35]],
	[[9, -100], [-10, -47], [-18, -98]],
	[[51, -86]],
]
const PICKS = ["pulse", "shell", "pulse", "tide", "magnet", "shell", "spark"]
var failed := false

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true

func play(sim: Sim, drag: Array, fps: int) -> void:
	var before := [sim.player.duplicate(), sim.objects.duplicate(true), sim.events.duplicate(),
		sim.shots, sim.score, sim.shields, sim.phase, sim.combo, sim.remaining]
	var path := sim.preview(drag[0], drag[1])
	check(not path.is_empty(), "Missing prediction %s" % [drag])
	check(before == [sim.player, sim.objects, sim.events, sim.shots, sim.score,
		sim.shields, sim.phase, sim.combo, sim.remaining], "Prediction changed game state")
	sim.shoot(drag[0], drag[1])
	for i in 6 * fps:
		if sim.phase != "flight":
			break
		sim.step(1.0 / fps)
		check(sim.player.x >= 29 and sim.player.x <= 371 and sim.player.y >= 101 and sim.player.y <= 659, "Out of bounds")
	check(sim.phase != "flight", "Flight did not end")
	check(sim.shots >= 0, "Negative oxygen")

func complete(fps: int) -> int:
	seed(12)
	var sim := Sim.new()
	for room in ROUTE.size():
		if failed:
			return -1
		check(sim.depth == room + 1 and sim.phase == "aim", "Wrong room")
		for drag in ROUTE[room]:
			play(sim, drag, fps)
		check(sim.remaining == 0, "Uncollected pearls in room %d" % sim.depth)
		if room < PICKS.size():
			check(sim.phase == "choice" and sim.choices.size() == 3, "Missing choices")
			for id in sim.choices:
				check(sim.upgrade_desc(id).length() <= 55, "Long mutation description")
			sim.choose("missing")
			check(sim.phase == "choice", "Invalid pick advanced room")
			sim.choose(PICKS[room])
	check(sim.phase == "won" and sim.upgrades == PICKS, "Incomplete run")
	return sim.score

func _init() -> void:
	var sim := Sim.new()
	sim.shoot(1, 1)
	check(sim.shots == sim.startShots and sim.phase == "aim", "Tap consumed oxygen")
	play(sim, [-46, -95], 60)
	check(sim.combo == 4 and sim.score == 1000, "Opening combo")
	sim = Sim.new()
	var prediction := sim.preview(0, 25)
	play(sim, [0, 25], 60)
	var end := Vector2(sim.player.x, sim.player.y)
	check(prediction.back().distance_to(end) <= 5, "Inaccurate bank prediction")
	sim = Sim.new()
	for i in sim.startShots:
		play(sim, [0, 7], 60)
	check(sim.phase == "lost" and sim.shots == 0, "Missing defeat")
	var a := complete(30)
	var b := complete(120)
	check(a == b and a > 0, "Frame rate changed result")
	if not failed:
		print("Passed. Full runs at 30 and 120 FPS scored ", a, ".")
	quit(1 if failed else 0)
