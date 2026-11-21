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
 var snapshot:Dictionary=g.campaign_snapshot()
 return g.valid_campaign(snapshot) and g.save_campaign("user://network002.dat") and g.load_campaign("user://network002.dat") and snapshot==g.campaign_snapshot()
func game():
 var g=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
 root.add_child(g)
 g.set_process(false)
 g.set_sound(false)
 check(not g.request_network(),"network locked before first industrial support")
 check(g.load_campaign("res://network_start.dat"),"naturally completed industrial fixture loads")
 g.continue_demo()
 g.network_view=true
 g.industry_view=true
 return g
func build(g:Node):
 check(g.request_network() and not g.request_network(),"connection order reserves once")
 for tick in range(10000):
  g.simulation_step(0.05)
  if g.network.built:break
 check(g.network.built and g.network.spent_ore==12 and g.network.spent_parts==6,"connection consumes actual research stock and builds")
 check(g.industry.remaining+g.industry.collected==120,"finite new recovery lot opens exactly once")
 check(roundtrip(g) and ledger(g),"construction and opened lot preserve saves and resource accounting")
func run_route(short:bool):
 var g=game()
 build(g)
 check(not g.choose_network_route(1),"shortcut unavailable before paid repair")
 if short:
  check(g.request_network_upgrade(),"paid shortcut can be reserved")
  for tick in range(10000):
   g.simulation_step(0.05)
   if g.network.upgrade_charged:break
  check(g.network.upgrade_charged and roundtrip(g),"repair investment and countdown save correctly")
  var before:=Vector2i(g.stored_scrap,g.stored_parts)
  check(g.cancel_network_upgrade() and Vector2i(g.stored_scrap,g.stored_parts)==before+Vector2i(8,4),"repair cancellation returns exactly the invested materials")
  g.request_network_upgrade()
  for tick in range(10000):
   g.simulation_step(0.05)
   if g.network.upgraded:break
  check(g.choose_network_route(1),"restored shortcut can be selected")
 g.toggle_network_supply()
 if not g.industry.export_enabled:g.toggle_exports()
 g.choose_sorting(0)
 g.choose_industrial_power(0)
 var begin:float=g.elapsed
 var valid:=true
 var states:Dictionary={}
 var changed:=false
 var frozen:=false
 for tick in range(24000):
  var sent:int=g.network.packs_sent
  var delivered:int=g.network.packs_delivered
  g.simulation_step(0.05)
  valid=valid and ledger(g) and g.valid_campaign(g.campaign_snapshot())
  if g.network.packs_sent>sent:
   valid=valid and is_equal_approx(g.network.trip_total,18.0 if short and not changed else 32.0)
  if g.network.packs_delivered>delivered:
   valid=valid and g.network.pack_cargo==0
  var key:String=g.network.phase+"/"+str(g.network.export_travel)+"/"+str(g.network.bank>0)
  if not states.has(key):
   states[key]=true
   valid=valid and roundtrip(g)
  if short and not changed and g.network.phase=="outbound":
   var duration:float=g.network.trip_total
   g.choose_network_route(0)
   changed=is_equal_approx(duration,g.network.trip_total)
  if not frozen and g.network.bank>5:
   g.network.boost=false
   var held:float=g.network.bank
   step(g,2)
   frozen=is_equal_approx(held,g.network.bank)
   g.network.boost=true
  if g.network.complete:break
 check(g.network.complete,"two-way network naturally completes route shortcut="+str(short))
 if not short:g.save_campaign("res://central_start.dat")
 check(valid and states.size()>=4,"all transit and power states save exactly with conserved ledgers")
 check(frozen,"energy stock is retained while extra power is disabled")
 check(g.network.packs_delivered>=2 and g.network.linked_exports>=1 and g.network.used>=20,"completion requires real battery arrivals power use and processed goods arrival")
 if short:check(changed,"changing route preserves the already departed trip duration")
 var bad:Dictionary=g.campaign_snapshot()
 bad.network.bank+=1
 check(not g.valid_campaign(bad),"forged energy is rejected")
 bad=g.campaign_snapshot()
 bad.network.packs_sent+=1
 check(not g.valid_campaign(bad),"forged transport cargo is rejected")
 g.continue_demo()
 g.network.supply_enabled=false
 for tick in range(2000):
  g.simulation_step(0.05)
  if g.network.phase=="idle":break
 check(g.network.phase=="idle" and g.network.pack_cargo==0,"stop prevents further dispatch without destroying in-flight cargo")
 g.switch_map(0)
 check(not g.network_view and not g.industry_view,"research map returns normally")
 g.switch_industry()
 check(not g.network_view and g.industry_view,"industrial map returns normally")
 g.switch_network()
 step(g,600)
 check(roundtrip(g) and ledger(g) and g.network.bank<=60,"post-completion operation remains bounded for ten simulated minutes")
 print("NETWORK_RESULT shortcut=",short," elapsed=",g.elapsed-begin-600," battery=",g.network.packs_delivered," exports=",g.network.linked_exports," used=",g.network.used)
 g.free()
