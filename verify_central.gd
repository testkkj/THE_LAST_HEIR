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
func step(g:Node,seconds:float):
 for tick in range(int(seconds/0.05)):g.simulation_step(0.05)
func roundtrip(g:Node) -> bool:
 var state:Dictionary=g.campaign_snapshot()
 return g.valid_campaign(state) and g.save_campaign("user://central003.dat") and g.load_campaign("user://central003.dat") and state==g.campaign_snapshot()
func game():
 var g=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
 root.add_child(g)
 g.set_process(false)
 g.set_sound(false)
 check(not g.request_central(),"central deployment locked before network completion")
 check(g.load_campaign("res://central_start.dat"),"naturally completed network fixture loads")
 g.continue_demo()
 g.central_view=true
 g.industry_view=true
 g.network_view=false
 return g
func run_order(first:int):
 var g=game()
 if first==1:step(g,600)
 check(g.request_central() and not g.request_central(),"paid central dispatch can only be reserved once")
 for tick in range(10000):
  g.simulation_step(0.05)
  if g.central.installed:break
 check(g.central.installed and g.central.spent_ore==16 and g.central.spent_parts==8,"entry consumes actual research stock and installs")
 check(g.industry.remaining+g.industry.collected==240 and roundtrip(g),"new finite recovery lot and entry progress save exactly")
 check(not g.queue_central(2),"central control is locked until both supporting facilities are repaired")
 check(g.queue_central(first) and not g.queue_central(1-first),"player selects first facility without simultaneous conflicting orders")
 g.toggle_central_delivery()
 g.choose_sorting(0)
 g.choose_industrial_power(0)
 g.choose_central_energy(1)
 var valid:=true
 var navigation:=true
 var snapshots:Dictionary={}
 var canceled_power:=false
 var canceled_core:=false
 var diverted:=false
 var saw_improved_trip:=false
 var saw_faster_work:=false
 var priority_observed:=false
 var charge_pause_observed:=false
 var begin:float=g.elapsed
 for tick in range(30000):
  if g.central.order<0 and not g.central.complete:
   if not g.central.built[1-first]:g.queue_central(1-first)
   elif g.central.built[0] and g.central.built[1]:g.queue_central(2)
  var prioritizing:bool=g.central.built[1] and g.central.energy_policy==1 and g.central.charge<19.9 and g.network.bank>1 and not (g.central.order==2 and g.central.charged) and not g.central.complete
  var used_before:float=g.network.used
  var received_before:float=g.central.energy_received
  g.simulation_step(0.05)
  if prioritizing:
   priority_observed=priority_observed or is_equal_approx(g.network.used-used_before,g.central.energy_received-received_before) and g.central.energy_received>received_before
   if not charge_pause_observed:
    g.choose_central_energy(2)
    var held:float=g.central.energy_received
    g.simulation_step(0.05)
    charge_pause_observed=is_equal_approx(g.central.energy_received,held)
    g.choose_central_energy(1)
  valid=valid and ledger(g)
  navigation=navigation and not g.central_grid.is_point_solid(g.world_cell(g.central.pos))
  if tick%20==0:valid=valid and g.valid_campaign(g.campaign_snapshot())
  if g.central.phase=="outbound" and g.central.trip_total==16:saw_improved_trip=true
  var key:String=str(g.central.order)+"/"+str(g.central.charged)+"/"+g.central.phase
  if not snapshots.has(key):
   snapshots[key]=true
   valid=valid and roundtrip(g)
  if not diverted and g.central.phase=="outbound" and not g.central.charged:
   var before:=Vector2i(g.central.plates,g.central.boards)
   var cargo:=Vector2i(g.central.cargo_plate,g.central.cargo_board)
   var selected:int=g.central.order
   g.cancel_central()
   g.toggle_central_delivery()
   for waiting in range(1000):
    g.simulation_step(0.05)
    if g.central.phase=="return":break
   diverted=g.central.cargo_plate+g.central.cargo_board==0 and Vector2i(g.central.plates,g.central.boards)==before+cargo
   valid=valid and roundtrip(g) and ledger(g)
   g.toggle_central_delivery()
   g.queue_central(selected)
  if g.central.charged and g.central.order==1 and not canceled_power:
   var products:=Vector2i(g.central.plates,g.central.boards)
   var charge:float=g.central.charge
   canceled_power=g.cancel_central() and Vector2i(g.central.plates,g.central.boards)==products+g.C_COSTS[1] and is_equal_approx(g.central.charge,charge+10)
   valid=valid and roundtrip(g)
   g.queue_central(1)
  if g.central.charged and g.central.order==2 and not canceled_core:
   var products:=Vector2i(g.central.plates,g.central.boards)
   var charge:float=g.central.charge
   canceled_core=g.cancel_central() and Vector2i(g.central.plates,g.central.boards)==products+g.C_COSTS[2] and is_equal_approx(g.central.charge,charge+20)
   valid=valid and roundtrip(g)
   g.queue_central(2)
  if g.central.built[1] and g.central.charged and g.central.job_time>1:
   var before:float=g.central.job_time
   g.simulation_step(0.05)
   saw_faster_work=saw_faster_work or is_equal_approx(before-g.central.job_time,0.075)
  if g.central.complete:break
 if first==0:g.save_campaign("res://memory_start.dat")
 check(g.central.complete and g.central.sequence==[first,1-first,2],"chosen restoration order reaches central reactivation first="+str(first))
 check(valid and snapshots.size()>=8,"construction transit processing and energy states preserve all ledgers and saves")
 check(navigation,"repair robot never enters any facility footprint")
 check(diverted,"canceling during transit still delivers the same real cargo to the central stockpile")
 check(canceled_power and canceled_core,"canceling charged repairs refunds both products and commissioning energy without duplication")
 check(priority_observed and charge_pause_observed,"central energy priority actually preempts pack boost and charging can be paused")
 check(saw_improved_trip,"logistics restoration changes subsequent trips to sixteen seconds")
 check(saw_faster_work and g.industrial_energy().x+g.industrial_energy().y>=3,"power restoration speeds later repairs and increases real industrial energy")
 check(g.central.spent_plates==12 and g.central.spent_boards==12 and g.central.energy_spent==30,"complete restoration uses exactly the required products and energy")
 var bad:Dictionary=g.campaign_snapshot()
 bad.central.plates+=1
 check(not g.valid_campaign(bad),"forged central construction stock is rejected")
 bad=g.campaign_snapshot()
 bad.central.charge+=1
 check(not g.valid_campaign(bad),"forged commissioning charge is rejected")
 g.continue_demo()
 g.switch_network()
 check(not g.central_view and g.network_view,"network view remains reachable")
 g.switch_industry()
 check(not g.central_view and not g.network_view and g.industry_view,"industry view remains reachable")
 g.switch_map(0)
 check(not g.central_view and not g.industry_view,"original research map remains reachable")
 g.switch_central()
 check(g.central_view and roundtrip(g),"central map can be reopened and restored")
 step(g,600)
 check(roundtrip(g) and ledger(g) and g.central.charge<=30,"ten simulated minutes after completion remain bounded")
 print("CENTRAL_RESULT first=",first," elapsed=",g.elapsed-begin-600," trips=",g.central.trips," received=",g.central.energy_received," used=",g.central.energy_spent)
 g.free()
func run_import():
 var g=game()
 var old:Dictionary=g.campaign_snapshot()
 old.erase("central")
 old.erase("central_view")
 old.erase("memory")
 old.erase("memory_view")
 SaveData.write_file("user://legacy002_fixture.dat",old)
 var before:=FileAccess.get_md5("user://legacy002_fixture.dat")
 check(g.import_previous_campaign("user://legacy002_fixture.dat"),"previous 002 network completion imports into 003")
 check(FileAccess.get_md5("user://legacy002_fixture.dat")==before and FileAccess.file_exists("user://before_import_previous.dat"),"import preserves original 002 and backs up existing 003")
 check(g.network.complete and not g.central.requested and roundtrip(g),"import preserves the completed network and leaves central choices to player")
 g.free()
func run():
 run_order(0)
 run_order(1)
 run_import()
 print("CENTRAL_CHECKS ",checks," FAILURES ",failures)
 quit(0 if failures==0 else 1)
