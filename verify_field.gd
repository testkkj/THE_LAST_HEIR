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
func game():
	var g=load("res://settlement.gd").new()
	root.add_child(g)
	g.set_process(false)
	g.set_sound(false)
	g.start_region_test()
	g.manual_pause=false
	g.start_setup(0)
	for tick in range(200):g.simulation_step(0.05)
	g.start_setup(1)
	for tick in range(200):g.simulation_step(0.05)
	g.set_worksite(0)
	return g
func step(g:Node,seconds:float):
	for tick in range(int(seconds/0.05)):g.simulation_step(0.05)
func run():
	var g=game()
	check(g.frontier.started and g.map_view==1,"packaged region02 checkpoint starts naturally completed first base")
	g.manual_pause=false
	# Separate production from transport: stop carrier temporarily, while worker fills actual buffer.
	g.frontier.circuits=24
	g.frontier.total_circuits=24
	g.frontier.phase="idle"
	g.field.produced=24
	g.field.remaining=[0,32]
	g.field.delivered_sites=[24,0]
	g.field.worksite=1
	step(g,65)
	check(g.field.buffers[1]==4 and g.field.blocked>0,"far-site buffer fills and independently blocks dismantler")
	check(g.field.worker.distance_to(g.SITES[1])<1,"dismantler physically follows detour to far site")
	# Fresh legitimate state for ledger and save checks.
	g.free()
	g=game()
	g.manual_pause=false
	g.set_worksite(1)
	g.set_priority(1)
	var valid:=true
	var nav:=true
	var snapshots:Dictionary={}
	for tick in range(4500):
		g.simulation_step(0.05)
		nav=nav and not g.frontier_grid.is_point_solid(g.world_cell(g.field.worker)) and not g.frontier_grid.is_point_solid(g.world_cell(g.frontier.pos))
		valid=valid and g.valid_campaign(g.campaign_snapshot())
		var key:String=g.frontier.phase+str(g.frontier.cargo)
		if not snapshots.has(key):
			snapshots[key]=true
			var before:Dictionary=g.campaign_snapshot()
			valid=valid and g.save_campaign("user://field006.dat") and g.load_campaign("user://field006.dat") and before==g.campaign_snapshot()
			g.manual_pause=false
	check(valid and snapshots.size()>=4,"both robots, site stock, priorities and cargo survive save/load with exact ledger")
	check(nav,"both robots stay outside walls and facility footprints")
	check(g.field.delivered_sites[1]>=4,"far-site recovered equipment physically reaches hub")
	check(g.frontier.total_circuits<=g.field.produced,"carrier never creates resources at an empty source")
	g.set_worksite(0)
	step(g,20)
	check(g.field.worker.distance_to(g.SITES[0])<1,"worksite reassignment moves robot back across map")
	g.set_priority(0)
	check(g.field.priority==0,"transport priority can change independently of worker assignment")
	var forged:Dictionary=g.campaign_snapshot()
	forged.field.buffers[0]+=1
	check(not g.valid_campaign(forged),"forged site stock rejected")
	g.frontier.circuits=0
	g.frontier.used_circuits=g.frontier.total_circuits-g.frontier.cargo
	# Artificial depleted balance only used for isolated picker test, never saved.
	g.field.buffers=[0,3]
	check(g.choose_pickup()==1,"empty priority site falls back to available stock")
	g.free()
	g=game()
	g.manual_pause=false
	g.queue_frontier(0)
	for tick in range(6000):
		g.simulation_step(0.05)
		if g.frontier.cleared:break
	check(g.frontier.cleared and g.queue_frontier(1),"second improvement can be ordered before relay")
	for tick in range(6000):
		g.simulation_step(0.05)
		if g.frontier.upgraded:break
	check(g.frontier.upgraded and not g.frontier.relay and g.valid_campaign(g.campaign_snapshot()),"both improvements before power preserve save and material accounting")
	var normal:float=g.crafting_interval(g.robots[2])
	g.field.reward=true
	check(is_equal_approx(g.crafting_interval(g.robots[2]),normal*0.75),"archive reward actually reduces first-base crafting interval by 25 percent")
	g.free()
	print("FIELD_CHECKS ",checks," FAILURES ",failures)
	quit(0 if failures==0 else 1)
