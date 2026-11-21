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
	return g.valid_campaign(before) and g.save_campaign("user://industry001.dat") and g.load_campaign("user://industry001.dat") and before==g.campaign_snapshot()
func game():
	var g=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(g)
	g.set_process(false)
	g.set_sound(false)
	check(g.load_campaign("res://region03_unlocked.dat"),"load naturally completed first two regions")
	g.continue_demo()
	return g
func start(g:Node):
	check(g.request_industry(),"industrial dispatch can be reserved after recovered technology")
	check(not g.request_industry(),"duplicate dispatch does not charge twice")
	for tick in range(4000):
		g.simulation_step(0.05)
		if g.industry.started:break
	check(g.industry.started and g.industry.spent_parts==8 and g.industry.spent_ore==16,"paid dispatch starts the third region with real base materials")
	g.save_campaign("res://region03_start.dat")
	step(g,6)
	check(g.industry.installed and not g.industry.active,"installed line waits for player activation")
	g.toggle_industrial_work()
func run_strategy(adaptive:bool):
	var g=game()
	start(g)
	var begin:float=g.elapsed
	check(g.choose_contract(1 if adaptive else 0),"player selects distinct support specification")
	g.queue_core()
	var balanced:=true
	var valid:=true
	var nav:=true
	var snapshots:Dictionary={}
	var canceled:=false
	for tick in range(12000):
		if adaptive and not g.industry.core_charged:
			if g.industry.boards<g.core_cost().y:
				g.choose_sorting(2)
				g.choose_industrial_power(2)
			else:
				g.choose_sorting(1)
				g.choose_industrial_power(1)
		g.simulation_step(0.05)
		balanced=balanced and ledger(g)
		nav=nav and not g.industrial_grid.is_point_solid(g.world_cell(g.industry.pos))
		var key:String=str(g.industry.press_reserved)+"/"+str(g.industry.bench_reserved)+"/"+g.industry.phase+"/"+str(g.industry.core_charged)
		if not snapshots.has(key):
			snapshots[key]=true
			valid=valid and roundtrip(g)
			g.manual_pause=false
		if g.industry.core_charged and not canceled:
			var products:Vector2i=Vector2i(g.industry.plates,g.industry.boards)
			canceled=g.cancel_core() and Vector2i(g.industry.plates,g.industry.boards)==products+g.core_cost()
			g.queue_core()
		if g.industry.complete:break
	check(g.industry.complete,"industrial core naturally completes, adaptive="+str(adaptive))
	check(balanced and valid and snapshots.size()>=6,"resources and multiple processing/transport saves stay exact, adaptive="+str(adaptive))
	check(nav,"07 avoids all machine footprints, adaptive="+str(adaptive))
	check(canceled,"canceling core assembly returns both manufactured products, adaptive="+str(adaptive))
	g.continue_demo()
	g.choose_sorting(0)
	g.choose_industrial_power(0)
	g.toggle_exports()
	var partial:=false
	var base_before:Vector3i
	var exports_before:=Vector2i.ZERO
	for tick in range(5000):
		if g.industry.export_phase=="outbound" and not partial:
			partial=roundtrip(g)
			base_before=Vector3i(g.total_mined,g.total_parts,g.total_delivered)
			exports_before=Vector2i(g.industry.exported_plates,g.industry.exported_boards)
		g.simulation_step(0.05)
		balanced=balanced and ledger(g)
		if g.industry.deliveries>0:break
	check(g.industry.deliveries>0 and partial,"first support physically leaves sector and preserves in-flight cargo, adaptive="+str(adaptive))
	check(g.industry.exported_plates==g.CONTRACT_LOADS[g.industry.contract].x and g.industry.exported_boards==g.CONTRACT_LOADS[g.industry.contract].y and balanced and roundtrip(g),"first support supplies real ore and standard parts without violating original ledgers, adaptive="+str(adaptive))
	if not adaptive:g.save_campaign("res://network_start.dat")
	g.continue_demo()
	g.switch_map(0)
	check(not g.industry_view and g.map_view==0,"all three maps can be visited after industrial support")
	g.switch_industry()
	var forged:Dictionary=g.campaign_snapshot()
	forged.industry.plates+=1
	check(not g.valid_campaign(forged),"forged industrial products are rejected")
	step(g,600)
	check(ledger(g) and g.valid_campaign(g.campaign_snapshot()) and g.industry.remaining>=0,"post-support production remains bounded for ten simulated minutes")
	print("INDUSTRY_RESULT adaptive=",adaptive," sector_elapsed=",g.elapsed-begin-600," raw=",g.industry.collected," products=",g.industry.total_plates,"/",g.industry.total_boards," deliveries=",g.industry.deliveries)
	g.free()
func run_recovery():
	var g=game()
	start(g)
	g.choose_contract(1)
	g.choose_sorting(1)
	g.choose_industrial_power(1)
	for tick in range(2000):
		g.simulation_step(0.05)
		if g.industry.press_reserved>0:break
	var held:float=g.industry.press_timer
	g.choose_industrial_power(2)
	step(g,2)
	check(g.industry.press_reserved==2 and is_equal_approx(held,g.industry.press_timer),"zero power preserves invested material and machining progress")
	g.choose_industrial_power(1)
	step(g,600)
	check(g.industry.boards==0 and g.industrial_diagnosis().contains("기판"),"one-sided production clearly exposes the missing product")
	check(g.industry.remaining+g.industry.mixed+g.industry.cargo>=12,"output caps preserve enough unprocessed material to recover from a one-sided plan")
	g.choose_sorting(2)
	g.choose_industrial_power(2)
	g.queue_core()
	for tick in range(8000):
		g.simulation_step(0.05)
		if g.industry.complete:break
	check(g.industry.complete and ledger(g),"changing actual process settings recovers the stalled plan without resetting or free resources")
	g.free()
func run():
	run_strategy(false)
	run_strategy(true)
	run_recovery()
	print("INDUSTRY_CHECKS ",checks," FAILURES ",failures)
	quit(0 if failures==0 else 1)
