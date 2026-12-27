extends SceneTree
## Makes tests/data/house_tv.cwreplay: a whole match that the television of the house shows with --house-fakes, as if two
## players were playing it now.
##   godot --headless --path . -s res://tests/house_tv_record.gd

const Game := preload("res://scripts/core/game.gd")
const Replay := preload("res://scripts/core/replay.gd")


func _initialize() -> void:
	for n in range(1, 30):
		var agent = load("res://scripts/ai/ppo_agent.gd").new()
		var g = Game.new()
		g.journal = []
		g.chooser = agent
		g.setup(["finn", "marceline"], n % 2, 7000 + n)
		await g.start_game()
		var i := 0
		while g.phase != "over" and i < 400:
			i += 1
			if g.phase == "handoff":
				await g.cmd_start_turn()
			else:
				await g.run_command(g.turn_player, agent.pick_command(g, g.turn_player))
		print("game %d: %d turns, %d steps, %s, hp %d : %d" % [n, g.turn_number, g.journal.size(), g.phase, g.players[0].hp, g.players[1].hp])
		if g.phase == "over" and g.turn_number in range(9, 17) and g.journal.size() > 45:
			var d := Replay.from_game(g, "net", 0, "")
			d["nicks"] = ["Марси", "Гюнтер"]
			print("verify: '%s'" % await Replay.verify(Replay.parse(JSON.stringify(d))))
			Replay.write(ProjectSettings.globalize_path("res://tests/data/house_tv.cwreplay"), d)
			break
	quit()