func run_policies():
 var g=game()
 build(g)
 g.choose_network_policy(1)
 g.toggle_network_supply()
 check(not g.industrial_export_allowed(),"power-first holds new exports while charge is below ten")
 g.toggle_network_supply()
 check(g.industrial_export_allowed(),"stopping battery supply releases power-first export hold")
 g.choose_network_policy(2)
 if not g.industry.export_enabled:g.toggle_exports()
 for tick in range(4000):
  g.simulation_step(0.05)
  if g.industry.export_phase=="outbound":break
 g.toggle_network_supply()
 var sent:int=g.network.packs_sent
 g.network_step(0.05)
 check(g.network.phase=="idle" and g.network.packs_sent==sent,"goods-first waits for the real outgoing goods shipment")
 g.choose_network_policy(0)
 g.network_step(0.05)
 check(g.network.phase=="outbound" and g.network.pack_cargo==1,"balanced policy can release the actual reserved battery shipment")
 check(roundtrip(g) and ledger(g),"policy transitions conserve resources and transit state")
 g.free()
func run_power():
 var g=game()
 build(g)
 g.network.boost=false
 g.toggle_network_supply()
 g.choose_sorting(1)
 g.choose_industrial_power(1)
 for tick in range(10000):
  g.simulation_step(0.05)
  if g.network.packs_delivered==1:break
 g.network.supply_enabled=false
 check(g.network.bank==30 and g.save_campaign("user://power_compare002.dat"),"first real battery arrival makes thirty seconds of usable power")
 var results:Array[float]=[]
 for enabled in [false,true]:
  g.load_campaign("user://power_compare002.dat")
  g.network.boost=enabled
  var produced:int=g.industry.total_plates
  var start:float=g.elapsed
  for tick in range(3000):
   g.simulation_step(0.05)
   if g.industry.total_plates>produced:break
  results.append(g.elapsed-start)
  check(g.industry.total_plates>produced and ledger(g) and g.valid_campaign(g.campaign_snapshot()),"powered and unpowered production each produce real conserved output")
 check(results[1]<results[0],"delivered electricity measurably shortens the same machining job")
 print("POWER_COMPARISON base=",results[0]," boosted=",results[1])
 g.free()
func run_migration():
 var g=game()
 # Strip only the new fields to represent the unchanged 001 schema.
 var legacy:Dictionary=g.campaign_snapshot()
 legacy.erase("network")
 legacy.erase("network_view")
 legacy.erase("central")
 legacy.erase("central_view")
 legacy.erase("memory")
 legacy.erase("memory_view")
 SaveData.write_file("user://legacy001_fixture.dat",legacy)
 var digest:=FileAccess.get_md5("user://legacy001_fixture.dat")
 check(g.import_previous_campaign("user://legacy001_fixture.dat"),"001 progress can be imported into the new network schema")
 check(FileAccess.get_md5("user://legacy001_fixture.dat")==digest and FileAccess.file_exists("user://before_import_previous.dat"),"migration preserves its source and backs up existing 002 progress")
 check(g.industry.deliveries==legacy.industry.deliveries and not g.network.requested and roundtrip(g),"import preserves industrial progress and starts the new stage unbuilt")
 g.free()
func run():
 run_route(false)
 run_route(true)
 run_policies()
 run_power()
 run_migration()
 print("NETWORK_CHECKS ",checks," FAILURES ",failures)
 quit(0 if failures==0 else 1)
