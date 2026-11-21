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
 var before:Dictionary=g.campaign_snapshot()
 return g.valid_campaign(before) and g.save_campaign("user://finale_test.dat") and g.load_campaign("user://finale_test.dat") and before==g.campaign_snapshot()
func run_path(full:bool,first:int):
 var g=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
 root.add_child(g)
 g.set_process(false)
 g.set_sound(false)
 check(not g.request_finale(),"final reconstruction locked before chapter completion")
 check(g.load_campaign("res://finale_start.dat" if full else "res://finale_basic.dat"),"real prepared or basic campaign loads")
 g.continue_demo()
 g.open_journey()
 check(g.request_finale() and not g.request_finale(),"final reconstruction can only be reserved once")
 for tick in range(10000):
  g.simulation_step(0.05)
  if g.finale.started:break
 check(g.finale.started and g.finale.spent_ore==12 and g.finale.spent_parts==6,"final reconstruction charges real base stock")
 check(g.industry.collected+g.industry.remaining==320,"paid final access adds exactly eighty recoverable mixed materials")
 check(g.queue_finale(first) and not g.queue_finale(1-first),"either autonomy module can be restored first with one repair robot")
 g.choose_sorting(0)
 g.choose_industrial_power(0)
 g.choose_finale_energy(1)
 var valid:=true
 var canceled:=false
 var nav:=true
 var saved:Dictionary={}
 for tick in range(26000):
  if g.finale.order<0 and not g.finale.ready:g.queue_finale(1-first)
  g.simulation_step(0.05)
  valid=valid and ledger(g)
  nav=nav and not g.central_grid.is_point_solid(g.world_cell(g.central.pos))
  if tick%40==0:valid=valid and g.valid_campaign(g.campaign_snapshot())
  var key:String=str(g.finale.order)+"/"+str(g.finale.charged)+"/"+g.finale.phase
  if not saved.has(key):
   saved[key]=true
   valid=valid and roundtrip(g)
   g.manual_pause=false
  if g.finale.charged and not canceled:
   var products:=Vector2i(g.finale.plates,g.finale.boards)
   var charge:float=g.finale.charge
   var selected:int=g.finale.order
   canceled=g.cancel_finale() and Vector2i(g.finale.plates,g.finale.boards)==products+g.F_COSTS[selected] and is_equal_approx(g.finale.charge,charge+15)
   valid=valid and roundtrip(g)
   g.manual_pause=false
   g.queue_finale(selected)
  if g.finale.ready:break
 check(g.finale.ready and g.finale.sequence==[first,1-first],"both module orders reach final activation readiness full="+str(full))
 check(valid and nav and canceled and saved.size()>=6,"final transport repair refunds energy and saves remain exact")
 check(g.finale.spent_plates==10 and g.finale.spent_boards==8 and g.finale.energy_spent==30,"final reconstruction uses exact products and commissioning power")
 check((g.humanity_count()==6)==full,"optional humanity is independent from reconstruction completion")
 check(roundtrip(g),"ready state saves exactly")
 if first==0:check(g.save_campaign("res://finale_ready_true.dat" if full else "res://finale_ready_basic.dat"),"actual restored final state saved for ending verification")
 g.free()
func run():
 for full in [false,true]:
  for first in range(2):run_path(full,first)
 print("FINALE_CHECKS ",checks," FAILURES ",failures)
 quit(0 if failures==0 else 1)
