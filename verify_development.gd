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
func ledger(g:Node)->bool:
	var ore:int=g.mine_stock+g.stored_scrap+g.workshop_scrap+g.human_cargo+g.total_parts*2+g.spent_scrap-g.ore_saved
	for r in g.robots:ore+=r.carried+(2 if r.role==2 and r.state=="assembling" else 0)
	return ore==g.total_mined and g.total_parts==g.stored_parts+g.spent_parts
func step(g:Node,seconds:float):
	for tick in range(int(seconds/0.05)):g.simulation_step(0.05)
func roundtrip(g:Node)->bool:
	var before:Dictionary=g.campaign_snapshot()
	return g.valid_campaign(before) and g.save_campaign("user://development009.dat") and g.load_campaign("user://development009.dat") and before==g.campaign_snapshot()
func plan(g:Node,index:int):
	if g.frontier.order>=0 or g.equipment.actor>=0:return
	if g.development.built:g.queue_frontier(index)
	elif g.frontier.circuits<g.PROJECT_COSTS[index].z:
		if g.equipment.carrier_mode!=0:g.request_refit(2,0)
	elif g.equipment.carrier_mode!=1:g.request_refit(2,1)
	else:g.queue_frontier(index)
func run_case(choice:int):
	var g=load("res://development.gd").new()
	root.add_child(g)
	g.set_process(false)
	g.set_sound(false)
	g.start_region_test()
	g.manual_pause=false
	check(not g.start_builder(),"specialist locked before first operating improvement "+str(choice))
	g.start_setup(0)
	step(g,10)
	g.start_setup(1)
	step(g,10)
	g.request_refit(1,2)
	for tick in range(2000):
		g.simulation_step(0.05)
		if g.equipment.actor<0:break
	g.set_worksite(1)
	for tick in range(6000):
		plan(g,choice)
		g.simulation_step(0.05)
		if g.frontier_done(choice):break
	check(g.frontier_done(choice),"initial hybrid strategy still completes first improvement "+str(choice))
	check(not g.start_builder(),"hauling equipment is explicit prerequisite for division of labor "+str(choice))
	g.request_refit(2,0)
	for tick in range(2000):
		g.simulation_step(0.05)
		if g.equipment.actor<0:break
	check(g.start_builder(),"player can invest in dedicated construction robot "+str(choice))
	check(not g.request_refit(2,1) and not g.queue_frontier(2),"assembly excludes overlapping equipment and project jobs "+str(choice))
	check(roundtrip(g),"pending specialist reservation restores "+str(choice))
	for tick in range(3000):
		g.simulation_step(0.05)
		if g.development.charged:break
	check(g.development.charged and roundtrip(g),"paid specialist assembly resumes after save "+str(choice))
	check(g.cancel_builder() and ledger(g) and g.development.spent_parts==0,"assembly cancellation refunds exact invested materials "+str(choice))
	check(not g.cancel_builder(),"repeated cancellation cannot duplicate resources "+str(choice))
	g.start_builder()
	for tick in range(3000):
		g.simulation_step(0.05)
		if g.development.built:break
	check(g.development.built and g.development.spent_parts==6 and g.development.spent_ore==12,"specialist built once with exact capital cost "+str(choice))
	if choice==0:
		g.request_refit(2,1)
		for tick in range(2000):
			g.simulation_step(0.05)
			if g.equipment.actor<0:break
		g.queue_frontier(2)
		check(g.frontier.order==2 and g.request_refit(2,0),"dedicated construction allows hauler equipment recovery without canceling the project")
		check(roundtrip(g),"concurrent dedicated project and hauler refit restore independently")
		for tick in range(2000):
			g.simulation_step(0.05)
			if g.equipment.actor<0:break
	var refits:int=g.equipment.counts[2]
	var concurrent:=false
	var saves:Dictionary={}
	var restored:=true
	var nav:=true
	var balanced:=true
	var pending_wait:=false
	var canceled_active:=false
	var previous_shipments:int=g.frontier.shipments
	for tick in range(16000):
		if g.frontier.order<0:
			if not g.frontier.relay:plan(g,2)
			elif not g.frontier.archive:plan(g,3)
		if g.frontier.order>=0 and not g.frontier.charged and g.frontier.circuits<g.PROJECT_COSTS[g.frontier.order].z:pending_wait=true
		if choice==0 and g.frontier.charged and not canceled_active:
			var stock:Vector3i=Vector3i(g.stored_scrap,g.stored_parts,g.frontier.circuits)
			var cost:Vector3i=g.PROJECT_COSTS[g.frontier.order]
			var carrier_phase:String=g.frontier.phase
			var carrier_timer:float=g.frontier.timer
			g.cancel_frontier()
			canceled_active=Vector3i(g.stored_scrap,g.stored_parts,g.frontier.circuits)==stock+cost and carrier_phase==g.frontier.phase and is_equal_approx(carrier_timer,g.frontier.timer)
		g.simulation_step(0.05)
		if g.frontier.charged and g.frontier.shipments>previous_shipments:concurrent=true
		previous_shipments=g.frontier.shipments
		balanced=balanced and ledger(g) and g.frontier.total_circuits==g.frontier.circuits+g.frontier.cargo+g.frontier.used_circuits
		nav=nav and not g.frontier_grid.is_point_solid(g.world_cell(g.development.pos)) and not g.frontier_grid.is_point_solid(g.world_cell(g.frontier.pos)) and not g.frontier_grid.is_point_solid(g.world_cell(g.field.worker))
		var key:String=g.development.phase+"/"+g.frontier.phase+"/"+str(g.frontier.charged)
		if not saves.has(key):
			saves[key]=true
			restored=restored and roundtrip(g)
			g.manual_pause=false
		if g.frontier.archive:break
	check(g.frontier.archive,"specialist path naturally reaches archive "+str(choice))
	check(concurrent,"actual delivery occurs while specialist is working "+str(choice))
	check(g.equipment.counts[2]==refits and g.equipment.carrier_mode==0,"hauler never needs another equipment conversion for remaining construction "+str(choice))
	check(restored and saves.size()>=7,"independent hauling and construction phases restore together "+str(choice))
	check(nav and balanced,"three mobile units respect obstacles and both material ledgers "+str(choice))
	# Legacy/new pipelines separately cover reservation; actual waiting is recorded below.
	if choice==0:check(canceled_active,"canceling specialist project refunds resources without resetting hauler "+str(choice))
	check(g.development.long_route>=g.field_route_length() and not g.development.samples_after.is_empty(),"improvement panel uses route geometry and real delivery samples "+str(choice))
	check(g.benefit_text().contains("실측") and g.benefit_text().contains("설비 기준"),"measured delivery and theoretical production rates are distinguished "+str(choice))
	g.continue_demo()
	g.show_record()
	g.record_dialog.hide()
	g.start_setup(2)
	step(g,45)
	check(g.field.reward and g.development.reward_seen and roundtrip(g),"applied technology and its before-after display persist "+str(choice))
	g.continue_demo()
	g.return_to_base()
	check(g.map_view==0 and g.demo_tabs.current_tab==3 and g.benefit_info.visible,"ending links directly to improved first-base production "+str(choice))
	var forged:Dictionary=g.campaign_snapshot()
	forged.development.spent_parts=0
	check(not g.valid_campaign(forged),"free specialist investment is rejected "+str(choice))
	step(g,600)
	check(ledger(g) and g.valid_campaign(g.campaign_snapshot()) and g.frontier.circuits<=28,"post-ending specialist simulation stays bounded "+str(choice))
	print("SPECIALIST_RESULT ",choice," elapsed=",g.elapsed," refits=",g.equipment.counts[2]," concurrent=",concurrent," pending_wait=",pending_wait," phases=",saves.size())
	g.free()
func run():
	run_case(0)
	run_case(1)
	run_refit_position()
	print("DEVELOPMENT_CHECKS ",checks," FAILURES ",failures)
	quit(0 if failures==0 else 1)

func run_refit_position():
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
	for tick in range(3000):
		g.simulation_step(0.05)
		if g.frontier.phase=="salvage":break
	var before:int=g.frontier.total_circuits
	check(g.frontier.phase=="salvage" and g.frontier.cargo==0 and g.request_refit(2,1),"refit can be requested at the loading site before pickup")
	for tick in range(2000):
		g.simulation_step(0.05)
		if g.equipment.actor<0:break
	check(g.frontier.total_circuits==before and g.frontier.phase=="to_source","construction refit clears stale loading phase without remote pickup")
	g.request_refit(2,0)
	for tick in range(2000):
		g.simulation_step(0.05)
		if g.equipment.actor<0:break
	check(g.frontier.total_circuits==before and g.frontier.pos.distance_to(g.SITES[g.field.pickup])>100,"returning to haul equipment cannot collect a distant pile from the hub")
	check(g.valid_campaign(g.campaign_snapshot()) and ledger(g),"refit location recovery preserves save and material ledgers")
	g.free()
