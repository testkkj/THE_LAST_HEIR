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
 var g=load("res://industry.gd").new()
 root.add_child(g)
 g.set_process(false)
 g.set_sound(false)
 g.start_industrial_test()
 for tick in range(120):g.simulation_step(0.05)
 g.demo_tabs.current_tab=1
 await shot(g,"main001_01_contract")
 g.choose_contract(1)
 g.toggle_industrial_work()
 g.queue_core()
 g.choose_sorting(2)
 g.choose_industrial_power(2)
 for tick in range(1200):g.simulation_step(0.05)
 g.demo_tabs.current_tab=3
 await shot(g,"main001_02_production")
 for tick in range(12000):
  if g.industry.boards>=6:
   g.choose_sorting(1)
   g.choose_industrial_power(1)
  g.simulation_step(0.05)
  if g.industry.complete:break
 g.continue_demo()
 g.choose_sorting(0)
 g.choose_industrial_power(0)
 g.toggle_exports()
 for tick in range(5000):
  g.simulation_step(0.05)
  if g.industry.deliveries>0:break
 await shot(g,"main001_03_support")
 print("CAPTURE_COMPLETE ",g.industry.deliveries)
 quit(0 if g.industry.deliveries>0 else 1)
