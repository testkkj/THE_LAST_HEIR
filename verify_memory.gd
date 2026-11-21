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
func ledger(g:Node) -> bool:
 var ore:int=g.mine_stock+g.stored_scrap+g.workshop_scrap+g.human_cargo+g.total_parts*2+g.spent_scrap-g.ore_saved
 for r in g.robots:ore+=r.carried+(2 if r.role==2 and r.state=="assembling" else 0)
 return ore==g.total_mined and g.total_parts==g.stored_parts+g.spent_parts
func roundtrip(g:Node) -> bool:
 var state:Dictionary=g.campaign_snapshot()
 return g.valid_campaign(state) and g.save_campaign("user://memory004.dat") and g.load_campaign("user://memory004.dat") and state==g.campaign_snapshot()
func step(g:Node,seconds:float):
 for tick in range(int(seconds/0.05)):g.simulation_step(0.05)
func game():
 var g=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
 root.add_child(g)
 g.set_process(false)
 g.set_sound(false)
 check(not g.open_memory_dialogue(),"new chapter locked before central reactivation")
 check(g.load_campaign("res://memory_start.dat"),"naturally restored central fixture loads")
 g.continue_demo()
 g.open_memory_records()
 return g
func dialog(g:Node,option:int):
 check(g.open_memory_dialogue(),"next chapter conversation opens")
 check(not g.choose_memory(option),"decision cannot be committed before its final dialogue line")
 var elapsed:float=g.elapsed
 var pos:Vector2=g.central.pos
 var cargo:=Vector2i(g.central.cargo_plate,g.central.cargo_board)
 step(g,3)
 check(is_equal_approx(elapsed,g.elapsed) and pos==g.central.pos and cargo==Vector2i(g.central.cargo_plate,g.central.cargo_board),"dialogue mode freezes time vehicles and construction")
 g.advance_dialogue()
 check(roundtrip(g) and g.memory.dialog and g.dialogue_layer.visible and g.event_key=="memory","saving and loading mid-dialogue restores the visible conversation and exact line")
 g.cancel_dialogue()
 check(not g.memory.dialog and g.memory.page==1,"leaving dialogue keeps the unread decision and reading position")
 check(g.open_memory_dialogue() and g.memory.page==1,"conversation resumes from its previous page")
 g.advance_dialogue()
 g.advance_dialogue()
 check(g.memory.page==2 and g.memory.stage<3,"enter at a decision never silently selects an answer")
 check(g.choose_memory(option) and not g.choose_memory(option),"choice is committed once and cannot be duplicated")
func run_branch(bits:int):
 var g=game()
 var a:int=bits&1
 var b:int=(bits>>1)&1
 var c:int=(bits>>2)&1
 dialog(g,a)
 check(g.memory.answers[0]==a and not g.memory.dialog,"both record preservation principles are retained")
 dialog(g,b)
 check(not g.memory.build_requested and not g.memory.funded,"space choice alone does not start construction or spend resources")
 g.open_trace_construction(2)
 g.memory_work.emit_signal("pressed")
 check(g.memory.stage==2 and g.memory.build_requested and not g.open_memory_dialogue(),"last conversation waits for actual chosen space restoration")
 var valid:=true
 var navigation:=true
 var paused:=false
 var snapshots:Dictionary={}
 for tick in range(6000):
  g.simulation_step(0.05)
  valid=valid and ledger(g)
  navigation=navigation and not g.central_grid.is_point_solid(g.world_cell(g.central.pos))
  if tick%40==0:valid=valid and g.valid_campaign(g.campaign_snapshot())
  var key:String=str(g.memory.funded)+"/"+str(g.central.pos==g.M_SERVICE)+"/"+str(g.memory.built)
  if not snapshots.has(key):
   snapshots[key]=true
   valid=valid and roundtrip(g)
   g.manual_pause=false
  if g.memory.funded and not paused and not g.memory.built:
   g.toggle_memory_work()
   var before:Vector2=g.central.pos
   var held:float=g.memory.build_time
   step(g,2)
   paused=before==g.central.pos and is_equal_approx(held,g.memory.build_time)
   g.toggle_memory_work()
  if g.memory.built:break
 check(g.memory.built and g.memory.spent_ore==6 and g.memory.spent_parts==3,"chosen garden or work shelter uses one real investment and finishes on-site")
 check(valid and navigation and paused and snapshots.size()>=2,"construction path saves paid materials and pause-resume remain exact")
 dialog(g,c)
 if bits==0:g.save_campaign("res://journey_start.dat")
 check(g.memory.stage==3 and g.memory.answers==[a,b,c] and g.memory.built,"all eight combinations complete chapter one without a moral score")
 check(g.network.policy==(0 if c==0 else 2) and g.network.boost==(c==0),"final promise actually applies its corresponding logistics and power policy")
 g.continue_demo()
 g.choose_network_policy(1)
 g.network.boost=not (c==0)
 step(g,1)
 check(g.network.policy==1 and g.network.boost!=(c==0),"chapter choice does not lock or repeatedly overwrite later manual operations")
 check(g.apply_memory_policy() and g.network.policy==(0 if c==0 else 2),"recorded operating promise can be deliberately reapplied")
 check(not g.open_memory_dialogue() and roundtrip(g),"completed record remains saved and cannot grant duplicate choices or investments")
 var bad:Dictionary=g.campaign_snapshot()
 bad.memory.spent_parts+=1
 check(not g.valid_campaign(bad),"forged chapter spending is rejected")
 if bits==0:
  step(g,600)
  check(ledger(g) and roundtrip(g),"post-chapter operation stays valid for ten simulated minutes")
 print("MEMORY_BRANCH ",bits," choices=",g.memory.answers," spent=",g.memory.spent_ore,"/",g.memory.spent_parts)
 g.free()
func run_legacy():
 var g=game()
 var old:Dictionary=g.campaign_snapshot()
 old.erase("memory")
 old.erase("memory_view")
 SaveData.write_file("user://legacy003_fixture.dat",old)
 var digest:=FileAccess.get_md5("user://legacy003_fixture.dat")
 check(g.import_previous_campaign("user://legacy003_fixture.dat"),"003 central completion imports into 004")
 check(FileAccess.get_md5("user://legacy003_fixture.dat")==digest and FileAccess.file_exists("user://before_import_previous.dat"),"import preserves 003 original and backs up existing 004")
 check(g.central.complete and g.memory.stage==0 and roundtrip(g),"import keeps rebuilt facilities and leaves all new decisions to the player")
 # The original robot-name dialogue still uses its own logic and controls.
 g.continue_demo()
 g.give_name()
 check(g.event_key=="name" and not g.memory.dialog and not g.memory_choices.visible,"existing first-base humanity dialogue remains separate")
 g.cancel_dialogue()
 check(g.event_key.is_empty(),"existing dialogue can still be left normally")
 g.manual_pause=true
 check(g.open_memory_dialogue(),"conversation can be opened while the player has already paused")
 g.memory_save.emit_signal("pressed")
 var saved:=SaveData.read_file("user://automation.dat")
 check(saved.get("memory",{}).get("dialog",false),"visible dialogue save button writes the in-progress conversation")
 g.cancel_dialogue()
 check(g.manual_pause,"leaving conversation preserves a pre-existing player pause")
 g.free()
func run():
 for bits in range(8):run_branch(bits)
 run_legacy()
 print("MEMORY_CHECKS ",checks," FAILURES ",failures)
 quit(0 if failures==0 else 1)
