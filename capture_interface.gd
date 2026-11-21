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
 var g=load("res://main.tscn").instantiate()
 root.add_child(g)
 g.set_process(false)
 g.set_sound(false)
 g.open_traces()
 await shot(g,"main009_01_locked")
 g.close_traces()
 g.load_campaign("res://finale_ready_basic.dat")
 g.continue_demo()
 g.open_traces()
 await shot(g,"main009_02_collection")
 g.traces_actions[5].emit_signal("pressed")
 await shot(g,"main009_03_construction")
 g.demo_tabs.current_tab=3
 await shot(g,"main009_04_operations")
 g.open_traces()
 g.traces_actions[3].emit_signal("pressed")
 g.advance_dialogue()
 g.advance_dialogue()
 await shot(g,"main009_05_dialogue")
 print("INTERFACE_CAPTURE_OK")
 quit()
