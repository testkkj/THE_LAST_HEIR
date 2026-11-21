extends SceneTree
var failures := 0
var checks := 0
func check(ok: bool, message: String) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + message)
	if not ok:
		failures += 1
func _initialize() -> void:
	root.set_meta("test_no_auto_save", true)
	call_deferred("run")
func balanced(game: Node) -> bool:
	var ore: int = game.mine_stock + game.stored_scrap + game.workshop_scrap + game.human_cargo + game.total_parts * 2 + game.spent_scrap - game.ore_saved
	for robot in game.robots:
		ore += robot.carried + (2 if robot.role == 2 and robot.state == "assembling" else 0)
	return ore == game.total_mined and game.stored_parts + game.spent_parts == game.total_parts
func run_route(site: int, power: int, plan: int) -> void:
	var game = load("res://frontier.gd").new()
	root.add_child(game)
	game.set_process(false)
	game.set_sound(false)
	game.toggle_human()
	var ledger_ok := true
	var states_ok := true
	var snapshots := {}
	var saved_ok := true
	var pause_ok := true
	var plan_locked := false
	var power_locked := false
	for tick in range(36000):
		for recipe in range(7):
			if recipe < 2 or not game.built_sites.is_empty():
				game.queue_recipe(recipe)
		if game.robots.size() >= 2 and game.early_site < 0 and game.completed_sites.is_empty() and game.expansion_job < 0:
			game.assign_expansion(site)
		if game.completed_sites.has(site) and not game.built_sites.has(site):
			game.install_expansion(site)
		if game.built_sites.has(0) and not game.salvage_enabled:
			game.toggle_salvage()
		if game.power_restored and game.power_mode == 0:
			game.choose_power(power)
			power_locked = not game.choose_power(3 - power)
		if game.transmitter_restored:
			game.continue_demo()
			if not game.supply_role:
				game.convert_role()
			if not game.supply_started:
				game.choose_plan(plan)
				game.start_supply()
		if game.supply_started and not plan_locked:
			plan_locked = not game.choose_plan(3 - plan)
		game.simulation_step(0.05)
		ledger_ok = ledger_ok and balanced(game)
		if tick % 50 == 0:
			states_ok = states_ok and game.valid_campaign(game.campaign_snapshot())
		if game.supply_started and not snapshots.has(game.mission_phase):
			snapshots[game.mission_phase] = true
			var path := "user://final_roundtrip.dat"
			var before: Dictionary = game.campaign_snapshot()
			saved_ok = saved_ok and game.save_campaign(path) and game.load_campaign(path) and before == game.campaign_snapshot()
			game.manual_pause = false
			if not game.supply_complete:
				game.start_supply()
				var delivered: int = game.delivery_count
				var timer: float = game.supply_timer
				for frame in range(10):
					game.simulation_step(0.05)
				pause_ok = pause_ok and game.delivery_count == delivered and game.supply_timer == timer
				game.start_supply()
		if game.supply_complete:
			break
	var title := "site=%d power=%d plan=%d" % [site, power, plan]
	print("ROUTE ", title, " time=", game.elapsed, " totalparts=", game.total_parts, " delivered=", game.delivery_count, " phases=", snapshots.keys())
	check(game.supply_complete and game.delivery_count == 3 and game.packed_count == 3, "natural full demo completes " + title)
	check(ledger_ok and states_ok, "conservation and save invariants hold " + title)
	check(saved_ok and snapshots.has("outbound") and snapshots.has("waiting") and snapshots.has("packing"), "mid-packing / delivery / waiting restores " + title)
	check(pause_ok and plan_locked and power_locked, "pause and selection guards hold " + title)
	var forged: Dictionary = game.campaign_snapshot()
	forged.delivery_count = 2
	check(not game.valid_campaign(forged), "forged completion rejected " + title)
	game.free()
func run() -> void:
	for site in range(2):
		for power in [1, 2]:
			for plan in [1, 2]:
				run_route(site, power, plan)
	print("FINAL_CHECKS ", checks, " FAILURES ", failures)
	quit(0 if failures == 0 else 1)




