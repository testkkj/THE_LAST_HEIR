extends SceneTree
var captures := {}
func _initialize() -> void:
	root.set_meta("test_no_auto_save", true)
	call_deferred("run")
func shot(game: Node, name: String) -> void:
	game.update_ui()
	game.render_clock = game.elapsed
	game.queue_redraw()
	for frame in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	print("CAPTURE ", name, " ", root.get_texture().get_image().save_png("res://" + name + ".png"))
func run() -> void:
	var game = load("res://polish.gd").new()
	root.add_child(game)
	game.set_process(false)
	game.set_sound(false)
	await shot(game, "final_01_start")
	game.show_help()
	await shot(game, "final_00_help")
	game.settings_dialog.hide()
	game.toggle_human()
	for tick in range(30000):
		for recipe in range(7):
			if recipe < 2 or not game.built_sites.is_empty():
				game.queue_recipe(recipe)
		if game.robots.size() >= 2 and game.early_site < 0 and game.completed_sites.is_empty() and game.expansion_job < 0:
			game.assign_expansion(1)
		if game.completed_sites.has(1) and not game.built_sites.has(1):
			game.install_expansion(1)
		if game.robots.size() >= 3 and game.power_mode == 0:
			game.demo_tabs.current_tab = 2
			await shot(game, "final_03_power_choice")
			game.choose_power(1)
		game.simulation_step(0.05)
		if game.human_cargo > 0 and not captures.has("carrying"):
			captures.carrying = true
			await shot(game, "demo002_human_carrying")
		if not game.built_sites.is_empty() and not captures.has("early"):
			captures.early = true
			game.demo_tabs.current_tab = 0
			await shot(game, "demo002_early_facility")
		if game.robots.size() == 1 and not captures.has("robot"):
			captures.robot = true
			game.demo_tabs.current_tab = 1
			game.focus_recipe(1)
			await shot(game, "final_02_first_robot")
		if game.transmitter_restored and not game.supply_complete:
			if not captures.has("signal"):
				captures.signal = true
				await shot(game, "final_04_signal")
				game.continue_demo()
				game.demo_tabs.current_tab = 2
				await shot(game, "final_05_supply_plan")
			game.continue_demo()
			if not game.supply_role: game.convert_role()
			if not game.supply_started:
				game.choose_plan(2)
				game.start_supply()
		if game.mission_phase == "outbound" and not captures.has("delivery"):
			captures.delivery = true
			game.demo_tabs.current_tab = 2
			await shot(game, "final_06_delivery")
		if game.supply_complete:
			await shot(game, "final_07_complete")
			game.continue_demo()
			if not game.supply_role: game.convert_role()
			game.demo_tabs.current_tab = 0
			await shot(game, "final_08_freeplay")
			break
	quit(0 if game.supply_complete else 1)




