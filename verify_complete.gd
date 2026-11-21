extends SceneTree
var checks:=0
var failures:=0
func _initialize():
 root.set_meta("test_no_auto_save",true)
 call_deferred("run")
func check(ok:bool,title:String):
 checks+=1
 print(("PASS " if ok else "FAIL ")+title)
 if not ok:failures+=1
func run():
 var g=load("res://main.tscn").instantiate()
 root.add_child(g)
 g.set_process(false)
 g.set_sound(false)
 check(g.load_campaign("res://finale_ready_true.dat"),"late-game campaign loads before title checks")
 g.continue_demo()
 g.start_autonomy()
 for tick in range(620):g.simulation_step(0.05)
 g.show_ending("true")
 for page in range(3):g.advance_ending()
 check(g.ending.true_seen,"new-game reset begins from a genuinely completed true ending")
 g.show_title()
 var elapsed:float=g.elapsed
 g.simulation_step(0.1)
 check(g.title_layer.visible and g.elapsed==elapsed,"title screen pauses the live campaign")
 check(g.start_from_beginning(),"new game restores the verified fresh campaign")
 check(g.elapsed==0 and g.robots.is_empty() and not g.frontier.started and not g.finale.requested and not g.ending.started and not g.title_layer.visible,"new game resets every progression layer and closes the title")
 check(not g.named_robot and not g.flower_saved and g.memory.stage==0 and not g.ending.normal_seen and not g.ending.true_seen,"new game clears all humanity and ending records")
 var backups:=0
 for file in DirAccess.get_files_at("user://"):
  if file.begins_with("before_new_game_") and file.ends_with(".dat"):backups+=1
 check(backups>0,"starting anew preserves the previous campaign in a separate backup")
 g.start_human()
 for tick in range(200):g.simulation_step(0.05)
 check(g.elapsed>0 and g.human_active,"fresh start supports real first human work")
 check(g.save_campaign("user://automation.dat"),"manual progress saves")
 var state:Dictionary=g.campaign_snapshot()
 g.show_title()
 check(g.resume_latest() and state==g.campaign_snapshot() and not g.title_layer.visible,"continue selects the exact most recent save even within the same second")
 g.manual_pause=true
 g.completion_dialog.show()
 g.continue_demo()
 check(not g.manual_pause and not g.completion_dialog.visible,"continue-operation buttons actually resume after milestone popups")
 g.load_campaign("res://finale_ready_basic.dat")
 g.open_journey()
 g.show_next_action()
 check(g.demo_tabs.current_tab==3,"next-action guide opens autonomy controls in operations")
 g.start_autonomy()
 for tick in range(620):g.simulation_step(0.05)
 g.show_next_action()
 check(g.demo_tabs.current_tab==3,"next-action guide opens ending controls in operations")
 var bad:Dictionary=g.campaign_snapshot()
 bad.finale.spent_boards+=1
 var before:Dictionary=g.campaign_snapshot()
 check(not g.valid_campaign(bad) and before==g.campaign_snapshot(),"invalid final reconstruction data leaves live progress intact")
 print("COMPLETE_CHECKS ",checks," FAILURES ",failures)
 quit(0 if failures==0 else 1)
