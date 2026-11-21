extends SceneTree
func _initialize():
 root.set_meta("test_no_auto_save",true)
 call_deferred("run")
func shot(g:Node,name:String):
 g.update_ui()
 g.queue_redraw()
 for frame in range(4):await process_frame
 await RenderingServer.frame_post_draw
 var code:=root.get_texture().get_image().save_png("res://"+name+".png")
 print("CAPTURE ",name," ",code)
func run():
 var g=load("res://central.gd").new()
 root.add_child(g)
 g.set_process(false)
 g.set_sound(false)
 g.start_central_test()
 await shot(g,"main003_01_entry")
 g.request_central()
 for tick in range(10000):
  g.simulation_step(0.05)
  if g.central.installed:break
 await shot(g,"main003_02_choice")
 g.queue_central(1)
 g.toggle_central_delivery()
 g.choose_sorting(0)
 g.choose_industrial_power(0)
 g.choose_central_energy(1)
 for tick in range(100):g.simulation_step(0.05)
 g.demo_tabs.current_tab=0
 await shot(g,"main003_03_transport")
 for tick in range(20000):
  if g.central.order<0:
   if not g.central.built[0]:g.queue_central(0)
   elif g.central.built[0] and g.central.built[1]:g.queue_central(2)
  g.simulation_step(0.05)
  if g.central.complete:break
 await shot(g,"main003_04_reactivation")
 g.continue_demo()
 g.demo_tabs.current_tab=3
 await shot(g,"main003_05_result")
 print("CENTRAL_CAPTURE_COMPLETE ",g.central.complete)
 quit(0 if g.central.complete else 1)
