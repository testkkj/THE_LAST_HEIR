extends SceneTree
const SaveData=preload("res://save_data.gd")
var checks:=0
var failures:=0
func _initialize():
 root.set_meta("test_no_auto_save",true)
 call_deferred("run")
func check(ok:bool,title:String):
 checks+=1
 print(("PASS " if ok else "FAIL ")+title)
 if not ok:failures+=1
func ledger(g:Node)->bool:
 var ore:int=g.mine_stock+g.stored_scrap+g.workshop_scrap+g.human_cargo+g.total_parts*2+g.spent_scrap-g.ore_saved
 for r in g.robots:ore+=r.carried+(2 if r.role==2 and r.state=="assembling" else 0)
 return ore==g.total_mined and g.total_parts==g.stored_parts+g.spent_parts
func roundtrip(g:Node)->bool:
 var state:Dictionary=g.campaign_snapshot()
 return g.valid_campaign(state) and g.save_campaign("user://journey_test.dat") and g.load_campaign("user://journey_test.dat") and state==g.campaign_snapshot()
func step(g:Node,seconds:float):
 for tick in range(int(seconds/0.05)):g.simulation_step(0.05)
func game():
 var g=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
 root.add_child(g)
 g.set_process(false)
 g.set_sound(false)
 check(not g.open_journey_dialogue(0),"follow-up records locked before chapter one")
 check(g.load_campaign("res://journey_start.dat"),"naturally completed chapter one fixture loads")
 g.continue_demo()
 g.open_journey()
 return g
func record(g:Node,topic:int,answer:int):
 check(g.open_journey_dialogue(topic),"follow-up dialogue opens")
 var elapsed:float=g.elapsed
 step(g,1)
 check(g.elapsed==elapsed and not g.choose_journey(answer),"dialogue freezes simulation and rejects early choices")
 g.advance_dialogue()
 check(roundtrip(g) and g.journey.dialog and g.dialogue_layer.visible,"mid-follow-up dialogue restores visibly and exactly")
 g.cancel_dialogue()
 check(g.open_journey_dialogue(topic) and g.journey.page==1,"follow-up resumes the same page")
 g.advance_dialogue()
 check(not g.journey_choice_buttons[0].text.is_empty() and not g.journey_choice_buttons[1].text.is_empty(),"both actual follow-up choice buttons show their text")
 check(g.choose_journey(answer) and not g.choose_journey(answer),"follow-up choice commits exactly once")
func complete_initial_records(g:Node):
 g.give_name()
 for line in range(5):g.advance_dialogue()
 g.care_flower()
 for line in range(5):g.advance_dialogue()
func run_branch(bits:int):
 var g=game()
 if bits==0:check(g.save_campaign("res://finale_basic.dat"),"normal-ending preparation snapshot uses real chapter completion")
 record(g,0,bits&1)
 record(g,1,(bits>>1)&1)
 complete_initial_records(g)
 check(g.humanity_count()==5,"five records require actual completed conversations")
 check(g.toggle_journey_care(),"return-care facilities can be reserved")
 var valid:=true
 var paused:=false
 for tick in range(6000):
  g.simulation_step(0.05)
  valid=valid and ledger(g) and not g.central_grid.is_point_solid(g.world_cell(g.central.pos))
  if tick%40==0:valid=valid and g.valid_campaign(g.campaign_snapshot())
  if g.journey.care_paid and not paused:
   g.toggle_journey_care()
   var before:Vector2=g.central.pos
   var time:float=g.journey.care_time
   step(g,1)
   paused=g.central.pos==before and g.journey.care_time==time and roundtrip(g)
   g.toggle_journey_care()
   g.manual_pause=false
  if g.journey.care_done:break
 check(valid and paused and g.journey.care_done,"care restoration physically completes with navigation save and pause safety")
 check(g.journey.spent_ore==8 and g.journey.spent_parts==4 and g.humanity_count()==6,"all six records and paid return preparation define humanity one hundred percent")
 check(not g.toggle_journey_care() and roundtrip(g),"completed care cannot be charged again")
 if bits==0:check(g.save_campaign("res://finale_start.dat"),"complete humanity snapshot records actual optional work")
 g.free()
func run():
 for bits in range(4):run_branch(bits)
 print("JOURNEY_CHECKS ",checks," FAILURES ",failures)
 quit(0 if failures==0 else 1)
