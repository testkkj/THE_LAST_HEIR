extends SceneTree
func _initialize():
	root.set_meta("test_no_auto_save",true)
	call_deferred("run")
func shot(g:Node,name:String):
	g.update_ui()
	g.queue_redraw()
	for frame in range(4):await process_frame
	await RenderingServer.frame_post_draw
	print("CAPTURE ",root.get_texture().get_image().save_png("res://"+name+".png"))
func run():
	var g=load("res://settlement.gd").new()
	root.add_child(g)
	g.set_process(false)
	g.set_sound(false)
	g.start_region_test()
	g.demo_tabs.current_tab=0
	await shot(g,"demo007_start")
	g.manual_pause=false
	g.start_setup(0)
	for tick in range(220):g.simulation_step(0.05)
	g.start_setup(1)
	for tick in range(220):g.simulation_step(0.05)
	g.set_worksite(1)
	for tick in range(1900):g.simulation_step(0.05)
	await shot(g,"demo007_buffers")
	g.queue_frontier(0)
	for tick in range(14000):
		if g.frontier.order<0:
			if not g.frontier.relay:g.queue_frontier(2)
			elif not g.frontier.archive:g.queue_frontier(3)
		g.simulation_step(0.05)
		if g.frontier.archive:break
	await shot(g,"demo007_complete")
	g.continue_demo()
	g.demo_tabs.current_tab=2
	g.show_record()
	await shot(g,"demo007_record")
	g.record_dialog.hide()
	g.demo_tabs.current_tab=1
	await shot(g,"demo007_build")
	quit()
