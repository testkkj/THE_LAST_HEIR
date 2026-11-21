extends SceneTree
var captured:Dictionary={}
func _initialize():
	root.set_meta("test_no_auto_save",true)
	call_deferred("run")
func shot(g:Node,name:String):
	g.render_clock=g.elapsed
	g.update_ui()
	g.queue_redraw()
	for frame in range(4):await process_frame
	await RenderingServer.frame_post_draw
	print("CAPTURE ",name," ",root.get_texture().get_image().save_png("res://"+name+".png"))
func run():
	var g=load("res://frontier.gd").new()
	root.add_child(g)
	g.set_process(false)
	g.set_sound(false)
	g.start_human()
	for tick in range(20000):
		for r in range(7):
			if r<2 or not g.built_sites.is_empty():g.queue_recipe(r)
		if g.robots.size()>=2 and g.early_site<0 and g.completed_sites.is_empty():g.assign_expansion(0)
		if g.completed_sites.has(0) and not g.built_sites.has(0):g.install_expansion(0)
		if g.built_sites.has(0) and not g.salvage_enabled:g.toggle_salvage()
		if g.transmitter_restored:
			g.continue_demo()
			if not g.supply_role:g.convert_role()
			if not g.supply_started:
				g.choose_plan(1)
				g.start_supply()
		g.simulation_step(0.05)
		if g.robots.size()==4 and g.robots[3].carried>0 and not captured.has("support"):
			captured.support=true
			g.demo_tabs.current_tab=0
			await shot(g,"demo005_01_recovery_support")
		if g.supply_complete:break
	g.continue_demo()
	g.demo_tabs.current_tab=0
	await shot(g,"demo005_02_supply_dock")
	g.deploy_button.pressed.emit()
	g.demo_tabs.current_tab=2
	await shot(g,"demo005_03_frontier_start")
	g.frontier_projects[0].pressed.emit()
	for tick in range(20000):
		if g.frontier.order<0:
			if not g.frontier.relay:g.queue_frontier(2)
			elif not g.frontier.archive:g.queue_frontier(3)
		g.simulation_step(0.05)
		if g.frontier.cleared and not captured.has("gate"):
			captured.gate=true
			g.demo_tabs.current_tab=1
			await shot(g,"demo005_04_shortcut")
		if g.frontier.cargo>0 and not captured.has("cargo"):
			captured.cargo=true
			g.demo_tabs.current_tab=0
			await shot(g,"demo005_05_circuit_haul")
		if g.frontier.relay and not captured.has("relay"):
			captured.relay=true
			g.demo_tabs.current_tab=1
			await shot(g,"demo005_06_relay")
		if g.frontier.archive:
			await shot(g,"demo005_07_two_map_ending")
			g.continue_demo()
			g.switch_map(0)
			await shot(g,"demo005_08_return_base")
			break
	quit(0 if g.frontier.archive else 1)
