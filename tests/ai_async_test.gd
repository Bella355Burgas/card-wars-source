extends SceneTree
## The AI's background decisions (pick_command_async, pick_choice_async, mulligan_async) are the ones
## it takes on the main thread: whole games played both ways end in the same state.
##   godot --headless --path . -s res://tests/ai_async_test.gd -- [games] [seed]

const Game = preload("res://scripts/core/game.gd")
const CardDB = preload("res://scripts/core/card_db.gd")
const PolicyAgent = preload("res://scripts/ai/policy_agent.gd")


class Chooser extends RefCounted:
	var game_ref: WeakRef
	var agents: Array
	var later: bool
	func choose(req: Dictionary):
		var g = game_ref.get_ref()
		var agent = agents[int(req.get("player", g.turn_player))]
		return await agent.pick_choice_async(g, req) if later else agent.pick_choice(g, req)


func _initialize() -> void:
	OS.low_processor_usage_mode_sleep_usec = 1
	var args := OS.get_cmdline_user_args()
	var games := int(args[0]) if args.size() > 0 else 4
	var base := int(args[1]) if args.size() > 1 else 1
	var fails := 0
	for i in games:
		var a: Array = await _play(base + i, false)
		var b: Array = await _play(base + i, true)
		if a != b:
			fails += 1
		print("%s game %d: %d commands, %d and %d" % ["OK  " if a == b else "FAIL", base + i, a[1], a[0], b[0]])
	print("ai async test: fails=%d" % fails)
	quit(1 if fails > 0 else 0)


## [hash of the whole game, commands played], the AI on both seats: a weak level (it draws at random) and a strong one.
func _play(seed_value: int, later: bool) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var heroes: Array = CardDB.hero_ids()
	var picks := [heroes[rng.randi() % heroes.size()], heroes[rng.randi() % heroes.size()]]
	var agents := [PolicyAgent.new("res://data/ai_policy_50k.json", 1.0), PolicyAgent.new("res://data/ai_policy.json")]
	for k in 2:
		agents[k].rng.seed = seed_value + k
	var g := Game.new()
	var ch := Chooser.new()
	ch.game_ref = weakref(g)
	ch.agents = agents
	ch.later = later
	g.chooser = ch
	g.setup(picks, seed_value % 2, seed_value)
	for p in 2:
		if await agents[p].mulligan_async(g, p) if later else agents[p].mulligan(g, p):
			await g.cmd_mulligan(p)
	await g.start_game()
	var steps := 0
	var trail := []
	while g.phase != "over" and steps < 600:
		if g.phase == "handoff":
			await g.cmd_start_turn()
			continue
		steps += 1
		var p: int = g.turn_player
		var cmd: Dictionary = await agents[p].pick_command_async(g, p) if later else agents[p].pick_command(g, p)
		var before: int = g.state_hash()
		trail.append([before, cmd])
		await g.run_command(p, cmd)
		if g.state_hash() == before and g.turn_player == p:
			agents[p].ban_command(before, cmd)
	g.chooser = null
	return [hash([trail, g.state_hash()]), steps]
