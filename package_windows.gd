extends SceneTree
func _initialize() -> void:
	var destination := OS.get_cmdline_user_args()[0]
	var pack := PCKPacker.new()
	if pack.pck_start(destination.path_join("THE_LAST_HEIR.pck")) != OK:
		quit(1)
		return
	for name in DirAccess.get_files_at("res://"):
		if name in ["region02_start.dat","region03_start.dat","region03_unlocked.dat","network_start.dat","central_start.dat","memory_start.dat","journey_start.dat","finale_start.dat","finale_basic.dat","finale_ready_true.dat","finale_ready_basic.dat","new_game.dat"] or name == "project.godot" or name.ends_with(".tscn") or name.ends_with(".gd") and not name.begins_with("verify_") and not name.begins_with("capture_") and not name.begins_with("package_"):
			if pack.add_file("res://" + name, "res://" + name) != OK:
				quit(1)
				return
	for name in DirAccess.get_files_at("res://assets"):
		if name.ends_with(".png"):
			if pack.add_file("res://assets/" + name, "res://assets/" + name) != OK:
				quit(1)
				return
	var code := pack.flush()
	var license_file := FileAccess.open(destination.path_join("GODOT_LICENSE.txt"), FileAccess.WRITE)
	license_file.store_string(Engine.get_license_text())
	license_file.close()
	var notices := FileAccess.open(destination.path_join("THIRD_PARTY_NOTICES.json"), FileAccess.WRITE)
	notices.store_string(JSON.stringify({"copyright": Engine.get_copyright_info(), "licenses": Engine.get_license_info()}, "  "))
	notices.close()
	print("PACK_COMPLETE ", code)
	quit(0 if code == OK else 1)
