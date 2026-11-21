extends SceneTree
func _initialize():
 root.set_meta("test_no_auto_save",true)
 call_deferred("run")
func shot(g:Node,name:String):
 g.update_ui()
 g.queue_redraw()
 for frame in range(4):await process_frame
 await RenderingServer.frame_post_draw
 print("CAPTURE ",name," ",root.get_texture().get_image().save_png("res://"+name+".png"))
func conversation(g:Node,index:int):
 g.memory_talk.emit_signal("pressed")
 g.dialogue_next.emit_signal("pressed")
 g.dialogue_next.emit_signal("pressed")
 g.memory_choice_buttons[index].emit_signal("pressed")
func run():
 var g=load("res://memory.gd").new()
 root.add_child(g)
 g.set_process(false)
 g.set_sound(false)
 g.start_memory_test()
 g.memory_talk.emit_signal("pressed")
 g.dialogue_next.emit_signal("pressed")
 g.dialogue_next.emit_signal("pressed")
 await shot(g,"main004_01_dialogue")
 g.memory_choice_buttons[0].emit_signal("pressed")
 conversation(g,0)
 g.open_trace_construction(2)
 g.memory_work.emit_signal("pressed")
 for tick in range(6000):
  g.simulation_step(0.05)
  if g.memory.built:break
 await shot(g,"main004_02_garden")
 conversation(g,1)
 await shot(g,"main004_03_complete")
 g.continue_demo()
 g.demo_tabs.current_tab=3
 await shot(g,"main004_04_policy")
 print("MEMORY_CAPTURE_COMPLETE ",g.memory.stage)
 quit(0 if g.memory.stage==3 else 1)
