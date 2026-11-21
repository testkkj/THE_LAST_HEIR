extends SceneTree
var failures:=0
var checks:=0
func check(ok:bool,text:String):
	checks+=1
	print(("PASS " if ok else "FAIL ")+text)
	if not ok: failures+=1
func _initialize():
	root.set_meta("test_no_auto_save",true)
	call_deferred("run")
func ledger(g:Node)->bool:
	var count:int=g.mine_stock+g.stored_scrap+g.workshop_scrap+g.human_cargo+g.total_parts*2+g.spent_scrap-g.ore_saved
	for r in g.robots: count+=r.carried+(2 if r.role==2 and r.state=="assembling" else 0)
	return count==g.total_mined and g.total_parts==g.stored_parts+g.spent_parts
func run_choice(choice:int):
	var g=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(g)
	g.set_process(false)
	g.set_sound(false)
	check(not g.deploy_frontier(),"expedition locked before supplies "+str(choice))
	g.start_human()
	var balanced:=true
	for tick in range(20000):
		for r in range(7):
			if r<2 or not g.built_sites.is_empty(): g.queue_recipe(r)
		if g.robots.size()>=2 and g.early_site<0 and g.completed_sites.is_empty(): g.assign_expansion(choice)
		if g.completed_sites.has(choice) and not g.built_sites.has(choice): g.install_expansion(choice)
		if g.built_sites.has(0) and not g.salvage_enabled: g.toggle_salvage()
		if g.transmitter_restored:
			g.continue_demo()
			if not g.supply_role:g.request_refit(0,1)
			if not g.supply_started:
				g.choose_plan(choice+1)
				g.start_supply()
		g.simulation_step(0.05)
		balanced=balanced and ledger(g)
		if g.supply_complete:break
	g.save_campaign("res://region02_start.dat")
	check(g.supply_complete and g.deploy_frontier(),"first base naturally unlocks second map "+str(choice))
	g.continue_demo()
	g.start_setup(0)
	for tick in range(200):g.simulation_step(0.05)
	g.start_setup(1)
	for tick in range(200):g.simulation_step(0.05)
	g.request_refit(1,2)
	for tick in range(300):g.simulation_step(0.05)
	g.set_worksite(0)
	var long_distance:float=g.path_distance(g.world_path(g.frontier_grid,g.HUB,g.SOURCE),g.HUB)
	var saves:Dictionary={}
	var snapshot_ok:=true
	var front_balanced:=true
	var nav_ok:=true
	var cancelled_pending:=false
	var cancelled_active:=false
	var saw_base_production:=false
	var parts_before:int=g.total_parts
	var choice_lock_checked:=false
	for tick in range(30000):
		if not choice_lock_checked and (g.frontier.cleared or g.frontier.upgraded) and not g.frontier.relay and g.frontier.order<0:
			check(g.equipment.carrier_mode==1 and g.frontier_requirement(1-choice),"both improvements available immediately "+str(choice))
			choice_lock_checked=true
		if g.frontier.order<0:
			if not (g.frontier.cleared or g.frontier.upgraded): plan_project(g,choice)
			elif not g.frontier.relay: plan_project(g,2)
			elif not g.frontier.archive:
				if g.field.worksite!=1:g.set_worksite(1)
				plan_project(g,3)
		if g.frontier.order==2 and not g.frontier.charged and not cancelled_pending:
			var stock:Vector3i=Vector3i(g.stored_scrap,g.stored_parts,g.frontier.circuits)
			g.cancel_frontier()
			cancelled_pending=stock==Vector3i(g.stored_scrap,g.stored_parts,g.frontier.circuits)
		if g.frontier.order==3 and g.frontier.charged and not cancelled_active:
			g.cancel_frontier()
			cancelled_active=ledger(g) and g.valid_campaign(g.campaign_snapshot())
		g.simulation_step(0.05)
		balanced=balanced and ledger(g)
		front_balanced=front_balanced and g.frontier.total_circuits==g.frontier.circuits+g.frontier.used_circuits+g.frontier.cargo
		nav_ok=nav_ok and not g.frontier_grid.is_point_solid(g.world_cell(g.frontier.pos))
		var key:String=str(g.frontier.order)+"/"+g.frontier.phase+"/"+str(g.frontier.charged)+"/"+str(g.equipment.actor)+"/"+str(g.equipment.charged)
		if not saves.has(key):
			saves[key]=true
			g.switch_map(0 if saves.size()%2==0 else 1)
			var state:Dictionary=g.campaign_snapshot()
			var path:="user://frontier_roundtrip.dat"
			snapshot_ok=snapshot_ok and g.save_campaign(path) and g.load_campaign(path) and state==g.campaign_snapshot()
			g.manual_pause=false
		if g.frontier.archive:break
	saw_base_production=g.total_parts>parts_before
	print("FRONTIER_RESULT ",choice," elapsed=",g.elapsed," circuits=",g.frontier.total_circuits," phases=",saves.size()," state=",g.frontier)
	g.continue_demo()
	g.show_record()
	g.record_dialog.hide()
	g.start_setup(2)
	for tick in range(1000):g.simulation_step(0.05)
	if choice==1:g.save_campaign("res://region03_unlocked.dat")
	check(g.field.reward,"recovered design applied by player "+str(choice))
	check(g.frontier.archive and g.frontier.relay,"two-map demo naturally completes "+str(choice))
	check(balanced and front_balanced,"both resource ledgers stay exact "+str(choice))
	check(snapshot_ok and saves.size()>=8,"travel, cargo and active projects restore across maps "+str(choice))
	check(nav_ok,"expedition follows walkable cells "+str(choice))
	check(cancelled_pending and cancelled_active,"pending and active refunds preserve all resources "+str(choice))
	check(saw_base_production,"first base keeps producing while map two is active "+str(choice))
	if choice==0:
		var short_distance:float=g.path_distance(g.world_path(g.frontier_grid,g.HUB,g.SOURCE),g.HUB)
		check(short_distance<long_distance*0.7,"demolition opens a genuinely shorter route")
	else:check(g.frontier.upgraded and not g.frontier.cleared,"capacity strategy completes while detour remains")
	var forged:Dictionary=g.campaign_snapshot()
	forged.frontier.circuits+=1
	check(not g.valid_campaign(forged),"forged frontier inventory rejected "+str(choice))
	forged=g.campaign_snapshot()
	forged.frontier.relay=false
	check(not g.valid_campaign(forged),"archive cannot exist without power "+str(choice))
	g.continue_demo()
	g.manual_pause=false
	plan_project(g,1-choice)
	for tick in range(12000):g.simulation_step(0.05)
	check(g.frontier.cleared and g.frontier.upgraded,"both improvements remain available after relay "+str(choice))
	check(ledger(g) and g.frontier.circuits<=28 and g.valid_campaign(g.campaign_snapshot()),"ten simulated minutes after ending stay bounded "+str(choice))
	g.free()
func run():
	run_choice(0)
	run_choice(1)
	print("FRONTIER_CHECKS ",checks," FAILURES ",failures)
	quit(0 if failures==0 else 1)

func plan_project(g:Node,index:int) -> bool:
	if g.frontier.order>=0 or g.equipment.actor>=0:return false
	var needed:int=g.PROJECT_COSTS[index].z
	if g.frontier.circuits<needed or index==3 and g.field.delivered_sites[1]<4:
		if g.equipment.carrier_mode!=0:g.request_refit(2,0)
		return false
	if g.equipment.carrier_mode!=1:
		g.request_refit(2,1)
		return false
	return g.queue_frontier(index)
