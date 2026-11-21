extends SceneTree
var checks:=0
var failures:=0
func _initialize():
 root.size=Vector2i(1150,740)
 root.set_meta("test_no_auto_save",true)
 call_deferred("run")
func check(ok:bool,title:String):
 checks+=1
 print(("PASS " if ok else "FAIL ")+title)
 if not ok:failures+=1
func mouse(button:Button,down:bool):
 var event:=InputEventMouseButton.new()
 event.button_index=MOUSE_BUTTON_LEFT
 event.pressed=down
 event.position=button.get_global_rect().get_center()
 root.push_input(event,true)

func run():
 var g=load("res://main.tscn").instantiate()
 root.add_child(g)
 g.set_process(false)
 g.set_sound(false)
 var checkpoint:String=OS.get_cmdline_user_args()[0]
 for speed in [1,2,4,8]:
  check(g.load_campaign(checkpoint),"player checkpoint loads at speed %d" % speed)
  g.continue_demo()
  g.play_speed=speed
  g.show_next_action()
  g.update_ui()
  for f in range(6):await process_frame
  var button:Button=g.field_work_buttons[0]
  check(g.demo_tabs.current_tab==0 and g.demo_goal.text.contains("첫 회수지") and button.is_visible_in_tree() and not button.disabled,"guide shows available first assignment at speed %d" % speed)
  var changes:=[0]
  var on_visibility:=func():changes[0]+=1
  button.visibility_changed.connect(on_visibility)
  mouse(button,true)
  for frame in range(12):
   g._process(1.0/60)
   g.update_ui()
   await process_frame
  check(button.is_pressed() and changes[0]==0,"held mouse survives live UI refresh without visibility flicker at speed %d" % speed)
  mouse(button,false)
  await process_frame
  button.visibility_changed.disconnect(on_visibility)
  check(g.settlement.assigned,"real mouse release assigns first recovery site at speed %d" % speed)
  for tick in range(1800):g.simulation_step(1.0/60)
  check(g.field.produced>0,"assignment produces circuits at speed %d" % speed)
  check(g.queue_frontier(0),"current construction equipment can start zero-circuit shortcut")
  for tick in range(2400):g.simulation_step(1.0/60)
  check(g.frontier.cleared,"first improvement completes from player save")
  check(g.demo_next_goal().contains("운반") and int(g.guide_destination()[1])==0,"insufficient circuits now clearly routes to transport refit")
  check(g.valid_campaign(g.campaign_snapshot()),"progress retains valid resource accounting")
 for entry in [["new_game.dat",""],["region03_start.dat","switch_industry"],["network_start.dat","switch_network"],["central_start.dat","switch_central"],["memory_start.dat","memory"],["journey_start.dat","open_journey"],["finale_ready_basic.dat","open_journey"]]:
  check(g.load_campaign("res://"+entry[0]),"UI checkpoint loads: "+entry[0])
  g.continue_demo()
  if entry[1]=="memory":g.open_trace_construction(2)
  elif entry[1]!="":g.call(entry[1])
  g.update_ui()
  var changes:=[0]
  var controls:Array[Control]=[]
  for column in [g.ops,g.plans,g.projects,g.operating]:
   for node in column.get_children():
    if node is Control:controls.append(node)
  var callback:=func():changes[0]+=1
  for control in controls:control.visibility_changed.connect(callback)
  for refresh in range(12):g.update_ui()
  for control in controls:control.visibility_changed.disconnect(callback)
  check(changes[0]==0,"unchanged menus remain visible without hide/show cycles: "+entry[0])
 print("INPUT_CHECKS ",checks," FAILURES ",failures)
 quit(0 if failures==0 else 1)



