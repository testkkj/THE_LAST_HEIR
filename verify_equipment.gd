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
func restored(g:Node)->bool:
	var before:Dictionary=g.campaign_snapshot()
	return g.valid_campaign(before) and g.save_campaign("user://equipment008.dat") and g.load_campaign("user://equipment008.dat") and before==g.campaign_snapshot()
func game(deploy:bool=true):
	var g=load("res://equipment.gd").new()
	root.add_child(g)
	g.set_process(false)
	g.set_sound(false)
	g.load_campaign("res://region02_start.dat")
	g.continue_demo()
	if deploy:g.deploy_frontier()
	return g
func ready_field(g:Node):
	g.start_setup(0)
	step(g,10)
	g.start_setup(1)
	step(g,10)
func run():
	var g=game(false)
	check(g.supply_role and g.equipment.completed==1,"fixture includes paid first-base supply conversion")
	g.convert_role()
	check(g.equipment_dialog.visible and g.supply_role and g.equipment.actor==-1,"legacy conversion button opens role selection without instant change")
	g.equipment_dialog.hide()
	check(g.request_refit(0,0),"base demolition equipment can be explicitly selected")
	check(not g.request_refit(0,0) and not g.start_supply() and not g.deploy_frontier(),"duplicate requests, shipment and deployment blocked during refit")
	var paid_before:int=g.equipment.spent_parts
	for tick in range(500):
		g.simulation_step(0.05)
		if g.equipment.charged:break
	check(g.equipment.charged and g.supply_role and g.equipment.spent_parts==paid_before+2,"materials charged once at dock while old role remains installed")
	check(restored(g),"base active conversion saves and restores exact material accounting")
	check(g.cancel_refit() and g.equipment.spent_parts==paid_before and g.supply_role,"active cancellation fully refunds refit and preserves old role")
	check(not g.cancel_refit(),"repeated cancellation cannot create materials")
	g.request_refit(0,0)
	step(g,25)
	check(not g.supply_role and g.equipment.completed==2,"demolition role changes only after physical refit work")
	g.request_refit(0,1)
	step(g,25)
	check(g.supply_role and restored(g),"return to supply role also costs materials and preserves save")
	g.free()
	g=game()
	ready_field(g)
	g.set_worksite(0)
	step(g,10)
	check(not g.settlement.assigned and g.field.produced==0,"arrival robot does not silently become a dismantler")
	check(g.request_refit(1,2),"player explicitly chooses field dismantling equipment")
	for tick in range(500):
		g.simulation_step(0.05)
		if g.equipment.charged:break
	check(not g.equipment.worker_ready and restored(g),"field worker keeps its old image and role during saved refit")
	step(g,10)
	g.set_worksite(1)
	check(g.equipment.worker_ready and g.settlement.assigned,"paid dismantler conversion unlocks explicit worksite assignment")
	var ore:int=g.equipment.spent_ore
	var parts:int=g.equipment.spent_parts
	g.set_worksite(0)
	g.set_worksite(1)
	g.set_priority(1)
	check(g.equipment.spent_ore==ore and g.equipment.spent_parts==parts,"ordinary worksite and transport instructions do not charge role-conversion costs")
	check(not g.queue_frontier(0) and g.equipment.carrier_mode==0,"carrier cannot silently acquire demolition or construction tools")
	for tick in range(4000):
		g.simulation_step(0.05)
		if g.frontier.cargo>0:break
	check(g.frontier.cargo>0 and g.request_refit(2,1),"loaded carrier can reserve refit without losing cargo")
	var remaining:bool=true
	for tick in range(1000):
		if g.frontier.cargo>0:remaining=remaining and not g.equipment.charged and g.equipment.carrier_mode==0
		g.simulation_step(0.05)
		if g.equipment.charged:break
	check(remaining and g.frontier.cargo==0 and g.equipment.charged,"loaded cargo reaches hub before charging and installing new equipment")
	check(restored(g),"carrier conversion with delivered circuits survives save/load")
	step(g,8)
	check(g.equipment.carrier_mode==1 and g.field_carrier_label()=="05 건설","construction appearance persists after paid refit, independent of project")
	check(g.queue_frontier(0),"construction-equipped robot accepts demolition project")
	check(not g.request_refit(2,0),"equipment cannot change while project is pending")
	for tick in range(5000):
		g.simulation_step(0.05)
		if g.frontier.cleared:break
	var total:int=g.frontier.total_circuits
	step(g,25)
	check(g.frontier.cleared and g.equipment.carrier_mode==1 and g.frontier.total_circuits==total,"completed construction does not auto-switch to hauling or generate cargo")
	check(g.request_refit(2,0),"resuming delivery requires selecting hauling equipment")
	step(g,35)
	check(g.equipment.carrier_mode==0 and g.frontier.total_circuits>total and restored(g),"paid return conversion resumes real hauling with conserved inventory")
	var forged:Dictionary=g.campaign_snapshot()
	forged.equipment.spent_parts-=2
	check(not g.valid_campaign(forged),"forged free equipment conversion is rejected")
	g.free()
	print("EQUIPMENT_CHECKS ",checks," FAILURES ",failures)
	quit(0 if failures==0 else 1)
