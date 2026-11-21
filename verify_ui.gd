extends SceneTree
var failures:=0
func check(ok:bool,text:String):
	print(("PASS " if ok else "FAIL ")+text)
	if not ok: failures+=1
func _initialize():
	root.set_meta("test_no_auto_save",true)
	call_deferred("run")
func run():
	var g=load("res://frontier.gd").new()
	root.add_child(g)
	g.set_process(false)
	g.set_sound(false)
	check(g.demo_tabs.get_tab_count()==4,"four functional tabs exist")
	check(g.demo_tabs.get_tab_title(0)=="로봇" and g.demo_tabs.get_tab_title(3)=="운영","tab categories are explicit")
	check(g.start_hint.visible,"first character click is visibly prompted")
	g.talk_to_resident(0)
	g.talk_to_resident(0)
	check(g.human_active and not g.start_hint.visible,"character click starts repeated work without toggling it off")
	check(g.conversion_button.get_parent()==g.ops,"robot conversion belongs to robots")
	check(g.salvage_button.get_parent()==g.ops and g.robot_nodes.has(g.salvage_button),"salvage assignment remains accessible")
	check(g.tree_view.get_index()<g.recipe_cards[0].get_index(),"selected detail follows the tree")
	check(g.supply_button.get_parent()==g.plans and g.plan_buttons[0].get_parent()==g.plans,"supply production belongs to crafting")
	check(g.power_buttons[0].get_parent()==g.operating,"priorities belong to operations")
	var actions:=0
	for child in g.projects.get_children():
		if child is Button and child.visible: actions+=1
	check(actions==1 and g.guide_button.visible,"objectives exposes only navigation, not execution")
	g.power_mode=2
	g.power_cooldown=7
	g.choose_auto()
	check(g.power_mode==0 and g.power_cooldown==0,"automatic scheduling can always be restored")
	g.tree_view.selected.emit(6)
	check(g.selected_recipe==6 and g.recipe_cards[6].visible and not g.recipe_cards[0].visible,"tree selects one detail card")
	var text:String=g.missing_requirements(6)
	check(text.contains("제작 로봇 II") and text.contains("확장 시설"),"transmitter lists both actual prerequisites")
	g.focus_recipe(7)
	check(g.install_buttons[0].visible and not g.recipe_cards[6].visible,"extension branch opens installation controls")
	var before:Dictionary=g.campaign_snapshot()
	g.demo_tabs.current_tab=2
	g.guide_button.pressed.emit()
	check(before==g.campaign_snapshot() and g.demo_tabs.current_tab==1,"guide navigates without buying or starting work")
	var key:=InputEventKey.new()
	key.pressed=true
	key.keycode=KEY_4
	g._unhandled_input(key)
	check(g.demo_tabs.current_tab==3 and not g.storage_layer.visible,"shortcut four opens operations")
	key.keycode=KEY_5
	g._unhandled_input(key)
	check(g.storage_layer.visible,"shortcut five opens save panel")
	g.close_storage()
	check(g.save_campaign("user://ui003.dat") and g.load_campaign("user://ui003.dat"),"new UI preserves valid saves")
	quit(0 if failures==0 else 1)


