extends SceneTree
var checks:=0
var failures:=0
func check(ok:bool,title:String):
	checks+=1
	print(("PASS " if ok else "FAIL ")+title)
	if not ok:failures+=1
func _initialize():
	root.set_meta("test_no_auto_save",true)
	call_deferred("run")
func step(g:Node,seconds:float):
	for tick in range(int(seconds/0.05)):g.simulation_step(0.05)
func roundtrip(g:Node)->bool:
	var before:Dictionary=g.campaign_snapshot()
	return g.valid_campaign(before) and g.save_campaign("user://settlement007.dat") and g.load_campaign("user://settlement007.dat") and before==g.campaign_snapshot()
func run():
	var g=load("res://settlement.gd").new()
	root.add_child(g)
	g.set_process(false)
	g.set_sound(false)
	g.start_region_test()
	g.manual_pause=false
	check(g.frontier.started and not g.show_field_hub() and not g.show_field_carrier() and not g.frontier.relay,"arrival contains archive and ruins, without operational infrastructure")
	step(g,30)
	check(g.field.produced==0 and g.frontier.total_circuits==0,"no uncommanded salvage or transport on arrival")
	check(not g.start_setup(1) and not g.queue_frontier(0),"carrier and improvements require camp establishment")
	check(g.start_setup(0),"player can explicitly order camp with supplied kit")
	step(g,3)
	check(not g.settlement.camp and roundtrip(g),"camp takes physical work and resumes from mid-build save")
	step(g,7)
	check(g.show_field_hub() and not g.show_field_carrier(),"finished camp appears while carrier remains unassembled")
	check(g.start_setup(1),"carrier assembly requires a second player instruction")
	step(g,3)
	check(not g.settlement.carrier and roundtrip(g),"carrier assembly progress persists")
	step(g,6)
	check(g.show_field_carrier() and not g.settlement.assigned,"assembled carrier waits for first salvage assignment")
	step(g,20)
	check(g.field.produced==0,"no automatic first-site assignment")
	g.set_worksite(0)
	step(g,30)
	check(g.field.produced>0 and g.settlement.assigned,"first player assignment starts independent salvage and transport")
	check(g.stage_number()==3 and roundtrip(g),"goal checklist advances from actual operating state")
	g.free()
	g=load("res://settlement.gd").new()
	root.add_child(g)
	g.set_process(false)
	g.set_sound(false)
	g.start_region_test()
	g.manual_pause=false
	g.start_setup(0)
	step(g,10)
	g.start_setup(1)
	step(g,10)
	g.set_worksite(1)
	g.queue_frontier(0)
	var nav_ok:=true
	for tick in range(14000):
		if g.frontier.order<0:
			if not g.frontier.relay and g.frontier.cleared:g.queue_frontier(2)
			elif g.frontier.relay and not g.frontier.archive:g.queue_frontier(3)
		g.simulation_step(0.05)
		nav_ok=nav_ok and not g.frontier_grid.is_point_solid(g.world_cell(g.field.worker)) and not g.frontier_grid.is_point_solid(g.world_cell(g.frontier.pos))
		if g.frontier.archive:break
	check(g.frontier.archive and not g.field.reward,"archive completion does not silently apply technology")
	check(nav_ok,"newly constructed power building keeps both units outside its footprint")
	g.continue_demo()
	check(not g.start_setup(2),"technology application requires reading the recovered record")
	g.show_record()
	g.record_dialog.hide()
	check(g.settlement.read and not g.field.reward and roundtrip(g),"reading is persisted separately from applying")
	var interval:float=g.crafting_interval(g.robots[2])
	check(g.start_setup(2),"player explicitly orders application of recovered design")
	step(g,1)
	check(not g.field.reward and roundtrip(g),"design application uses visible work and survives save")
	step(g,30)
	check(g.field.reward and is_equal_approx(g.crafting_interval(g.robots[2]),interval*0.75),"finished design application changes first-base production")
	check(g.stage_number()==7 and g.valid_campaign(g.campaign_snapshot()),"final checklist and save complete only after real reward application")
	var forged:Dictionary=g.campaign_snapshot()
	forged.settlement.read=false
	check(not g.valid_campaign(forged),"forged applied-without-reading state rejected")
	g.free()
	print("SETTLEMENT_CHECKS ",checks," FAILURES ",failures)
	quit(0 if failures==0 else 1)
