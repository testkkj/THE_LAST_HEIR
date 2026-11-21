extends SceneTree
func _initialize():
	var im=Image.load_from_file("res://assets/colony_assets.png")
	print("ALPHA ",im.get_pixel(0,0)," ",im.get_pixel(750,500)," ",im.get_used_rect())
	quit()
