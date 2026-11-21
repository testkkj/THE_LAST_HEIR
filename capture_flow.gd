extends SceneTree
func _initialize():
 root.set_meta("test_no_auto_save",true)
 call_deferred("run")
func shot(g:Node,name:String):
 g.update_ui()
 g.queue_redraw()
 for frame in range(5):await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("res://"+name+".png")
func run():
 var g=load("res://main.tscn").instantiate()
 root.add_child(g)
 g.set_process(false)
 g.set_sound(false)
 g.load_campaign(OS.get_cmdline_user_args()[0])
 g.continue_demo()
 g.demo_tabs.current_tab=1
 await shot(g,"main011_01_projects")
 g.show_next_action()
 await shot(g,"main011_02_refit")
 g.equipment_dialog.hide()
 g.demo_tabs.current_tab=2
 await shot(g,"main011_03_goals")
 print("FLOW_CAPTURE_OK")
 quit()
