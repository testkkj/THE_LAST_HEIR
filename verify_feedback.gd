extends SceneTree
var failures := 0
func check(ok: bool, text: String):
	print(("PASS " if ok else "FAIL ") + text)
	if not ok: failures += 1
func _initialize():
	root.set_meta("test_no_auto_save", true)
	call_deferred("run")
func run():
	var g=load("res://frontier.gd").new()
	root.add_child(g)
	g.set_process(false)
	g.set_sound(false)
	g.walk_human(Vector2(460,620),0.01)
	var blocked := true
	for cell in g.expansion_cells: blocked = blocked and g.human_grid.is_point_solid(cell)
	check(blocked, "human navigation blocks both ruin sites")
	var path: PackedVector2Array=g.world_path(g.human_grid,Vector2(460,620),Vector2(128,623))
	var safe := not path.is_empty()
	var before := Vector2(460,620)
	var bed := Rect2(279,566,86,48)
	for point in path:
		for sample in range(21): safe = safe and not bed.has_point(before.lerp(point,sample/20.0))
		before=point
	check(safe, "homeward segments avoid the actual flower bed")
	g.human_pos=Vector2(128,623)
	g.toggle_human()
	var built_before_crafter := false
	var saved := false
	for tick in range(12000):
		g.queue_recipe(0)
		g.queue_recipe(1)
		if g.robots.size()==2 and g.completed_sites.is_empty() and g.early_site<0: g.assign_expansion(1)
		if g.early_site>=0 and not saved:
			var state: Dictionary=g.campaign_snapshot()
			saved=g.save_campaign("user://early.dat") and g.load_campaign("user://early.dat") and state==g.campaign_snapshot()
			g.manual_pause=false
		if g.completed_sites.has(1): g.install_expansion(1)
		g.simulation_step(0.05)
		if g.built_sites.has(1):
			built_before_crafter=g.robots.size()==2
			print("EARLY_FACILITY_TIME ",g.elapsed)
			break
	check(saved,"manual early-site work saves and restores")
	check(built_before_crafter,"expansion works before crafting and demolition robots")
	g.queue_recipe(2)
	for tick in range(6000):
		g.simulation_step(0.05)
		if g.robots.size()==3: break
	check(g.robots.size()==3 and g.choose_power(1),"scheduling priority available before generator")
	g.power_cooldown=0
	var interval: float=g.crafting_interval(g.robots[2])
	g.choose_power(2)
	check(is_equal_approx(interval,g.crafting_interval(g.robots[2])),"priority never changes crafting speed")
	check(g.valid_campaign(g.campaign_snapshot()),"pre-generator priority state is valid")
	check(not g.start_supply() and not g.supply_role,"shipping requires explicit equipment conversion")
	check(g.worker_art.size()==4,"three human poses and supply robot art load")
	quit(0 if failures==0 else 1)



