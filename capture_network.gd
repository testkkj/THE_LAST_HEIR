extends SceneTree
func _initialize():
 root.set_meta("test_no_auto_save",true)
 call_deferred("run")
func shot(g:Node,name:String):
 g.update_ui()
 g.queue_redraw()
 for frame in range(4):await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("res://"+name+".png")
func run():
 var g=load("res://network.gd").new()
 root.add_child(g)
 g.set_process(false)
 g.set_sound(false)
 g.start_network_test()
 await shot(g,"main002_01_connection")
 g.request_network()
 for tick in range(10000):
  g.simulation_step(0.05)
  if g.network.built:break
 g.request_network_upgrade()
 for tick in range(10000):
  g.simulation_step(0.05)
  if g.network.upgraded:break
 g.choose_network_route(1)
 g.toggle_network_supply()
 if not g.industry.export_enabled:g.toggle_exports()
 g.choose_sorting(0)
 g.choose_industrial_power(0)
 for tick in range(160):g.simulation_step(0.05)
 g.demo_tabs.current_tab=0
 await shot(g,"main002_02_transit")
 g.demo_tabs.current_tab=3
 await shot(g,"main002_03_policy")
 for tick in range(12000):
  g.simulation_step(0.05)
  if g.network.complete:break
 await shot(g,"main002_04_complete")
 print("NETWORK_CAPTURE_COMPLETE ",g.network.complete)
 quit(0 if g.network.complete else 1)
