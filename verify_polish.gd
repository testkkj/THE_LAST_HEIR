extends SceneTree
var fails:=0
func check(ok:bool,text:String):
	print(("PASS " if ok else "FAIL ")+text)
	if not ok:fails+=1
func _initialize():
	root.set_meta("test_no_auto_save",true)
	call_deferred("run")
func run():
	var g=load("res://frontier.gd").new()
	root.add_child(g)
	g.set_process(false)
	g.set_sound(false)
	g.start_human()
	var stage1:=false
	var stage2:=false
	var stage3:=false
	var stage4:=false
	var in_transit:=false
	var restored:=false
	var moved:=false
	var p:=Vector2.ZERO
	for tick in range(14000):
		for r in range(7):
			if r<2 or not g.built_sites.is_empty():g.queue_recipe(r)
		if g.robots.size()>=2 and g.completed_sites.is_empty() and g.early_site<0:
			stage1=g.expansion_step().begins_with("1/3")
			g.assign_expansion(0)
			stage2=g.expansion_step().begins_with("2/3")
		if g.completed_sites.has(0) and not g.built_sites.has(0):
			if g.aux_building<0:stage3=g.expansion_step().begins_with("3/3")
			g.install_expansion(0)
			if g.aux_building>=0:stage4=g.expansion_step().contains("설치 중")
		if g.built_sites.has(0) and not g.salvage_enabled and not in_transit:g.toggle_salvage()
		g.simulation_step(0.05)
		if g.robots.size()==4 and g.robots[3].carried>0 and not in_transit:
			in_transit=true
			p=g.robots[3].pos
			var state:Dictionary=g.campaign_snapshot()
			restored=g.save_campaign("user://support_cargo.dat") and g.load_campaign("user://support_cargo.dat") and state==g.campaign_snapshot()
			g.manual_pause=false
			g.toggle_salvage()
			check(g.support_status().contains("운반 중"),"stopping collection still reports carried ore")
			g.convert_role()
			check(g.message.contains("내려놓"),"carried ore blocks equipment conversion with reason")
		if in_transit:
			moved=moved or g.robots[3].pos.distance_to(p)>10
			if g.robots[3].carried==0:break
	check(stage1 and stage2,"extension distinguishes site choice from clearing")
	check(stage3 and stage4,"extension distinguishes secured site from installation")
	check(not g.built_sites.is_empty() and g.expansion_step().contains("가동"),"extension clearly confirms operational effect")
	check(in_transit and moved,"support physically transports recovered ore")
	check(restored,"support cargo survives save and restore")
	check(in_transit and g.robots[3].carried==0 and g.support_total>0,"support finishes delivery even after collection is disabled")
	check(g.valid_campaign(g.campaign_snapshot()),"support delivery preserves resource accounting")
	check(g.colony_art.size()==6,"resource, crate, platform and archive atlas loads")
	check(not g.navigation.is_point_solid(g.world_cell(Vector2(580,420))),"new supply dock approach is reachable")
	quit(0 if fails==0 else 1)
