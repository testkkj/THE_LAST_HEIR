extends SceneTree
var checks:=0
var failures:=0
func _initialize():
 root.set_meta("test_no_auto_save",true)
 call_deferred("run")
func check(ok:bool,text:String):
 checks+=1
 print(("PASS " if ok else "FAIL ")+text)
 if not ok:failures+=1
func run():
 var g=load("res://main.tscn").instantiate()
 root.add_child(g)
 g.set_process(false)
 g.set_sound(false)
 check(g.load_campaign("res://region02_start.dat"),"outer arrival checkpoint loads")
 g.continue_demo()
 if not g.frontier.started:check(g.deploy_frontier(),"actual expedition command starts region02")
 var improvement:int=int(OS.get_cmdline_user_args()[1]) if OS.get_cmdline_user_args().size()>1 else 0
 var seen:Dictionary={}
 for tick in range(40000):
  if g.completion_dialog.visible:g.continue_demo()
  if OS.get_cmdline_user_args().size()>2 and (g.frontier.cleared or g.frontier.upgraded) and not g.development.built and not g.development.assembling and g.equipment.carrier_mode==0 and g.equipment.actor<0 and g.frontier.order<0:
   if not g.outer_options_open:g.toggle_outer_options()
   g.builder_button.emit_signal("pressed")
  var task:Dictionary=g.outer_task()
  if task.is_empty():break
  if not seen.has(task.kind):
   seen[task.kind]=true
   print("STAGE ",task.text)
  match task.kind:
   "camp":g.show_next_action();g.establish_button.emit_signal("pressed")
   "carrier":g.show_next_action();g.assemble_button.emit_signal("pressed")
   "refit":
    var spent_before:Vector2i=Vector2i(g.equipment.spent_ore,g.equipment.spent_parts)
    g.show_next_action()
    check(g.equipment_dialog.visible and g.equipment_choices.get_item_metadata(g.equipment_choices.selected)==Vector2i(task.actor,task.target),"guide selects the required equipment, not the already-equipped default")
    check(spent_before==Vector2i(g.equipment.spent_ore,g.equipment.spent_parts) and g.equipment.actor<0,"opening prerequisite navigation never spends or books a refit")
    g.equipment_confirm.emit_signal("pressed")
   "assign":g.show_next_action();g.field_work_buttons[task.site].emit_signal("pressed")
   "project":g.show_next_action();g.frontier_projects[improvement if task.index==0 else task.index].emit_signal("pressed")
   "read":g.show_next_action();g.record_button.emit_signal("pressed");g.record_dialog.hide()
   "apply":g.show_next_action();g.apply_button.emit_signal("pressed")
   "done":break
  g.simulation_step(0.05)
 check(g.field.reward and g.frontier.archive and g.frontier.relay and (g.frontier.cleared or g.frontier.upgraded),"following only the current task completes region02 including record and technology application")
 check(g.valid_campaign(g.campaign_snapshot()),"complete flow retains valid paid refits and resource accounting")
 check(seen.has("wait_delivery") and seen.has("wait_project") and seen.has("wait_refit"),"guide distinguishes delivery, construction and equipment waiting")
 if OS.get_cmdline_user_args().size()>0:
  check(g.load_campaign(OS.get_cmdline_user_args()[0]),"real shortcut-stalled save loads")
  g.continue_demo()
  check(g.outer_task().kind=="refit" and g.outer_task().target==1,"stalled save gives a construction-equipment instruction instead of a dead button")
  g.demo_tabs.current_tab=1
  g.update_ui()
  check(not g.frontier_projects[0].disabled,"shortcut prerequisite button is actionable")
  g.frontier_projects[0].emit_signal("pressed")
  check(g.equipment_dialog.visible and g.equipment_choices.get_item_metadata(g.equipment_choices.selected)==Vector2i(2,1) and g.frontier.order<0,"shortcut opens the correct paid prerequisite without silently booking construction")
 print("FLOW_CHECKS ",checks," FAILURES ",failures)
 quit(0 if failures==0 else 1)

