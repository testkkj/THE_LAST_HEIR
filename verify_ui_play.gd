extends SceneTree
func _initialize():
	root.set_meta("test_no_auto_save",true)
	call_deferred("run")
func run():
	var g=load("res://frontier.gd").new()
	root.add_child(g)
	g.set_process(false)
	g.set_sound(false)
	g.start_hint.pressed.emit()
	for tick in range(20000):
		for index in range(7):
			if g.recipe_done(index) or index>=2 and g.built_sites.is_empty(): continue
			g.demo_tabs.current_tab=1
			g.focus_recipe(index)
			if not g.recipe_buttons[index].disabled: g.recipe_buttons[index].pressed.emit()
		if g.robots.size()>=2 and g.completed_sites.is_empty() and g.early_site<0:
			g.demo_tabs.current_tab=0
			if not g.site_buttons[0].disabled: g.site_buttons[0].pressed.emit()
		if g.completed_sites.has(0) and not g.built_sites.has(0):
			g.demo_tabs.current_tab=1
			g.focus_recipe(7)
			if not g.install_buttons[0].disabled: g.install_buttons[0].pressed.emit()
		if g.built_sites.has(0) and not g.salvage_enabled: g.salvage_button.pressed.emit()
		if g.transmitter_restored:
			if g.completion_dialog.visible: g.completion_dialog.confirmed.emit()
			if not g.supply_role:
				g.demo_tabs.current_tab=0
				g.conversion_button.pressed.emit()
			if not g.supply_started:
				g.demo_tabs.current_tab=1
				if g.mission_plan==0: g.plan_buttons[0].pressed.emit()
				if not g.supply_button.disabled: g.supply_button.pressed.emit()
		g.simulation_step(0.05)
		if g.supply_complete: break
	var finished:bool=g.supply_complete and g.delivery_count==3
	print(("PASS " if finished else "FAIL ")+"button-driven play reaches all three deliveries")
	var valid:bool=g.valid_campaign(g.campaign_snapshot())
	print(("PASS " if valid else "FAIL ")+"button-driven completion keeps valid resource accounting")
	quit(0 if finished and valid else 1)


