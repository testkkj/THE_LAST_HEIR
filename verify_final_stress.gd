extends SceneTree
const SaveData = preload("res://save_data.gd")
var failures := 0
func check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ") + message)
	if not ok:
		failures += 1
func _initialize() -> void:
	root.set_meta("test_no_auto_save", true)
	call_deferred("run")
func ledger(game: Node) -> bool:
	var ore: int = game.mine_stock + game.stored_scrap + game.workshop_scrap + game.human_cargo + game.total_parts * 2 + game.spent_scrap - game.ore_saved
	for robot in game.robots:
		ore += robot.carried + (2 if robot.role == 2 and robot.state == "assembling" else 0)
	return ore == game.total_mined and game.total_parts == game.stored_parts + game.spent_parts
func run_seed(seed_index: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5400 + seed_index
	var game = load("res://frontier.gd").new()
	root.add_child(game)
	game.set_process(false)
	game.set_sound(false)
	game.toggle_human()
	var valid := true
	var saved := false
	for tick in range(40000):
		for recipe in range(7):
			game.queue_recipe(recipe)
		if tick < 4000 and tick % 173 == 0:
			if rng.randf() < 0.35:
				game.cancel_assembly()
			elif not game.pending_orders.is_empty():
				game.cancel_pending(rng.randi_range(0, game.pending_orders.size() - 1))
		if tick % 251 == 0:
			game.set_play_speed([1, 2, 4, 8][rng.randi_range(0, 3)])
		if game.site_cleared and game.expansion_job < 0 and game.completed_sites.size() < 2:
			game.assign_expansion(seed_index % 2 if game.completed_sites.is_empty() else 1 - int(game.completed_sites[0]))
		for site in game.completed_sites:
			game.install_expansion(site)
		if game.built_sites.has(0) and not game.salvage_enabled:
			game.toggle_salvage()
		if game.power_restored and game.power_mode == 0:
			game.choose_power(seed_index % 2 + 1)
		if game.power_restored and game.power_mode > 0 and tick % 1250 == 0:
			game.choose_power(3 - game.power_mode)
		game.simulation_step(0.05)
		valid = valid and ledger(game)
		if game.robots.size() >= 4 and not saved:
			var slot := "user://stress_%d.dat" % seed_index
			var before: Dictionary = game.campaign_snapshot()
			saved = game.save_campaign(slot) and game.load_campaign(slot) and before == game.campaign_snapshot()
			game.manual_pause = false
			DirAccess.remove_absolute(slot)
			DirAccess.remove_absolute(slot + ".bak")
		if game.demo_finished:
			game.continue_demo()
			if not game.supply_role: game.convert_role()
			if not game.supply_started:
				game.choose_plan(seed_index % 2 + 1)
				game.start_supply()
		if game.supply_complete and game.built_sites.size() == 2:
			break
	print("STRESS ", seed_index, " elapsed=", game.elapsed, " sites=", game.built_sites, " complete=", game.supply_complete)
	check(valid and game.valid_campaign(game.campaign_snapshot()), "mixed cancellation and building order preserves resources, seed %d" % seed_index)
	check(saved and game.supply_complete and game.built_sites.size() == 2, "mixed order saves and reaches both expansions plus delivery, seed %d" % seed_index)
	if seed_index == 0:
		game.continue_demo()
		game.manual_pause = false
		for tick in range(72000):
			game.simulation_step(0.05)
			valid = valid and ledger(game)
		check(valid and game.mine_stock <= 8 and game.workshop_scrap <= 8 and game.stored_parts <= 11, "one simulated hour of continued operation keeps resources and demand buffers stable")
	game.free()

func run() -> void:
	for seed_index in range(4):
		run_seed(seed_index)
	quit(0 if failures == 0 else 1)






