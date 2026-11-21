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
	var g=load("res://equipment.gd").new()
	root.add_child(g)
	g.set_process(false)
	g.set_sound(false)
	g.start_region_test()
	g.start_setup(0)
	step(g,10)
	g.start_setup(1)
	step(g,10)
	g.demo_tabs.current_tab=0
	g.open_equipment()
	await shot(g,"demo008_01_role_selection")
	g.equipment_dialog.hide()
	g.request_refit(1,2)
	step(g,3)
	await shot(g,"demo008_02_refit_progress")
	for tick in range(2000):
		g.simulation_step(0.05)
		if g.equipment.actor<0:break
	g.set_worksite(1)
	step(g,60)
	g.open_equipment()
	g.equipment_choices.select(1)
	g.update_refit_preview()
	await shot(g,"demo008_03_construction_choice")
	g.equipment_dialog.hide()
	g.request_refit(2,1)
	for tick in range(2000):
		g.simulation_step(0.05)
		if g.equipment.actor<0:break
	g.queue_frontier(0)
	g.demo_tabs.current_tab=1
	for tick in range(5000):
		g.simulation_step(0.05)
		if g.frontier.charged and g.frontier.phase=="project_work":break
	await shot(g,"demo008_04_construction")
	for tick in range(12000):
		if g.frontier.order<0 and g.equipment.actor<0:
			var index:=2 if not g.frontier.relay else 3
			if g.frontier.circuits<g.PROJECT_COSTS[index].z:
				if g.equipment.carrier_mode==1:g.request_refit(2,0)
			elif g.equipment.carrier_mode==0:g.request_refit(2,1)
			else:g.queue_frontier(index)
		g.simulation_step(0.05)
		if g.frontier.archive:break
	g.continue_demo()
	g.show_record()
	g.record_dialog.hide()
	g.start_setup(2)
	step(g,30)
	if not g.field.reward:
		push_error("Capture did not reach final reward")
		quit(1)
		return
	await shot(g,"demo008_05_complete")
	quit()
