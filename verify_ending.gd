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
func step(g:Node,seconds:float):
 for tick in range(int(seconds/0.05)):g.simulation_step(0.05)
func roundtrip(g:Node)->bool:
 var state:Dictionary=g.campaign_snapshot()
 return g.valid_campaign(state) and g.save_campaign("user://ending_test.dat") and g.load_campaign("user://ending_test.dat") and state==g.campaign_snapshot()
func game(full:bool):
 var g=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
 root.add_child(g)
 g.set_process(false)
 g.set_sound(false)
 check(not g.show_ending("normal"),"ending locked before final reconstruction and test")
 check(g.load_campaign("res://finale_ready_true.dat" if full else "res://finale_ready_basic.dat"),"actual final reconstruction fixture loads")
 g.continue_demo()
 g.manual_pause=false
 g.open_journey()
 return g
func watch(g:Node,kind:String):
 check(g.show_ending(kind),"eligible ending opens "+kind)
 var elapsed:float=g.elapsed
 step(g,3)
 check(g.elapsed==elapsed,"ending presentation freezes background simulation")
 g.advance_ending()
 check(roundtrip(g) and g.ending.open and g.ending_layer.visible and g.ending.page==1,"ending mid-scene saves restore the exact visible scene")
 g.close_ending()
 check(not g.ending.open and g.show_ending(kind) and g.ending.page==1,"interrupted ending resumes without premature completion credit")
 g.advance_ending()
 g.advance_ending()
 check((g.ending.normal_seen if kind=="normal" else g.ending.true_seen) and not g.ending.open,"completion recorded only after final scene "+kind)
 check(roundtrip(g),"ending completion and continued operations save exactly")
func run_path(full:bool):
 var g=game(full)
 check(g.start_autonomy() and not g.start_autonomy(),"autonomy test starts once and sends researcher to rest")
 step(g,10)
 check(not g.ending.test_done and not g.show_ending("normal") and roundtrip(g),"unfinished autonomy timer cannot unlock an ending and survives save")
 g.manual_pause=false
 step(g,21)
 check(g.ending.test_done,"real simulation completes the thirty-second autonomy test")
 if full:
  watch(g,"true")
  check(g.human_active==g.ending.human_before,"true ending restores the researcher's presence state")
 else:
  check(not g.show_ending("true"),"true ending requires all six humanity records")
  watch(g,"normal")
  for topic in range(2):
   g.open_journey_dialogue(topic)
   g.advance_dialogue()
   g.advance_dialogue()
   g.choose_journey(topic)
  g.give_name()
  for line in range(5):g.advance_dialogue()
  g.care_flower()
  for line in range(5):g.advance_dialogue()
  g.toggle_journey_care()
  for tick in range(6000):
   g.simulation_step(0.05)
   if g.journey.care_done:break
  check(g.humanity_count()==6 and g.ending.normal_seen,"missed records and actual care can be completed after the normal ending")
  watch(g,"true")
  check(g.ending.normal_seen and g.ending.true_seen,"normal-to-true recovery preserves both recorded endings")
 var bad:Dictionary=g.campaign_snapshot()
 bad.ending.time=1.0
 check(not g.valid_campaign(bad),"forged completed-test countdown rejected")
 g.free()
func run():
 run_path(false)
 run_path(true)
 print("ENDING_CHECKS ",checks," FAILURES ",failures)
 quit(0 if failures==0 else 1)
