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
	var g=load("res://settlement.gd").new()
	root.add_child(g)
	g.set_process(false)
	g.set_sound(false)
	g.start_region_test()
	g.demo_tabs.current_tab=1
	await shot(g,"demo007_01_empty")
	g.start_setup(0)
	step(g,4)
	await shot(g,"demo007_02_camp_build")
	step(g,6)
	g.start_setup(1)
	step(g,8)
	g.demo_tabs.current_tab=0
	await shot(g,"demo007_03_choose_site")
	g.set_worksite(1)
	step(g,70)
	await shot(g,"demo007_04_operations")
	g.queue_frontier(0)
	for tick in range(14000):
		if g.frontier.order<0:
			if g.frontier.cleared and not g.frontier.relay:g.queue_frontier(2)
			elif g.frontier.relay and not g.frontier.archive:g.queue_frontier(3)
		g.simulation_step(0.05)
		if g.frontier.archive:break
	await shot(g,"demo007_05_archive")
	g.continue_demo()
	g.show_record()
	await shot(g,"demo007_06_read")
	g.record_dialog.hide()
	g.start_setup(2)
	step(g,30)
	await shot(g,"demo007_07_finish")
	quit()
