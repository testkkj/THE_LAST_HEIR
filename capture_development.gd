extends SceneTree
func _initialize():
	root.set_meta("test_no_auto_save",true)
	call_deferred("run")
func step(g:Node,seconds:float):
	for tick in range(int(seconds/0.05)):g.simulation_step(0.05)
func shot(g:Node,name:String):
	g.update_ui()
	g.queue_redraw()
	for frame in range(4):await process_frame
	await RenderingServer.frame_post_draw
	print("CAPTURE ",name," ",root.get_texture().get_image().save_png("res://"+name+".png"))
func run():
	var g=load("res://development.gd").new()
	root.add_child(g)
	g.set_process(false)
	g.set_sound(false)
	g.start_region_test()
	g.manual_pause=false
	g.start_setup(0)
	step(g,10)
	g.start_setup(1)
	step(g,10)
	g.request_refit(1,2)
	for tick in range(2000):
		g.simulation_step(0.05)
		if g.equipment.actor<0:break
	g.set_worksite(1)
	g.request_refit(2,1)
	for tick in range(6000):
		if g.equipment.actor<0 and g.frontier.order<0:g.queue_frontier(0)
		g.simulation_step(0.05)
		if g.frontier.cleared:break
	g.request_refit(2,0)
	for tick in range(2000):
		g.simulation_step(0.05)
		if g.equipment.actor<0:break
	g.demo_tabs.current_tab=1
	await shot(g,"demo009_01_investment")
	g.start_builder()
	for tick in range(3000):
		g.simulation_step(0.05)
		if g.development.built:break
	g.demo_tabs.current_tab=0
	g.queue_frontier(2)
	for tick in range(6000):
		g.simulation_step(0.05)
		if g.development.phase=="work" and g.frontier.cargo>0:break
	await shot(g,"demo009_02_parallel_work")
	for tick in range(10000):
		if g.frontier.order<0:
			if not g.frontier.relay:g.queue_frontier(2)
			elif not g.frontier.archive:g.queue_frontier(3)
		g.simulation_step(0.05)
		if g.frontier.archive:break
	g.continue_demo()
	g.show_record()
	g.record_dialog.hide()
	g.start_setup(2)
	step(g,40)
	g.continue_demo()
	g.demo_tabs.current_tab=3
	await shot(g,"demo009_03_results")
	g.return_to_base()
	await shot(g,"demo009_04_improved_base")
	if not g.field.reward or not g.development.built:
		push_error("Capture did not complete specialist route")
		quit(1)
	else:quit()
